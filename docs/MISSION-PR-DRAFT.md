# Spit a Brainrot!

Draft for the mission PR against `main`. Do not open as release-ready until the outstanding checks in `docs/RELEASE-READINESS.md` and `state/TASKS.md` are reconciled. Rewrite this description to reflect the actual final branch and evidence.

## Mission work

1. Foundation and launch: Roblox project, server-authoritative charging and launch, profile persistence, initial world and client controls.
2. Chase and banking: chase timeline, wall, capture and safe return, creature award and placement.
3. Economy and world: bases, passive pad income, collection, upgrades, creatures and themed zones.
4. Interface and progression: HUD, settings and guide, inventory and menus, rebirth, prestige, index, mutation and fusion.
5. Social, events and store: trades and gifts, achievements and leaderboards; timed rewards and events; server-side store entitlements and receipt handling. All products remain disabled and without IDs.
6. Polish and release readiness: title cleanup, reduced-motion creature animation, passive-income correction, grass and perimeter, music routing, and release evidence and plans. The supplied music ID is configured and looped; rights, eventual-experience access and human audibility remain unverified. Continue this section as the task is completed.

## Verification and limitations

At the current dirty worktree: `npm test` 307 passed; eight Studio server specs 0 failures; solo passive-income idle/place/remove with an in-memory backend passed (T-031); three scripted chase cleanup cycles returned ready (T-032); world boundary checks and scripted two-client late-game/movement checks are recorded in T-036; T-037 records a successful server-validated return using a server-injected shot, elevated fixture speed and scripted movement. T-038 records separate-process memory samples; attribution remains unresolved. T-039 records local music loading, looping and volume routing, without a human audibility check. T-040 reproduces the unresolved expired trade-proof ambiguity and tests the conservative wait. T-041 fixes a same-server session-fencing defect in an injected-backend regression. T-042 explores a bounded abstract candidate model; neither establishes the trade protocol. T-043 verifies an extracted review archive with Node 22.22.1 and Python 3.14.4: tests passed and rebuilding reproduced the included place hash. The source tree contains uncommitted changes, and the local candidate place SHA-256 is `4d3a35937f7386efb1d644a2264499f49995e17fa594a4c08798b4234e136f24`. These observations are not full release acceptance.

Pending: active eight-player profiling on representative devices, repeated full-input runs and resource-growth checks, published DataStore rejoin and cross-server services, final audio/art and licensing, the documented stale trade-recovery reservation limitation, and owner-controlled Store go-live decisions. See the test plan and task rows for details. Nothing was published or purchased.


## Decisions and resources needed before release acceptance

- Establish and review a safe durable trade recovery and retention/migration design; ambiguous historical records require authoritative evidence or a separately authorized owner decision. T-042 is a bounded model, not a protocol proof.
- Arrange eight simultaneous testers and representative physical devices for active gameplay, input, audio and performance; repeat longer memory controls with usable attribution.
- Obtain explicit approval for the documented separate private test environment, its owner and named testers before creation, publication or access changes; then verify DataStore/rejoin and cross-server services.
- Verify music asset ownership, usage rights and access for the eventual experience; independently listen on target clients. Finish the remaining art/audio and placeholder audit. Store products remain disabled unless the owner later approves their go-live work.
- Review the uncommitted changes, reconcile the phase acceptance rows and decisions, commit the final intended source, rerun tests from a clean checkout, build and source-verify the exact final place, then update this draft with final evidence. Opening a PR does not imply release approval.
