# Architecture and data

ReplicatedStorage holds shared types, utilities, remotes, presentation assets and public configs. ServerStorage holds private templates. ServerScriptService owns bootstrap and modular services for data, shots, chases, rewards, economy, inventory, trades, events, receipts, rankings and analytics. StarterPlayerScripts controls input, camera, UI, animation, effects and sound. StarterGui holds screens. Workspace separates lobby, bases, alley, shops, events and safe line.

Version and migrate profiles. Save money, lifetime income, stats, luck, rebirths, base level, inventory, placements, mutations, discoveries, cosmetics, equipped items, claims, streaks, events, quests, achievements, records, logout time, settings and pending transactions. Use session locks, autosaves, shutdown saves, retries, recovery and failure notices. Failed loads must never overwrite data with defaults. Test isolated saves.

Use durable transaction IDs and recovery records for multi-owner transfers. Reserve items, validate both offers, apply once per owner and reconcile interrupted transfers before permitting reuse. Test failures between writes.
