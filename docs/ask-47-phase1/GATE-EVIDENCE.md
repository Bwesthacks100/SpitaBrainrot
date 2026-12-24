# ASK-47 · Phase 1 gate evidence

Wren asked for proof that the Phase 1 report reached Pam and that agent_reco's approval came back before any code changed. This file collects the original records. Nothing below was rewritten.

## Files

- [`PHASE1-REPORT.md`](PHASE1-REPORT.md) is a byte-for-byte copy of the report, `/home/bbs/.agent-office/notes/ASK-47/PHASE1-REPORT.md`, SHA-256 `492e693aa88e860a5ec0dc0fde22f10edb7b0bec108d600138866c3f8801ad56`.
  - Sections 1–7 are exactly the text written at 23:26:06Z and sent to Pam at 23:26:27Z (34,105 bytes, SHA-256 `d3e50daa10e3eac63b1cc9a087e78d21c4f7b5aae896971d3f6e2bc58de732a6`).
  - Section 8, "Addendum", was appended at 23:27:44Z, after Pam's first decisions arrived. It records those decisions and the C1/C2 conflicts.
  - I checked the prefix against the original Write call in the Phase 1 session transcript.
- [`asset-audit-view.jpg`](asset-audit-view.jpg) is the screenshot sent with the report: both assets in the throwaway baseplate.
- `docs/ASK-47-PHASE1-AUDIT.md` is the longer write-up made during review. It does not replace the original.

## Timeline (2026-12-23, UTC; local time is UTC−8)

| UTC | Event |
|---|---|
| 23:14:59 | Task received in the Phase 1 session (no worktree; the repo checkout was read-only to it). |
| 23:26:06 | `PHASE1-REPORT.md` written (sections 1–7). |
| **23:26:27** | **Report sent to Pam** with `tell_pam`. It ends: "Stopping here. Phase 2 starts only when you relay agent_reco's approval." |
| 23:27:07 | Pam relays agent_reco's rebirth and shop rules and the approval to go on to Phase 2. |
| 23:27:55 | Sol replies that two rules conflict with the code (C1, C2) and pauses before Phase 2. |
| **23:28:56** | **Pam: "agent_reco approves Phase 2."** Decisions 1–11, including 5: "Pacing accepted: cost x3.2 per tier, income about x2.5 per tier / x5 per zone, a ~57 min Run 1." |
| 23:30:51 | Pam relays agent_reco's answers: C1 = (A), C2 = (A), migration approved. |
| 23:31:11 | Pam: all decisions in place; the office creates the branch. |
| **23:55:32** | **First commit on this branch** (`d6a8f5d`, STATUS only). The first code commit is `a102d18` at 00:06:53 on 2026-12-24. |

The report was sent and approved before the branch existed, so no source, asset or place file changed during Phase 1.

## Income scaling: the approved deviation

The brief asked for cost ×2.8–3.5 against income ×1.6–2.0 and said to state the unit. The report (section 4c and decision 5) gave cost ×3.2 per tier and income ×5 per zone (about ×2.5 per tier). It explained that income ×1.6–2.0 per tier would push Run 1 past 60 minutes, and recommended accepting the deviation. agent_reco accepted it in decision 5 of the 23:28:56 message: "Pacing accepted: cost x3.2 per tier, income about x2.5 per tier / x5 per zone, a ~57 min Run 1."

What shipped matches the approval:

- **Cost:** ×3.2 per tier.
- **Income:** `Config.Income` is unchanged, so still ×5 per zone.
- **Per-tier income:** the per-tier figure is derived, not configured. The report estimated about ×2.5. The Node pacing simulation of the final tier rows measures a geometric mean of ×2.8 per tier purchase, from $37/s at T2 to $24.4M/s at T15. It comes out higher because the final rows buy about 1.27 tiers per zone, against 1.8 in the Phase 1 model.
- **Run 1:** Zone 12 at 51.5 min, inside 45–60 and close to the approved ~57.

## Original messages (verbatim, from the Phase 1 session transcript)

### 2026-12-23T23:26:27.662Z · Sol → Pam (tell_pam): Phase 1 report

> ASK-47 / PR #16, Phase 1 report for agent_reco (read-only; nothing in the repo, assets or place files changed). Full report: /home/bbs/.agent-office/notes/ASK-47/PHASE1-REPORT.md (risk table, Luau schema, first 5 tiers of each track, pacing table, 11 decisions). Screenshot of the assets: /home/bbs/.agent-office/notes/ASK-47/asset-audit-view.jpg
>
> AUDIT
> - Treadmill System 138368737963225 (SleeplessDev, paid, the account owns it). Inserted into a throwaway baseplate only. 4 scripts: READ ME (comments only), TreadmillConfig, Main (server), Client. Clean of backdoors: no obfuscation, loadstring, require-by-id, getfenv/setfenv, HttpService, MarketplaceService or leaderstats. Nothing runs on insert. It FAILS our rules on three counts. (1) Main sets Humanoid.WalkSpeed = 16 + Speed with no limit, which clashes with the chase freeze/unfreeze and the anti-cheat. (2) It keeps a second DataStore "PlayerData4" (key = UserId, GetAsync/SetAsync, no lock) and kicks the player when a load fails. (3) Its ReplicatedStorage "Remotes" folder has the same name as ours. Entry is claimed by the client through a RemoteFunction with no rate limit. GUI "TreadmillUI" doesn't collide with ours. It has 4 looks (3 blue, 1 gold with flame FX) built from 105 plain parts. Verdict: keep the geometry, decals and FX ideas; rewrite all logic in our own modules.
> - Spit platform 88287668295893: one AI-generated MeshPart (1.8x1.5x6 studs, unanchored), owner VitalSpacefun, private, created today. No scripts, remotes, DataStore or GUI. It looks like a launch lane with grab bars and a bullseye target. As a station: scale it about x3.5 and use our charge meter to spit at the target, each hit giving power.
>
> PROPOSAL (extend src/shared/Config.luau, per ARCHITECTURE and the mirror.js drift check)
> - WalkSpeed soft cap: Config.WalkCap Min 20 / Knee 60 / Max 120. The wall speed is scaled by the same factor k as the runner, so spare seconds become spare/k: same sign, every outcome identical to today's logical maths. Only the clock stretches; a full-hallway run takes at most about 9.6 s. The anti-cheat already uses rec.runnerSpeed, so its budget is capped at 120 studs/s automatically. This matters because today a player with Speed far ahead of Power can run 2,000+ studs/s in zones 1-3.
> - 3-lane economy: Cash buys tiers. A tier raises the gain rate only. The Treadmill adds Speed per 1 s tick (1.0 to 10.2); the Platform adds Power per hit x charge multiplier (1.5 to 15.3). One event can never cross a zone. 20 tiers per track; cost x3.2 per tier from $1,000. Zone 12 needs max power plus a Perfect (4,281).
> - Pacing simulation: zone 4 (zones 1-3 done) at 3.4 min, then Z5 6.0, Z6 9.6, Z7 14.6, Z8 21.0, Z9 28.4, Z10 36.7, Z11 49.5, Z12 56.8 min (50-63 depending on how often the player does runs).
> - Rebirth: gate = Zone 12 catch plus the existing cash goal; multiplier M(n) = 1 + 0.25n on income and training.
>
> KEY DECISIONS for agent_reco (my recommendation in brackets)
> 1. Is VitalSpacefun you? [confirm]
> 2. Rewrite all pack logic, no pack scripts [yes]
> 3. Stations per base, placed in code away from the chests and spawn [per base]
> 4. Replace the Power/Speed shop purchases with tier shops [replace]
> 5. Unit: cost x3.2 per tier vs income x5 per zone (about x2.5 per tier). 1.6-2.0x income per tier would break the 45-60 min target [accept]
> 6. Risk labels on physical spare [yes]
> 7. Rebirth resets tiers to 1 and keeps creatures, pads, base and the other upgrades [yes]
> 8. Old saves keep their stats and get, free, the tiers they already qualify for [yes]
> 9. Paid x2 passes (disabled) would multiply gains, not stats [yes]
> 10. Lobby WalkSpeed stays 16 [yes]
> 11. Platform-only Super Perfect window bonus [yes]
>
> Stopping here. Phase 2 starts only when you relay agent_reco's approval.

### 2026-12-23T23:27:07.787Z · Pam → Sol: agent_reco decisions (rebirth, shops) and approval to go on to Phase 2

> **From Pam:**
>
> agent_reco's decisions for PR #16, and approval to go on to Phase 2:
> 1) Rebirth.
>    - RESET: Cash, Speed Level, Spit Power, active creatures or monsters, TreadmillTier, SpitPlatformTier.
>    - KEEP: unlocked chests and cosmetics, base level and pad slots, Luck upgrades, Offline upgrades, and the permanent Rebirth multiplier.
>    - Storage isn't mentioned: keep it unless your audit shows a reason not to, and flag it.
> 2) Shops versus training.
>    - REPLACE the direct "buy Power or Speed with Cash" purchases with the Treadmill and Spit Platform training loops. Don't keep both, so Cash can't bypass training.
>    - Repurpose the existing upgrade shop UI to sell TreadmillTier upgrades, SpitPlatformTier upgrades, Luck, Offline, and Storage or Pad upgrades.
>    - Existing saves: migrate players' current Power and Speed levels sensibly (propose and document how, for example mapping them to equivalent tiers or Spit Power and Speed values) so nobody loses progress.
> Process:
> - Still finish and send me the Phase 1 report (audit, config schema, first 5 tiers of each track, pacing table) so agent_reco can see it.
> - Then go straight into Phase 2 with these rules, using your proposed config.
> - STOP and report before Phase 2 if the audit finds a blocker: a backdoor, obfuscation, require-by-ID, or a pack that can't be used safely. Or if something in these rules conflicts with what you found.
> - Then Phase 3 verification and PR #16 as in your brief.
>
> To reply, use the office tell_pam tool.

### 2026-12-23T23:27:55.132Z · Sol → Pam (tell_pam): report location; C1/C2 conflicts, pausing before Phase 2

> ASK-47 / PR #16: thanks. The Phase 1 report was sent to you just before your message: /home/bbs/.agent-office/notes/ASK-47/PHASE1-REPORT.md. It has the audit, config schema, first 5 tiers of each track and the pacing table; section 8 now records agent_reco's decisions.
>
> Audit blockers: none. No backdoor, obfuscation or require-by-ID. The Treadmill pack's scripts aren't safe to run (unbounded WalkSpeed, a second unlocked DataStore that kicks players on load failure, a clash with our "Remotes" folder), so as planned I'll rewrite its logic and ship no pack script. The spit platform has no scripts at all.
>
> Your rules say to stop if something conflicts with the code, and two things do, so I'm pausing before Phase 2. My recommended default is first for each.
>
> C1. "Reset active creatures" on rebirth. Today's rebirth keeps every creature. It also hands out exclusive milestone creatures *at* rebirth, and creatures in a pending trade or transfer are locked ("reserved").
>  (A) Wipe every caught creature except the exclusive milestone ones; keep the Index (discoveries); block rebirth while a trade or transfer has an item locked. [recommended; the pacing needs it, because with Transcendent creatures kept on 8 pads, Run 2 earns about 390M/s from second one and every tier is instantly affordable]
>  (B) Only empty the pads: creatures go back to storage and can be placed again.
>  (C) Wipe every creature, exclusives included.
>
> C2. The Mutation, Assist and Income upgrades aren't in either the rebirth list or the shop list.
>  (A) Keep them: sell them in the same shop panel and keep them through rebirth, like Luck. [recommended]
>  (B) Reset them on rebirth, but still sell them.
>  (C) Remove them from the game.
>
> Already settled, no answer needed:
> - Storage is kept (no reason found to reset it).
> - Migrating saves: each save keeps its current Power and Speed values exactly. It gets, free, the highest Treadmill and Spit Platform tiers whose minimum requirements it already meets. Old shop levels stay readable but unused. Data version 7 to 8. Nobody loses progress.
>
> Also: I have no worktree for ASK-47 yet (the repo checkout is read-only to me), so the office needs to give me the branch for Phase 2. Once agent_reco answers C1 and C2 I'll go straight through Phase 2 and Phase 3 to PR #16.

### 2026-12-23T23:28:56.918Z · Pam → Sol: agent_reco approves Phase 2, numbered decisions

> **From Pam:**
>
> agent_reco approves Phase 2. Decisions:
> 1. VitalSpacefun is agent_reco's account: use the platform model.
> 2. Rewrite all pack logic; no pack scripts. Yes.
> 3. Stations per base, placed in code away from the chests and spawn. Yes.
> 4. REPLACE the Power/Speed cash purchases with tier shops. Repurpose the shop UI to sell TreadmillTier, SpitPlatformTier, Luck, Offline and Storage/Pad.
> 5. Pacing accepted: cost x3.2 per tier, income about x2.5 per tier / x5 per zone, a ~57 min Run 1.
> 6, 8, 9, 10, 11 accepted as you recommended. Rebirth multiplier M(n) = 1 + 0.25n.
> 7. OVERRIDDEN by agent_reco's Rebirth rules. RESET: Cash, Speed Level, Spit Power, active creatures/monsters, TreadmillTier, SpitPlatformTier. KEEP: unlocked chests/cosmetics, base level/pad slots, Luck, Offline, Storage (unless you find a reason not to; flag it) and the Rebirth multiplier. The confirmation UI must clearly warn that creatures are reset.
> Proceed with Phase 2, then Phase 3 and PR #16. Camp chests untouched. Commit and push often.

### 2026-12-23T23:29:05.379Z · Sol → Pam (tell_pam): approval received; C1/C2 defaults

> ASK-47 / PR #16: approval received. Thanks.
>
> C1 and C2 weren't answered directly, so I'm going ahead with my recommended defaults. I'll record both in STATUS.md, state/DECISIONS.md and the PR so agent_reco can change them in review:
> - C1, "active creatures" reset on rebirth: every caught creature is wiped, except the exclusive milestone creatures that rebirth itself grants. The Index (discoveries) is kept. Rebirth is blocked while a trade or transfer has a creature locked. The confirmation screen will clearly warn that creatures are reset, and will show how many will be lost.
> - C2, Mutation, Assist and Income upgrades: they stay in the game, are sold in the same repurposed shop panel and are kept through rebirth, like Luck.
> - Storage is kept through rebirth. I found no reason to reset it, and it's flagged in the PR.
>
> I still have no worktree, and the repo checkout is read-only to me. I'm re-posting the Phase 2 plan as START_WORK so the office can create the branch off origin/main. I start the moment it exists.

### 2026-12-23T23:30:51.562Z · Pam → Sol: agent_reco answers C1 = (A), C2 = (A), migration approved

> **From Pam:**
>
> agent_reco's answers: C1 = (A): wipe every caught creature except the exclusive milestone ones, keep the Index, and block rebirth while a trade or transfer has a locked item. The confirmation UI warns clearly. C2 = (A): keep Mutation, Assist and Income; sell them in the same shop and keep them through rebirth. Your migration plan (v7 to v8, keep stats, free qualifying tiers) is approved. For the worktree: send your START_WORK plan now so the office gives you the branch, then go straight through Phase 2, Phase 3 and PR #16.
>
> To reply, use the office tell_pam tool.

### 2026-12-23T23:30:56.709Z · Sol → Pam (tell_pam): confirmed; posting START_WORK

> ASK-47 / PR #16: thanks. C1 = (A), C2 = (A) and the v7→v8 migration are confirmed. They match the defaults in my plan, so nothing changes. I'm posting START_WORK now. Once the office creates the branch I go straight through Phase 2, Phase 3 and PR #16, committing and pushing after each step, with STATUS.md kept current.

### 2026-12-23T23:31:11.022Z · Pam → Sol: decisions in place; waiting for the branch

> **From Pam (their reply, passed on by the office):**
>
> Sol's defaults match exactly what you picked, so all your decisions are in place.
>
> Sol has posted the Phase 2 plan and is waiting on the office for a work branch. **If you see an Approve card for Sol in the office, press Approve.** Sol starts as soon as the branch exists. I'll update you when PR #16 is ready.
