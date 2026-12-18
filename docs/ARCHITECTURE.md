# Architecture and module ownership

Rojo mapping (`default.project.json`): `src/shared` -> ReplicatedStorage.Shared, `src/server` -> ServerScriptService.Server, `src/client` -> StarterPlayerScripts.Client. Workspace folders (Lobby, Bases, Alley, Shops, Events, SafeLine) are declared in the project and populated by `WorldBuilder`.

Principle: the server owns money, run outcomes, rewards, movement validation and inventory. The client only displays and requests.

| Module | Owner task | Responsibility |
|---|---|---|
| shared/Types | Foundation | Type contracts only |
| shared/Config | Foundation | All tuning (balance.md); one `Key = value,` per line (the node test parses it) |
| shared/Remotes | Foundation | Declares/creates RemoteEvents; add new names to `NAMES` |
| shared/Util | Foundation | runOnce guard, clamp, rate limiter, deepCopy |
| shared/LaunchMath | Launch | Pure distance / risk / rarity / arc math, used by server and client prediction |
| server/Bootstrap.server | Foundation | Single server entry; guarded once; starts services |
| server/DataService | Foundation | Versioned profiles, session lock, dev namespace, read-only after failed load |
| server/WorldBuilder | Launch (World extends) | Graybox world generation |
| server/ShotLogic | Launch | Pure shot session rules (validation, tiers, cooldown) |
| server/ShotService | Launch | Remote wiring, pad check, rate limit, impact computation |
| client/Bootstrap.client | Foundation | Single client entry; wires controllers |
| client/InputController | Launch | Mouse / touch / gamepad hold, release, cancel |
| client/ChargeMeter | Launch | HUD: meter, tier, risk, counter, best |
| client/SpitAnimator | Launch | Breath, cheeks, lean, glow, recoil |
| client/CameraRig | Launch | Follow camera; `recover()` is idempotent |
| client/FlightController | Launch | Ball, trail, speed lines, splash, counter, best |
| client/ClientState | Foundation | Display-only mirror of server values |

Rules for later tasks: new remotes go through `Remotes.NAMES`; new tuning goes in `Config`; every server remote handler rate-limits and validates types; add pure logic beside a node mirror when practical; run `npm test` before handoff.

Shot flow: client `ChargeBegin` -> server checks pad + cooldown and starts its own clock -> client `ChargeRelease(claimedElapsed)` -> server compares claim to its clock, checks pad again, computes meter -> tier -> distance and impact, updates personal best, broadcasts `ShotResult`. Cancel or any rejection clears the session without a cooldown.
