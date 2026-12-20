# Spit a Brainrot!

Original eight-player Roblox simulator in Luau. A longer spit gives a better creature and a faster pursuing wall.
This repo is built by the PAM mission; start every session with `requirements/MASTER.md`, then `state/CURRENT.md` and `state/TASKS.md`.

## Status
Phases 01–11 are implemented with partial Studio verification. Polish and release acceptance remain pending; see `state/TASKS.md`, `state/TESTS.md`, and `docs/RELEASE-READINESS.md`.

## Setup
1. Install Node.js and Python 3 for the tests and built-in place builder. Rojo and its Studio plugin are optional for live synchronization.
2. `rojo serve` in this folder, then **Connect** from Studio on an empty Baseplate (delete the baseplate part; the script builds the world).
   Or run `npm run build:place` and open `build/SpitABrainrot.rbxlx` in Studio; Rojo can also build the project.
3. Game Settings -> Players -> Max Players = 8 (cannot be set from scripts).
4. Press Play. Output should show exactly one `[Spit] server bootstrap` and one `[Spit] client bootstrap` per client.

The supplied music asset is configured, but its usage rights, access in the eventual experience and human audibility remain unverified. Trade recovery remains a release blocker; see `docs/TRADE-RECOVERY-RISK.md`.

Do not publish without the owner's approval.

## Controls
Walk onto the purple pad. Hold left mouse, the touch **Hold / Spit** button or controller R2, then release.
Release near the peak for longer shots; releasing early gives intentional short shots. `X` / controller B or X / touch **Cancel** cancels.
`R`, controller Y or the top-right button toggles reduced camera motion (saved in the profile).

## Tests
```
npm test
```
Needs only Node (no install). It checks the Rojo mapping, that mapped files exist, that each bootstrap is guarded to run once, persistence guard rails, and a JS mirror of the balance and shot math whose constants are parsed from `src/shared/Config.luau`.
It does **not** execute Luau. `tests/studio/Launch.spec.luau` runs the real modules in Studio (see its header).

## Saves
`DataService` uses `SpitBrainrotProfiles_Dev` in Studio or unpublished places, and `SpitBrainrotProfiles` only in published servers. A failed load makes the session read-only so defaults can never overwrite real data.

Module ownership: `docs/ARCHITECTURE.md`.
