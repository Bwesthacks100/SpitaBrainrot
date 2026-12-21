# Prototype tuning | all values configurable

Start power 10 and speed level 0. Distance D = 40 * (power / 10)^1.15 * charge. Weak red 0.70, good orange 0.90, great yellow 1, perfect green 1.20, super perfect rainbow 1.35. Baseline wall W = 12 + 0.08D, runner V = 20 + 2 * level, lead H = max(25, 0.12D). Predict seconds spare as (D+H)/W - D/V. Show comfortable, close, dangerous or speed upgrade recommended. Never rubber-band.

At D=40 the runner takes 2s and wall 4.28s. At D=250 the runner takes 12.5s and wall 8.75s. Level 6 makes the runner take 7.81s. These are arithmetic examples. Keep the tutorial forgiving. For regular runs target 5-25s. At D=50000 even 2000 studs/s takes 25s. Simulate zone-based speed curves and compressed travel before committing to physical scale. Maintain increasing wall speed with distance and a real benefit from speed upgrades.

## Upper bound in logical studs | rarity | income/s example | theme | wall

Use first matching inclusive bound with unrounded distance.

100 Common 1 Grassland / Angry Slime
250 Uncommon 5 Candy Valley / Foam Roller
500 Rare 25 Crystal Caves / Tsunami
1000 Epic 125 Lava Canyon / Lava
2000 Legendary 625 Golden Kingdom / Golden Crusher
4000 Mythic 3125 Frozen Wasteland / Avalanche
7500 Godly 15625 Cloud Kingdom / Lightning
12500 Secret 78125 Outer Space / Shadow Monster
20000 Divine 390625 Celestial Realm / Celestial Wave
35000 Cosmic 1953125 Black Hole / Gravity Wall
50000 Eternal 9765625 Dimensional Rift / Reality Glitch
Infinity Transcendent 48828125 Infinity Realm / Dimensional Collapse
