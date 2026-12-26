# Current handoff

ASK-60 reward claiming (PR #25, branch agent-office-ask-60-fixing-spitabrainrot-reward-claiming-pr, based on main a85a188 with PR #23 and #24 merged).

Root cause: in Studio/unpublished places the DataStore load fails, so the profile is read-only. EventsService refused every claim (`no_profile`) while the panel, built from the temporary default profile, showed the buttons green. The only feedback sat under the open panel.

Fix: a Studio-only in-memory session store (`DataService.mode`), a published game stays read-only with a clear "not saved" banner, one reply plus a resync per claim, buttons driven by the server flags, feedback in the panel status line, and a live badge. Evidence in `state/TESTS.md` T-077 and `docs/screenshots/ask-60`.

Opened as [PR #25](https://github.com/Bwesthacks100/SpitaBrainrot/pull/25) against main, not merged. The review fix (one rate reply per window) is in T-077a. Next: wait for the re-check and agent_reco's review. Offers stay Enabled = false; nothing published or bought.
