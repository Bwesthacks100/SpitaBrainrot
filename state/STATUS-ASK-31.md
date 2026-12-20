# ASK-31 / task #6 status (2026-12-20)

Worktree: /home/bbs/git/worktrees/spit-a-brainrot/agent-office-ask-31-polish-release
Branch: agent-office-ask-31-polish-release (HEAD 91ff059). 47 uncommitted paths from the
previous agent (T-048/T-049 + T-050 start). NOT committed by me: this session had no write
access outside the notes folder.

## Done
- T-049 recorded in state/TESTS.md, state/CURRENT.md, docs/ZONE-ASSET-AUDIT.md (previous agent).
- T-050 started (previous agent, uncommitted): src/client/WaterMotion.luau (+ spec),
  assets/zone-pbr/ZonePbrModels.rbxmx, PBR template clone in src/server/ZoneAssetParts.luau,
  build_place.py + default.project.json embed ReplicatedStorage.Assets.
- This session: npm test 308/308; rebuilt build/SpitABrainrot.rbxlx; in isolated Studio
  confirmed serialized MeshPart templates render source mesh + SurfaceAppearance (PBR kept).
- Ice Cave Entrance: ProceduralModel, 44 unions + 24 wedges; Studio export is LZ4 binary with
  union data in SSTR; decodable with local Python 3.14 (no zstd needed).
- Golden Of The Void (741 studs; Humanoid, BodyGyro/Position, 4 emitters), Celestial Body
  (CylindricalConstraints, welds, 10 emitters), Glitch Effect (18 Motor6D, 36 emitters,
  sounds, lights): inspected.
- Neon Dimension Skybox face IDs: Bk 95326668766504, Dn 71338459040195, Ft 100399867879564,
  Lf 80800073451994, Rt 114788781015895, Up 136071993579760.

## Left
1. Write tools/rbxm_to_rbxmx.py (binary -> sanitized rbxmx; allowlist Model/Folder/parts/
   unions/meshes/decals/textures/SurfaceAppearance; drop scripts, joints, constraints, movers,
   humanoids, emitters, lights, sounds, tags, attributes; force anchored + no collide/touch/query).
   Draft was refused (no worktree write access) - recreate it.
2. build_place.py: hoist <SharedStrings> to root of the rbxlx (current slice would nest it).
3. Export the 4 models, convert to assets/zone-models/<id>.rbxmx, clone/scale them in
   ZoneAssetParts outside the chase walls; update ZoneAssetParts spec part count.
4. Verify WaterMotion moves in Studio; decide zone-local skybox panels (or document obstacle).
5. Neutral-light screenshots, launch/long return, world + regression specs, rebuild place,
   update TESTS/CURRENT/audit, report to Pam. No publish/upload/purchase/access changes.

## Next step
Get a worktree with write access, commit the existing WIP first, then item 1.
