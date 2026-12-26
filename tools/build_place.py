#!/usr/bin/env python3
# Builds build/SpitABrainrot.rbxlx from src/ (same layout as default.project.json) plus the
# Studio specs, for machines without Rojo. Open the result in Studio; nothing is published.
import os,re,sys
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n=[0]
def rid():
    n[0]+=1; return 'RBX%032X'%n[0]
def esc(s): return s.replace(']]>',']]]]><![CDATA[>')
def script(name,cls,src,extra=''):
    return f'<Item class="{cls}" referent="{rid()}"><Properties><string name="Name">{name}</string>{extra}<ProtectedString name="Source"><![CDATA[{esc(src)}]]></ProtectedString></Properties></Item>'
def folder(name,children):
    return f'<Item class="Folder" referent="{rid()}"><Properties><string name="Name">{name}</string></Properties>{"".join(children)}</Item>'
def svc(cls,children,name=None,props=''):
    return f'<Item class="{cls}" referent="{rid()}"><Properties><string name="Name">{name or cls}</string>{props}</Properties>{"".join(children)}</Item>'
def load(d,kind):
    out=[]
    for f in sorted(os.listdir(os.path.join(root,d))):
        src=open(os.path.join(root,d,f)).read()
        if f.endswith('.server.luau'): out.append(script(f[:-12],'Script',src,'<token name="RunContext">0</token>'))
        elif f.endswith('.client.luau'): out.append(script(f[:-12],'LocalScript',src))
        elif f.endswith('.luau'): out.append(script(f[:-5],'ModuleScript',src))
    return out
pbr=open(root+'/assets/zone-pbr/ZonePbrModels.rbxmx').read()
pbr_item=pbr[pbr.index('<Item'):pbr.rindex('</roblox>')]
# Cleaned zone and shop models (tools/rbxm_to_rbxmx.py). Their <SharedStrings> (union geometry) must sit at the
# root of the place file, so they are collected here and appended after the services.
shared={}
def model_items(sub):
    items={}
    d=os.path.join(root,'assets',sub)
    for f in sorted(os.listdir(d)):
        if not f.endswith('.rbxmx'): continue
        x=open(os.path.join(d,f)).read()
        start=x.index('<Item'); end=x.rindex('</Item>')+len('</Item>')
        items[f]=x[start:end]
        for m in re.finditer(r'<SharedString md5="([^"]+)">([^<]*)</SharedString>',x[end:]): shared.setdefault(m.group(1),m.group(2))
    return list(items.values())
rs=svc('ReplicatedStorage',[folder('Shared',load('src/shared','m')),folder('Assets',[pbr_item,folder('ZoneModels',model_items('zone-models')),folder('ShopModels',model_items('shop-models')),folder('StationChests',model_items('station-chests')),folder('Training',model_items('training')),folder('Signage',model_items('signage')),folder('WorldEvents',model_items('world-events'))])])
# The station chests' unions name the "Studs" MaterialVariant, which only works from MaterialService.
# ASK-58: the SB_* variants (asset 8222649062) are only ever named per part, never override a base material.
def variant_item(f):
    x=open(root+'/assets/material-variants/'+f).read()
    return x[x.index('<Item'):x.rindex('</roblox>')]
mats=svc('MaterialService',[variant_item(f) for f in sorted(os.listdir(root+'/assets/material-variants')) if f.endswith('.rbxmx')])
specs=[script('AlleyMaterialsSpec','ModuleScript',open(root+'/tests/studio/AlleyMaterials.spec.luau').read()),script('QuantumSpec','ModuleScript',open(root+'/tests/studio/Quantum.spec.luau').read()),script('ChaseSpec','ModuleScript',open(root+'/tests/studio/Chase.spec.luau').read()),script('LaunchSpec','ModuleScript',open(root+'/tests/studio/Launch.spec.luau').read()),script('EconomySpec','ModuleScript',open(root+'/tests/studio/Economy.spec.luau').read()),script('InterfaceSpec','ModuleScript',open(root+'/tests/studio/Interface.spec.luau').read()),script('ProgressionSpec','ModuleScript',open(root+'/tests/studio/Progression.spec.luau').read()),script('SocialSpec','ModuleScript',open(root+'/tests/studio/Social.spec.luau').read()),script('EventsSpec','ModuleScript',open(root+'/tests/studio/Events.spec.luau').read()),script('RewardsSpec','ModuleScript',open(root+'/tests/studio/Rewards.spec.luau').read()),script('StoreSpec','ModuleScript',open(root+'/tests/studio/Store.spec.luau').read()),script('ZoneAssetPartsSpec','ModuleScript',open(root+'/tests/studio/ZoneAssetParts.spec.luau').read()),script('ShopModelsSpec','ModuleScript',open(root+'/tests/studio/ShopModels.spec.luau').read()),script('StationChestsSpec','ModuleScript',open(root+'/tests/studio/StationChests.spec.luau').read()),script('TrainingSpec','ModuleScript',open(root+'/tests/studio/Training.spec.luau').read()),script('TrainingStationsSpec','ModuleScript',open(root+'/tests/studio/TrainingStations.spec.luau').read())]
sss=svc('ServerScriptService',[folder('Server',load('src/server','m'))]+specs)
sps=svc('StarterPlayer',[svc('StarterPlayerScripts',[folder('Client',load('src/client','m'))])])
ws=svc('Workspace',[])
ss=''.join(f'<SharedString md5="{k}">{v}</SharedString>' for k,v in shared.items())
# ASK-67: Lighting.Technology is not a script property (it needs plugin or higher security), so the place file is the only
# place to set it. Without it Studio reports "Lighting Technology Migration: Compatibility is sunset, migrated to Voxel" on
# every open. 1 = Enum.Technology.Voxel, what Roblox migrates to; no other Lighting property is written here.
LIGHTING_PROPS='<token name="Technology">1</token>'
xml='<roblox version="4">'+ws+rs+sss+sps+svc('StarterGui',[])+svc('Lighting',[],props=LIGHTING_PROPS)+mats+(f'<SharedStrings>{ss}</SharedStrings>' if ss else '')+'</roblox>'
# Optional output path, e.g. when Studio has the default file open: build_place.py build/Other.rbxlx
out=os.path.abspath(sys.argv[1]) if len(sys.argv)>1 else os.path.join(root,'build','SpitABrainrot.rbxlx')
os.makedirs(os.path.dirname(out),exist_ok=True)
open(out,'w').write(xml)
print(out,len(xml))
