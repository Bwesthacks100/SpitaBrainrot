# Architecture and module ownership

Rojo mapping (`default.project.json`): `src/shared` -> ReplicatedStorage.Shared, `src/server` -> ServerScriptService.Server, `src/client` -> StarterPlayerScripts.Client. Workspace folders (Lobby, Bases, Alley, Shops, Events, SafeLine) are declared in the project and populated by `WorldBuilder`.

Principle: the server owns money, run outcomes, rewards, movement validation and inventory. The client only displays and requests.

| Module | Owner task | Responsibility |
|---|---|---|
| shared/Types | Foundation | Type contracts only |
| shared/Config | Foundation | All tuning (balance.md); one `Key = value,` per line (the node test parses it). Widths across the alley derive from `World.AlleyWidth` through `local HALF` as plain arithmetic, evaluated by `tests/node/mirror.js` `value()` (ASK-52) |
| shared/Remotes | Foundation | Declares/creates RemoteEvents; add new names to `NAMES` |
| shared/Util | Foundation | runOnce guard, clamp, rate limiter, deepCopy |
| shared/LaunchMath | Launch | Pure distance / risk / rarity / arc math, used by server and client prediction |
| server/Bootstrap.server | Foundation | Single server entry; guarded once; starts services |
| server/DataService | Foundation | Versioned profiles, session lock, dev namespace, read-only after failed load |
| server/WorldBuilder | Launch / World | Lobby, alley, 12 zone segments, plaza + spit fountain, 8 bases, shops, station markers, sky, training stations (treadmill paint, pad and sign per look) |
| shared/TrainingMath | Progression | Pure training tiers, gains, purchase checks and the treadmill sign text |
| client/TrainingFx | Progression | Station belt, look emitters, outline and light (near only, graphics and reduced motion), run animation, popups, HUD |
| server/ShotLogic | Launch | Pure shot session rules (validation, tiers, cooldown) |
| server/ShotService | Launch | Remote wiring, pad check, rate limit, impact computation |
| client/Bootstrap.client | Foundation | Single client entry; wires controllers |
| client/InputController | Launch | Mouse / touch / gamepad hold, release, cancel |
| client/ChargeMeter | Launch | HUD: meter, tier, risk, counter, best |
| client/SpitAnimator | Launch | Breath, cheeks, lean, glow, recoil |
| client/CameraRig | Launch | Follow camera; `recover()` is idempotent |
| client/FlightController | Launch | Ball, trail, speed lines, splash, counter, best |
| shared/ChaseMath | Chase | Pure wall/gap/progress/crossing-time/tie maths (server authority + client display) |
| server/RunLogic | Banking | Pure run state machine (Idle..Resolved), first-resolution-wins, the only inventory award |
| server/ChaseService | Chase/Banking | Per-player run timeline, freeze/unfreeze, movement validation, capture/success, cleanup |
| client/ChaseClient | Chase | Reacts to RunState/RunSync: reveal, cinematic camera, carry pose, escape HUD, squash |
| client/ChaseHud | Chase/Banking | Arrow, distance, gap, progress, proximity sound, shake, success/capture panels |
| client/WallVisual | Chase | Draws every runner's wall from server state |
| client/ClientState | Foundation | Display-only mirror of server values |
| shared/EconomyMath | Economy | Pure money maths: income, slots, bulk upgrade plans, offline earnings, time to first upgrades |
| server/EconomyLogic | Economy | Pure profile ops: place/swap/collect/sell/favorite/upgrade/accrue/offline claim, display snapshot |
| server/EconomyService | Economy | Validated rate-limited `EconomyRequest`, prompts, walk-over, accrual loop, per-base display |
| client/ShopClient | Economy | Minimal interface: cash, offline summary + daily estimate, Power/Speed shop with per-button prices, base manager (place/favourite/sell/swap/unplace, all upgrades, spit styles); full UI is the Interface task |
| client/CreatureAnimator | World | Local idle animation of displayed creatures (catalog `idle` key) |
| client/CreatureAudio | World | Plays the catalog `sound` at the reveal |
| client/SpitStyle | World | Renders the equipped spit cosmetic (ball, aura, trail, impact ring) from WorldData.spitStyles |
| shared/EconomyText | Economy | Pure label text for the base manager (header, storage, estimate, pad lines), refreshed from each snapshot |
| shared/WorldData | World | Roster (108 creatures + recipes), 12 zones, spit styles, compressed travel `localDistance`, base layout |
| shared/CreatureModel | World | Builds a distinct original part model from a roster recipe |
| shared/UiLayout | Interface | Pure layout: device class, scale, safe margins, rail columns, every always-visible rectangle (mirrored in tests/node/uimirror.js) |
| shared/TutorialLogic, SettingsLogic | Interface | First-run steps/rules and the settings validator |
| server/UiService | Interface | `UiRequest` (setting, tutorial) validated, rate limited, saved; `UiSync` |
| client/UiKit, Menus, Hud | Interface | Scaled canvas and widgets; one-menu-at-a-time registry with controller focus and rail buttons; stats/banner/rails, collapse during a chase |
| client/SettingsMenu, SettingsApply, TutorialClient, ShopClient | Interface/Economy | Settings screen and their effects; guide panel and arrows; the economy screens inside the shared framework |
| shared/ProgressionMath | Progression | Rebirth goals and rewards, prestige, perks, titles, effects, exclusives, machine odds, fusion ladder |
| server/ProgressionLogic, ProgressionService | Progression | Pure index/rebirth/prestige/machine/fusion with txn guards and rollback; validated preview -> confirm requests |
| client/ProgressionClient, RebirthEffects | Progression | Index, Rebirth, Mutation Machine and Fusion screens; titles and effects over avatars |

Rules for later tasks: new remotes go through `Remotes.NAMES`; new tuning goes in `Config`; every server remote handler rate-limits and validates types; add pure logic beside a node mirror when practical; run `npm test` before handoff.

Shot flow: client `ChargeBegin` -> server checks pad + cooldown and starts its own clock -> client `ChargeRelease(claimedElapsed)` -> server compares claim to its clock, checks pad again, computes meter -> tier -> distance and impact, updates personal best, broadcasts `ShotResult`. Cancel or any rejection clears the session without a cooldown.

Chase flow: `ChargeBegin` -> `ChaseService.canStart` (one live run per player) -> `RunLogic.begin` (new run ID). A validated release calls `ChaseService.onLaunch` (server rolls the creature from the landing-zone rarity; wall speed/start from the landing distance). Timeline on fixed deadlines: Flight -> Reveal (avatar moved to impact, frozen, carry attached) -> Countdown (3 s) -> Escape (server sets WalkSpeed, wall record starts). Each Heartbeat the server samples the runner, clamps impossible progress, interpolates the finish crossing time and compares it with the wall's (`TieEpsilon`, tie to runner). `RunLogic.settle` is the only code that appends to `profile.inventory`. Capture freezes the runner for `CaptureSeconds`, returns them to the pad and clears the shot cooldown. Death, reset (`CharacterRemoving`) and `PlayerRemoving` run `cleanup`. The wall is a per-run record, not a server Part; clients draw it from `RunState` and `RunSync`.

Economy flow: `EconomyService.attach` (after the profile loads) converts time since `lastLogout` into pending offline earnings (once per logout) and pushes `EconomySync`. Every second the server accrues income onto occupied pads (`EconomyLogic.accrue`) and refreshes the base display. `EconomyRequest(action, a, b)` is rate limited and validated, then calls `EconomyLogic`; money only changes inside `EconomyLogic`. `PlaceCreature` (chase result panel) now assigns the first free pad and refreshes the base.

Compressed travel: `ShotService` computes the logical landing distance, `WorldData.localDistance` maps it to a physical stretch of the alley, and `ChaseService.onLaunch` scales wall start, wall speed and the runner's WalkSpeed by physical/logical so races last the same seconds. Rarity, spare seconds and item distance stay logical. Profile v3 fields: placements, padCash, baseLevel, upgrades, offline.

Interface flow: `UiKit.build` makes one ScreenGui (CoreUISafeInsets) with a scaled canvas; `UiLayout.rects` places stats, banner and the two rails; menus register with `Menus.register` and (optionally) `Menus.registerButton` so the rails show only available features. `UiRequest` stores settings and the guide stage; the guide observes server events and snapshots.

Progression flow: profile v4 adds `progression`, `discovered` (kept after a sale), `tutorial` and full `settings`. `RunLogic.settle` records the discovery at the award; `EconomyLogic.padRate` and the Reveal roll read the permanent rebirth/prestige bonuses. `ProgressionRequest` previews return a one-time txn the confirm must present; each commit is atomic (rolled back on error) and replay-guarded.
