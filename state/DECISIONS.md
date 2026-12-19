# Decisions

Record date, task, choice, reason, affected files and any superseded choice.

- 2026-12-18 | 01 | Build from scratch off main; branches ask-22/ask-24 (prior Python/src layout) treated as reference only | Owner chose option B | all
- 2026-12-18 | 01 | requirements/ taken from /home/bbs/code/requirements/PAM-Mission (newer MASTER.md with Studio/Rojo section); sources untouched | newest set | requirements/, state/, START.md
- 2026-12-18 | 01 | No Rojo/Luau toolchain: npm test uses JS mirror + parses Config.luau for constants | repeatable with no install | tests/node
- 2026-12-18 | 02 | LaunchMath lives in shared/, not server/ | client risk prediction needs the identical math; server stays authoritative via ShotLogic | src/shared/LaunchMath.luau
- 2026-12-18 | 02 | Server times the hold itself; client's claimed elapsed is only validated (tolerance 1s) | cannot trust client timestamps | ShotLogic, ShotService
- 2026-12-18 | 02 | Charge = meter tier multiplier; power fixed per profile; tier meter thresholds .55/.78/.90/.96, period 2s | tunable in Config | Config.luau
- 2026-12-18 | 02 | Alley runs along -Z; one shared pad and alley, eight personal spawn slots | graybox simplicity | WorldBuilder
- 2026-12-18 | 01 | Dev saves: Studio/PlaceId 0 uses `_Dev` store name | isolation from production keys | DataService
- 2026-12-18 | 01 | Review fixes: DataService commits judged by a per-write stamp in the returned record, saves require lock ownership (lost => stop saving), renewAll renews all leases; cheeks use Weld C0; camera recovery tied to flight generation; ProfileSync limited 3/10s | Cy review | DataService, SpitAnimator, FlightController, Bootstrap.server
- 2026-12-18 | 03 | Wall is a per-run server record (start, speed, RUN time); clients draw it. No server Part | replicating a moving Part for 8 walls is jittery and the server only needs the maths; cleanup removes the record | ChaseService, WallVisual
- 2026-12-18 | 03 | Wall starts at landing + LaunchMath.lead (+ Config.Chase.WallSpawnOffset, default 0); runner and wall race to one line at FinishTolerance (2 studs) from the pad | keeps balance.md spare-seconds exact to ~0.1 s and removes any unfairness between lines | ChaseMath, Config.Chase
- 2026-12-18 | 03 | Wall speed, rarity and the creature roll use the actual landing distance (impact projected on the alley from the pad), not the nominal shot; ShotResult.rarity/risk now use it too | acceptance: use actual landing distance | ShotService, ChaseMath
- 2026-12-18 | 03 | Movement validation: server sets WalkSpeed, samples HumanoidRootPart each Heartbeat, clamps progress beyond speed*time+ProgressSlack(8) back to the legal point; RunFinishClaim only requests a re-sample | client owns character physics; a claim proves nothing | ChaseService
- 2026-12-18 | 03 | Reveal teleports the avatar to impact on the server (anchored, frozen); the "cinematic move" is the client camera swoop plus carry pose | server authority over position | ChaseService, ChaseClient
- 2026-12-18 | 04 | Run IDs increment per charge (one per run per player); begin allowed from Idle/Resolved only; abort is Resolved(aborted) from any live phase, Charging -> Idle | illegal transitions rejected | RunLogic
- 2026-12-18 | 04 | Tie epsilon 0.0167 s; capture also allows wall-ahead slack of wallSpeed*eps so the tie rule is never pre-empted | tie goes to the runner | ChaseMath
- 2026-12-18 | 04 | Capture freezes the runner CaptureSeconds (1.8) for the squash, returns them to the pad and drops the shot cooldown; the next charge is refused until then | immediate retry without double-spawn races | ChaseService
- 2026-12-18 | 04 | Profile v2 adds `inventory`; items carry a server GUID so an award is idempotent; dirty only on award | persistence rules | DataService, RunLogic
- 2026-12-18 | 03 | Creature names and walls/colours are placeholders from collection.md plus invented originals (3 per rarity); proximity sound uses rbxasset://sounds/electronicpingshort.wav | no asset ids available; art pass replaces | Config
- 2026-12-18 | 03 | Review (Rex): finish line is the visible SafeLine (z = Config.World.SafeLineZ); landing distance, wall start and crossing times are measured from it; FinishTolerance removed; client prediction (shot distance) is ~12 studs optimistic vs server landing | one physical line decides the result | ChaseMath.home, ShotService, ChaseService
- 2026-12-18 | 03 | Review (Rex): movement validation is a leaky bucket (refill WalkSpeed*1.25/s, cap 12 studs) against the last accepted position plus a region check (|x|<=60, y<=60); violations revert the avatar | stationary-then-teleport and off-world finishes must award nothing | ChaseMath.acceptStep, ChaseService
- 2026-12-18 | 03 | Review (Rex): wall appears at Reveal for all clients and holds at its start until RUN; creature rolled at Reveal | brief: wall farther down alley frozen until RUN; roll on impact | ChaseService, ChaseClient, WallVisual
- 2026-12-18 | 04 | Review (Rex): placement option sends PlaceCreature; server marks `item.placed` once (validated, rate-limited). It is a handoff only; passive income and base slots belong to Economy | brief: placement option must be usable | ChaseHud, ChaseService, RunLogic.place
- 2026-12-18 | 03 | Review (Rex): SpeedTolerance 1.0 (was 1.25); ProgressSlack 12 is a one-off start/bank allowance, not a rate | sustained extra speed must not be funded | Config.Chase, ChaseMath.acceptStep
- 2026-12-18 | 03 | Review (Rex): Countdown and Escape entry re-place the frozen avatar at the impact point | skipped Reveal frames | ChaseService.placeAtImpact
- 2026-12-18 | 03 | Review (Ula): acceptStep allowance = banked spare (<=12) + WalkSpeed*elapsed interval; bank re-capped after each step | honest hitches must not roll back | ChaseMath.acceptStep
- 2026-12-18 | 03 | DataService.realBackend pcalls GetDataStore; unavailable DataStore (unpublished place) yields a read-only session | found in Studio runtime test | DataService
- 2026-12-18 | 03 | Review (Dee): bank cap = ProgressSlack(4) + speed*MaxStallSeconds(1.0), so honest replication stalls up to 1 s catch up; idle-teleport reach is bounded by the same cap (~24 studs at speed 20) | stale-sample catch-up | ChaseMath.bankCap
- 2026-12-18 | 03 | Review (Dee): HUD readouts and the progress bar live in one top UIListLayout stack; all widths scale-based | phone landscape/portrait; bottom corners are touch controls | ChaseHud
- 2026-12-18 | 03 | tools/build_place.py + npm run build:place generate an .rbxlx from src/ without Rojo | Studio verification without Rojo | tools, package.json
