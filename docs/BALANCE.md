# Balance notes

Tuning lives in `data/` (`rewards.json`, `levels.json`, `buildings.json`,
`furniture.json`, `needs.json`, `family.json`, `onboarding.json`). These notes record the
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

## Residents: life pacing (data/family.json)
Modelled, not yet playtested: a player who plays normally (mini-games in
between, the resident visiting the café now and then, a chat or gift on
the neighbour's card every couple of minutes; roughly 7-12 relationship
points a minute at normal life quality, x0.5 when unhappy, up to x1.6
with a happy, comfortable household in a town with 4+ social places).

| Milestone | Points needed | Target (from new game) | Model |
|-----------|---------------|------------------------|-------|
| First meeting | - | after the guide (~8-10 min) | "meet a neighbour" is the guide's last step |
| First friend | 40 (acquaintance) | 10-15 min | ~15 min |
| Dating ("Ask on a date", happiness 55) | 140 (friend) | 30-45 min | ~30 min |
| Partners (happiness 60, 2 social places) | 180 | - | ~45-50 min |
| Moving in (home comfort Cosy, a spare bed) | 200 | 1-1.5 h | ~65 min + a sofa and a double bed |
| Married (happiness 65) | 220 | 1-1.5 h | ~85 min |
| First child (comfort Cosy, happiness 60, spare bed, 20 supplies) | - | after | from ~1.5 h (single parents: once they have a friend) |
| Child grows up (child 45 + teen 45 min) | - | - | 1.5 h of play |
| First resident passes (adult 5 h from age ~22-28, elder 2 h) | - | - | ~6.5 h of play |

Interactions: chat 8 points (40 s cooldown, free), gift 16 (90 s, 3
supplies), hang out 14 (75 s, 15 coins, friends), date 24 (110 s, 5
supplies, dating). Shared time at the same place: 8 points a minute
(walking is dead time: since residents walk on the pavements and cross at
zebras, door-to-door routes measured 9-14% shorter than the old
road-middle walks, with about one crossing per trip in the big city, so
walk speeds stayed as they were and this pacing is unchanged). These
are the new **supplies sink** the known gaps asked for: gifts, dates and
20 supplies of first care per child. Ageing only runs while the city or
home is open, so a session of mini-games never costs a lifetime.

## Known gaps (not tuned yet)
- Supplies used to pile up (only care actions used them); gifts, dates
  and children now spend them - check in playtests whether that is enough.
- Free players who build the Builder's Yard get nothing from it until they
  unlock the full game (it serves no need). The next-goal chip never
  suggests it to them, and its card says why the game is locked.
