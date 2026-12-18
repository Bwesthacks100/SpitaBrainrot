# 11. Store

Build a configurable store with optional VIP, double money/power/speed, auto-collect, storage, base slots, cosmetics and offline boosts. Consider timed income, server events, speed, currency packs and bundles. Keep core progression free. No paid randomized rewards, pressure prompts, misleading timers or discounts. Keep products disabled until verified against current platform rules including indirect paid randomness and eligibility. Never invent IDs. Server validates entitlements and processes receipts idempotently.

## Acceptance checks

Use test fixtures for cancellation, retry, missing ID, ineligible player and duplicate receipt. Verify no live spend or grants from client claims.
