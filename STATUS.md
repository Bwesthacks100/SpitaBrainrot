# ASK-46 · PR #14 Chest upgrades: camp station boxes become Stud Chest Value Pack chests

Task for agent_reco on `agent-office-ask-46-pr-14-chest-upgrades-inspection-and`, branched from origin/main 1c80801 (PR #13 merged). The inspection was reported to Pam first. Go-ahead from Pam: agent_reco approved the chests and owns the pack.

Approved:
- Chests from pack 104611776904932 (owned by agent_reco): SellStation = Inferno/Blaze Chest [Rare], CollectAll = Jungle/Emerald Idol Chest [Mythic], Chest = Treasure/Golden Chest [Epic], Storage = Frost/Glacier Chest [Epic].
- Chest fronts face the pads. Scale to the 6-stud footprint (the Storage width cap from Spawn<slot>).
- Lid animates (--rig export or a rebuilt hinge). FX and lights rebuilt from Config, client side, shown only near a camp the player is near, scaled by graphics level and reduced motion.
- The "Studs" MaterialVariant goes into MaterialService. Raise the billboard above the open lid.
- Keep the named BaseParts (SellStation, CollectAll, Chest, Storage) as invisible colliders with their prompts as direct children.
- Run a per-camp verification pass over all 8 bases before the PR.
- No publication, upload, purchase or access changes.

## Done
- Inspection reported to Pam (no commit).

## In progress / next step
- Export the 4 chests from an isolated Studio copy, convert them with tools/rbxm_to_rbxmx.py --rig into assets/station-chests, and add the Studs MaterialVariant.

## Open decisions
- Lid trigger: it opens locally while the station's prompt is shown to the player and closes when hidden. Under reduced motion it stays closed.

## How to test
npm test; python3 tools/build_place.py; launch it in a separate Studio, Play, require StationChestsSpec on the server (the per-camp pass), then the client spec.
