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
