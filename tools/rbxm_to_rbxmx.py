#!/usr/bin/env python3
# Converts a binary Studio model export (.rbxm) into a cleaned XML model (.rbxmx) that holds
# only static visual geometry. Usage:
#   python3 tools/rbxm_to_rbxmx.py in.rbxm out.rbxmx --id <assetId> --name "<store name>" [--creator <name>]
#                                  [--rig] [--drop-name <instance name>]...
#   python3 tools/rbxm_to_rbxmx.py in.rbxm --dump      (print classes and properties, write nothing)
# Kept: the classes in KEEP below (ProceduralModel -> Model, GeneratedFolder -> Folder, container
# properties only). Every other class is dropped with all of its descendants (scripts, joints,
# constraints, movers, humanoids, emitters, lights, sounds, values, ...). Tags, attributes,
# UniqueId and HistoryId are removed. Every part is forced Anchored with CanCollide, CanTouch and
# CanQuery off. Union geometry is kept in a <SharedStrings> section. No dependencies: LZ4 is
# decoded in pure Python; zstd chunks use Python 3.14's compression.zstd.
# --rig (character models, e.g. shop workers) additionally keeps the classes in RIG: Motor6D, Weld,
# Attachment, Accessory, Hat, Shirt, Pants, CharacterMesh and a Humanoid. Clothing and legacy body
# meshes only render when the model has a Humanoid, so the Humanoid stays but is neutralised
# (HUMANOID below): no name tag, no health bar, no state machine, no auto-rotate, no auto-scaling.
# Animator, Camera, TouchTransmitter, WrapTarget, ValueBase objects and every script stay dropped.
# A --rig export without a Humanoid (e.g. the station chests' lid Weld and effect Attachments) keeps only the
# joints and attachments it has.
# --drop-name removes every instance with that Name (and its descendants), e.g. a seated figure that
# the source building ships with.
import base64, hashlib, os, struct, sys
from xml.sax.saxutils import escape

PARTS = {'Part', 'WedgePart', 'CornerWedgePart', 'MeshPart', 'UnionOperation'}
KEEP = PARTS | {'Model', 'Folder', 'SpecialMesh', 'BlockMesh', 'CylinderMesh', 'Decal', 'Texture', 'SurfaceAppearance'}
RIG = {'Motor6D', 'Weld', 'Attachment', 'Accessory', 'Hat', 'Shirt', 'Pants', 'CharacterMesh', 'Humanoid'}
RENAME = {'ProceduralModel': 'Model', 'GeneratedFolder': 'Folder'}
# Properties a renamed container keeps; everything else on it is dropped.
CONTAINER = {'Model': {'Name', 'WorldPivotData', 'PrimaryPart'}, 'Folder': {'Name'}}
# A kept Humanoid keeps only these properties; HUMANOID values are then forced (type, value).
HUMANOID_KEEP = {'Name', 'RigType'}
HUMANOID = {'DisplayDistanceType': ('token', 2), 'HealthDisplayType': ('token', 2),
            'NameDisplayDistance': ('float', 0.0), 'HealthDisplayDistance': ('float', 0.0),
            'BreakJointsOnDeath': ('bool', False), 'AutoRotate': ('bool', False),
            'EvaluateStateMachine': ('bool', False), 'AutomaticScalingEnabled': ('bool', False)}
DROP = {'Tags', 'AttributesSerialize', 'UniqueId', 'HistoryId', 'SourceAssetId', 'Capabilities', 'DefinesCapabilities'}
FORCED = {'Anchored': True, 'CanCollide': False, 'CanTouch': False, 'CanQuery': False}
CONTENT = {'MeshId', 'TextureID', 'TextureId', 'Texture', 'ColorMap', 'NormalMap', 'MetalnessMap', 'RoughnessMap', 'AssetId'}
BINARY = {'ChildData', 'MeshData', 'PhysicsData'}
# Shared strings that the XML format declares as NetAsset references.
NET_ASSET = {'SolidMeshHolder'}
# Current exports store asset links only as new-style Content properties; XML gets the legacy names,
# which every Studio version reads. Unlisted Content properties are dropped.
CONTENT_LEGACY = {
    'MeshPart': {'MeshContent': 'MeshId', 'TextureContent': 'TextureID'},
    'SpecialMesh': {'MeshContent': 'MeshId', 'TextureContent': 'TextureId'},
    'Decal': {'TextureContent': 'Texture'}, 'Texture': {'TextureContent': 'Texture'},
    'SurfaceAppearance': {'ColorMapContent': 'ColorMap', 'NormalMapContent': 'NormalMap',
                          'MetalnessMapContent': 'MetalnessMap', 'RoughnessMapContent': 'RoughnessMap'},
    'UnionOperation': {'Content': 'AssetId'},
    'Shirt': {'ShirtTemplateContent': 'ShirtTemplate'}, 'Pants': {'PantsTemplateContent': 'PantsTemplate'},
    'CharacterMesh': {'MeshContent': 'MeshId', 'BaseTextureContent': 'BaseTextureId',
                      'OverlayTextureContent': 'OverlayTextureId'},
}


def lz4_block(src, size):
    out = bytearray()
    i = 0
    while i < len(src):
        token = src[i]; i += 1
        n = token >> 4
        if n == 15:
            while True:
                b = src[i]; i += 1; n += b
                if b != 255: break
        out += src[i:i + n]; i += n
        if i >= len(src): break
        off = src[i] | src[i + 1] << 8; i += 2
        m = token & 15
        if m == 15:
            while True:
                b = src[i]; i += 1; m += b
                if b != 255: break
        m += 4
        start = len(out) - off
        if off <= 0 or start < 0: raise ValueError('bad lz4 offset')
        for k in range(m): out.append(out[start + k])
    if len(out) != size: raise ValueError(f'lz4 size {len(out)} != {size}')
    return bytes(out)


def decompress(data, size):
    if data[:4] == b'\x28\xb5\x2f\xfd':
        from compression import zstd  # Python 3.14+
        return zstd.decompress(data)
    return lz4_block(data, size)


class R:
    def __init__(s, b): s.b, s.i = b, 0
    def take(s, n):
        v = s.b[s.i:s.i + n]
        if len(v) != n: raise ValueError('truncated chunk')
        s.i += n; return v
    def u8(s): return s.take(1)[0]
    def u16(s): return struct.unpack('<H', s.take(2))[0]
    def u32(s): return struct.unpack('<I', s.take(4))[0]
    def f32(s): return struct.unpack('<f', s.take(4))[0]
    def f64(s): return struct.unpack('<d', s.take(8))[0]
    def string(s): return s.take(s.u32())
    def planes(s, n, width):
        raw = s.take(n * width)
        return [int.from_bytes(bytes(raw[j * n + k] for j in range(width)), 'big') for k in range(n)]
    def ints(s, n): return [(v >> 1) ^ -(v & 1) for v in s.planes(n, 4)]
    def uints(s, n): return s.planes(n, 4)
    def floats(s, n):
        return [struct.unpack('>f', ((v >> 1) | ((v & 1) << 31)).to_bytes(4, 'big'))[0] for v in s.planes(n, 4)]
    def refs(s, n):
        out, acc = [], 0
        for d in s.ints(n): acc += d; out.append(acc)
        return out


NORMALS = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0), (0, -1, 0), (0, 0, -1)]


def basic_rotation(rid):
    # Ids 0x02..0x23 encode an axis-aligned rotation: (id-1)//6 is the right vector, (id-1)%6 the up vector.
    n = rid - 1
    x, y = NORMALS[n // 6], NORMALS[n % 6]
    z = (x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0])
    # Columns are the right, up and back vectors; return row-major R00..R22.
    return [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]


def read_cframes(r, n):
    rots = []
    for _ in range(n):
        rid = r.u8()
        rots.append([r.f32() for _ in range(9)] if rid == 0 else basic_rotation(rid))
    xs, ys, zs = r.floats(n), r.floats(n), r.floats(n)
    return [('CFrame', (xs[k], ys[k], zs[k], *rots[k])) for k in range(n)]


def read_values(r, t, n):
    """Returns n (xmlType, value) pairs, or None for a type this tool does not keep."""
    if t == 0x01: return [('string', r.string()) for _ in range(n)]
    if t == 0x02: return [('bool', r.u8() != 0) for _ in range(n)]
    if t == 0x03: return [('int', v) for v in r.ints(n)]
    if t == 0x04: return [('float', v) for v in r.floats(n)]
    if t == 0x05: return [('double', r.f64()) for _ in range(n)]
    if t == 0x09: return [('Faces', r.u8()) for _ in range(n)]
    if t == 0x0A: return [('Axes', r.u8()) for _ in range(n)]
    if t == 0x0B: return [('BrickColor', v) for v in r.uints(n)]
    if t == 0x0C:
        a, b, c = r.floats(n), r.floats(n), r.floats(n)
        return [('Color3', (a[k], b[k], c[k])) for k in range(n)]
    if t == 0x0D:
        a, b = r.floats(n), r.floats(n)
        return [('Vector2', (a[k], b[k])) for k in range(n)]
    if t == 0x0E:
        a, b, c = r.floats(n), r.floats(n), r.floats(n)
        return [('Vector3', (a[k], b[k], c[k])) for k in range(n)]
    if t == 0x10: return read_cframes(r, n)
    if t == 0x12: return [('token', v) for v in r.uints(n)]
    if t == 0x13: return [('Ref', v) for v in r.refs(n)]
    if t == 0x1A:
        a, b, c = r.take(n), r.take(n), r.take(n)
        return [('Color3uint8', (a[k], b[k], c[k])) for k in range(n)]
    if t == 0x1B: return [('int64', (v >> 1) ^ -(v & 1)) for v in r.planes(n, 8)]
    if t == 0x1C: return [('SharedString', v) for v in r.uints(n)]
    if t == 0x1E:
        if r.u8() != 0x10: return None
        cfs = read_cframes(r, n)
        if r.u8() != 0x02: return None
        has = [r.u8() != 0 for _ in range(n)]
        return [('OptionalCoordinateFrame', cfs[k][1] if has[k] else None) for k in range(n)]
    if t == 0x22:
        kinds = r.ints(n)
        uris = [r.string() for _ in range(r.u32())]
        objs = r.refs(r.u32())
        r.refs(r.u32())  # external references: never kept
        out, ui = [], 0
        for k in kinds:
            if k == 1: out.append(('ContentUri', uris[ui])); ui += 1
            else: out.append(('ContentUri', None))
        return out
    return None


def parse(data):
    if data[:8] != b'<roblox!': raise ValueError('not a binary Roblox file')
    r = R(data)
    r.take(14); r.u16()
    r.u32(); r.u32(); r.take(8)
    classes, insts, shared, meta = {}, {}, [], {}
    props, parents, order = {}, {}, []
    while True:
        name = bytes(r.take(4)).rstrip(b'\0').decode()
        clen, ulen, _ = r.u32(), r.u32(), r.u32()
        body = decompress(bytes(r.take(clen)), ulen) if clen else bytes(r.take(ulen))
        c = R(body)
        if name == 'END': break
        if name == 'META':
            for _ in range(c.u32()): meta[c.string().decode()] = c.string().decode()
        elif name == 'SSTR':
            c.u32()
            for _ in range(c.u32()):
                md5 = bytes(c.take(16)); shared.append((md5, bytes(c.string())))
        elif name == 'INST':
            cid = c.u32(); cname = c.string().decode(); fmt = c.u8(); n = c.u32()
            refs = c.refs(n)
            classes[cid] = (cname, refs)
            for ref in refs: insts[ref] = cname; props[ref] = {}
        elif name == 'PROP':
            cid = c.u32(); pname = c.string().decode(); t = c.u8()
            cname, refs = classes[cid]
            try: vals = read_values(c, t, len(refs))
            except (ValueError, IndexError, struct.error): vals = None
            for k, ref in enumerate(refs):
                props[ref][pname] = vals[k] if vals else ('unsupported', t)
        elif name == 'PRNT':
            c.u8(); n = c.u32()
            kids, pars = c.refs(n), c.refs(n)
            for kid, par in zip(kids, pars): parents[kid] = par; order.append(kid)
    return insts, props, parents, order, shared, meta


def num(v):
    if v != v or v in (float('inf'), float('-inf')): return '0'
    return repr(float(v)) if isinstance(v, float) else str(v)


def prop_xml(name, kind, v, refmap, sskeys):
    n = escape(name, {'"': '&quot;'})
    if kind == 'string':
        if name in CONTENT:
            return f'<Content name="{n}">' + (f'<url>{escape(v.decode())}</url>' if v else '<null></null>') + '</Content>'
        try:
            text = v.decode()
            ok = name not in BINARY and all(ch >= ' ' or ch in '\t\n\r' for ch in text)
        except UnicodeDecodeError:
            ok = False
        if ok: return f'<string name="{n}">{escape(text)}</string>'
        return f'<BinaryString name="{n}">{base64.b64encode(v).decode()}</BinaryString>'
    if kind == 'ContentUri':
        return f'<Content name="{n}">' + (f'<url>{escape(v.decode())}</url>' if v else '<null></null>') + '</Content>'
    if kind == 'bool': return f'<bool name="{n}">{"true" if v else "false"}</bool>'
    if kind in ('int', 'float', 'double', 'token', 'int64', 'BrickColor'):
        tag = {'BrickColor': 'int'}.get(kind, kind)
        return f'<{tag} name="{n}">{num(v)}</{tag}>'
    if kind == 'Faces': return f'<Faces name="{n}"><faces>{v}</faces></Faces>'
    if kind == 'Axes': return f'<Axes name="{n}"><axes>{v}</axes></Axes>'
    if kind == 'Color3': return f'<Color3 name="{n}"><R>{num(v[0])}</R><G>{num(v[1])}</G><B>{num(v[2])}</B></Color3>'
    if kind == 'Color3uint8': return f'<Color3uint8 name="{n}">{0xFF000000 | v[0] << 16 | v[1] << 8 | v[2]}</Color3uint8>'
    if kind == 'Vector2': return f'<Vector2 name="{n}"><X>{num(v[0])}</X><Y>{num(v[1])}</Y></Vector2>'
    if kind == 'Vector3': return f'<Vector3 name="{n}"><X>{num(v[0])}</X><Y>{num(v[1])}</Y><Z>{num(v[2])}</Z></Vector3>'
    if kind in ('CFrame', 'OptionalCoordinateFrame'):
        if v is None: return f'<OptionalCoordinateFrame name="{n}"></OptionalCoordinateFrame>'
        tags = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
        body = ''.join(f'<{t}>{num(x)}</{t}>' for t, x in zip(tags, v))
        if kind == 'CFrame': return f'<CoordinateFrame name="{n}">{body}</CoordinateFrame>'
        return f'<OptionalCoordinateFrame name="{n}"><CFrame>{body}</CFrame></OptionalCoordinateFrame>'
    if kind == 'Ref': return f'<Ref name="{n}">{refmap.get(v, "null")}</Ref>'
    if kind == 'SharedString':
        key = sskeys.get(v)
        tag = 'NetAssetRef' if name in NET_ASSET else 'SharedString'
        return f'<{tag} name="{n}">{key}</{tag}>' if key else None
    return None


def convert(data, asset_id, title, creator=None, rig=False, drop_names=()):
    insts, props, parents, order, shared, _ = parse(data)
    children = {}
    for kid in order: children.setdefault(parents[kid], []).append(kid)
    kept, dropped = [], {}

    def walk(ref):
        cls = insts[ref]
        out_cls = RENAME.get(cls, cls)
        named = props[ref].get('Name', (None, b''))[1]
        if out_cls not in KEEP and not (rig and out_cls in RIG) or (named.decode('utf-8', 'replace') in drop_names):
            for d in [ref] + descendants(ref): dropped[insts[d]] = dropped.get(insts[d], 0) + 1
            return
        kept.append(ref)
        for kid in children.get(ref, []): walk(kid)

    def descendants(ref):
        out = []
        for kid in children.get(ref, []): out += [kid] + descendants(kid)
        return out

    roots = children.get(-1, [])
    for root in roots: walk(root)
    keptset = set(kept)
    refmap = {ref: f'Z{asset_id}_{i}' for i, ref in enumerate(kept)}
    used, sskeys = {}, {}
    # Exports may give several entries an all-zero hash, so key each one by the MD5 of its bytes.
    for idx, (_, blob) in enumerate(shared):
        sskeys[idx] = base64.b64encode(hashlib.md5(blob).digest()).decode()
    unsupported = set()

    def item(ref):
        cls = insts[ref]
        out_cls = RENAME.get(cls, cls)
        allowed = CONTAINER.get(out_cls) if cls in RENAME else None
        parts = []
        for name, (kind, v) in sorted(props[ref].items()):
            if name in DROP or (allowed is not None and name not in allowed): continue
            if out_cls == 'Humanoid' and name not in HUMANOID_KEEP: continue
            if out_cls in PARTS and name in FORCED: continue
            if kind == 'unsupported': unsupported.add(f'{cls}.{name}:0x{v:02x}'); continue
            if kind == 'ContentUri':
                name = CONTENT_LEGACY.get(out_cls, {}).get(name)
                if not name: continue
            if kind == 'Ref' and v not in keptset: v = None
            if kind == 'SharedString': used[v] = True
            x = prop_xml(name, kind, v, refmap, sskeys)
            if x: parts.append(x)
        if out_cls == 'Humanoid':
            parts += [f'<{t} name="{k}">{("true" if v else "false") if t == "bool" else num(v)}</{t}>' for k, (t, v) in HUMANOID.items()]
        if out_cls in PARTS:
            parts += [f'<bool name="{k}">{"true" if v else "false"}</bool>' for k, v in FORCED.items()]
        kids = ''.join(item(k) for k in children.get(ref, []) if k in keptset)
        return f'<Item class="{out_cls}" referent="{refmap[ref]}"><Properties>{"".join(parts)}</Properties>{kids}</Item>'

    # One top-level Model named after the asset (Rojo needs a single root; runtime code can ScaleTo it).
    body = (f'<Item class="Model" referent="Z{asset_id}_root"><Properties><string name="Name">{asset_id}</string></Properties>'
            + ''.join(item(r) for r in roots if r in keptset) + '</Item>')
    blobs = {}
    for i in sorted(used): blobs.setdefault(sskeys[i], shared[i][1])
    ss = ''.join(f'<SharedString md5="{k}">{base64.b64encode(b).decode()}</SharedString>' for k, b in blobs.items())
    by = f' by {creator}' if creator else ''
    humanoid = any(insts[r] == 'Humanoid' for r in kept)
    kind = ('Static visuals plus an inert, neutralised character rig (Humanoid, Motor6D, clothing)' if rig and humanoid
            else 'Static visuals plus inert joints and attachments (anchored; no Humanoid)' if rig
            else 'Static visuals only')
    note = (f'<!-- Source: Roblox Creator Store asset {asset_id} "{title}"{by}, inserted in an isolated Studio copy and '
            f'exported, then cleaned by tools/rbxm_to_rbxmx.py{" --rig" if rig else ""}. {kind}; rights and access unverified '
            f'(docs/ZONE-ASSET-AUDIT.md). Dropped: {", ".join(f"{k} x{v}" for k, v in sorted(dropped.items())) or "nothing"}.'
            f'{" Dropped by name: " + ", ".join(drop_names) + "." if drop_names else ""} -->')
    xml = f'<roblox version="4">{note}{body}' + (f'<SharedStrings>{ss}</SharedStrings>' if ss else '') + '</roblox>'
    stats = {'kept': {}, 'dropped': dropped, 'unsupported': sorted(unsupported), 'shared': len(blobs)}
    for ref in kept:
        c = RENAME.get(insts[ref], insts[ref]); stats['kept'][c] = stats['kept'].get(c, 0) + 1
    return xml, stats


def main(argv):
    if len(argv) >= 2 and '--dump' in argv:
        insts, props, parents, order, shared, meta = parse(open(argv[0], 'rb').read())
        print('meta', meta, 'shared strings', len(shared))
        seen = {}
        for ref, cls in insts.items():
            for name, (kind, v) in props[ref].items(): seen.setdefault(cls, {})[name] = kind
        for cls, ps in sorted(seen.items()): print(cls, sorted(f'{k}:{v}' for k, v in ps.items()))
        return 0
    if len(argv) < 2 or '--id' not in argv or '--name' not in argv:
        print(__doc__ or 'usage: rbxm_to_rbxmx.py in.rbxm out.rbxmx --id ID --name NAME [--creator C]'); return 2
    opt = lambda k: argv[argv.index(k) + 1] if k in argv else None
    drops = tuple(argv[i + 1] for i, a in enumerate(argv[:-1]) if a == '--drop-name')
    xml, stats = convert(open(argv[0], 'rb').read(), opt('--id'), opt('--name'), opt('--creator'), '--rig' in argv, drops)
    os.makedirs(os.path.dirname(os.path.abspath(argv[1])), exist_ok=True)
    open(argv[1], 'w').write(xml)
    print(argv[1], len(xml), stats)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
