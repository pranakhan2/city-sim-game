# Balance notes

Tuning lives in `data/` (`rewards.json`, `levels.json`, `buildings.json`,
`furniture.json`, `needs.json`, `onboarding.json`). These notes record the
assumptions behind the current numbers so the next pass can check them
against real playtest data.

## Model used
- One mini-game loop (card -> round -> results -> back) takes about
  **2.25 minutes**; players alternate the games they have.
- Family xp averages about 1.5 xp per minute of open city, capped at 80 a day.
- A player buys buildings and furniture in a sensible order as soon as
  they can afford them (roads, café, library, park, beds and kitchen, grocer,
  cottage, fountain, community hall, sofa, workshop, market, yard...).
- The guide pays 120 coins, 6 materials, 6 supplies and 25 xp in total.

## Targets and results (average 2-star rounds)
| Goal | Target | Model |
|------|--------|-------|
| Free player reaches level 3 | 15-25 min | ~18 min (1-star: ~32 min, 3-star: ~11 min) |
| Free player's first district (café, library, park, grocer, cottage, fountain, community hall + ~6 furniture) | 30-45 min | ~35 min |
| Everything a free player can build | - | ~75 min |
| Full-game player reaches level 8 | a few hours | ~3.5 h (3-star: ~2 h) |

## Changes in this pass
- **Café Match (`supplies_focus`) paid too few coins**: 40 coins at 2 stars
  against Memory's 100, while supplies had almost nothing to spend on
  (only care actions), so the café game felt unrewarding and coins were the
  free player's wall. Now 35/65/110 coins and 4/8/14 supplies.
- **Materials games (`materials_focus`) flooded materials**: full-game
  players ended with 300+ unused materials and still waited on coins. Now
  30/60/100 coins and 5/10/16 materials.
- **Level curve, levels 6-10 flattened** (1200 / 1700 / 2300 / 3150 / 4200
  instead of 1250 / 1850 / 2600 / 3550 / 4700): level 8 took ~4 h at 2 stars,
  now ~3.5 h. Levels 1-5 are unchanged; the free path already felt right.

## Known gaps (not tuned yet)
- Supplies still pile up for most players (only care actions use them).
  A future sink - e.g. home items or care that buys xp - would give the
  café and market games more pull.
- Free players who build the Builder's Yard get nothing from it until they
  unlock the full game (it serves no need). The next-goal chip never
  suggests it to them, and its card says why the game is locked.
