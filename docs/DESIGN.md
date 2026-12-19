# Game design

## Pitch
Build a cosy city, move a family in, and make their lives better. Money and
materials come from short, fun mini-games rather than waiting or paying.

## Core loop
1. **Play** a mini-game at a city building → earn coins / materials / supplies.
2. **Build** and decorate the city and the family home.
3. **Care** for the family: buildings and furniture satisfy their needs.
4. Happier family + bigger city → **city level** rises → new buildings,
   districts and mini-games unlock.

No failure states. Nothing decays while the game is closed.

## Resources
| Resource  | Earned from            | Spent on                     |
|-----------|------------------------|------------------------------|
| Coins     | every mini-game        | everything                   |
| Materials | puzzle-type mini-games | buildings, roads             |
| Supplies  | food/shop mini-games   | feeding and caring for family|

## City layer
Grid-based placement on a square tile map. Roads, houses, shops, parks,
workplaces, decorations. Buildings must touch a road to function. Each
building has a cost, footprint, unlock level, and the needs it serves; some
host a mini-game.

## Family layer
One family of 2–4 members. Needs (0–100): hunger, energy, fun, social,
comfort. Members walk the city autonomously, choosing a building that serves
their lowest need; the player can also tap a member and direct them.
Family happiness = average of all needs.

## Home layer (milestone 5)
Interior view of the family house; place furniture that boosts needs.

## Mini-games
| Game        | Hosted by   | Main reward |
|-------------|-------------|-------------|
| Match-3     | Café        | Supplies    |
| Memory pairs| Library     | Coins       |
| Merge puzzle| Workshop    | Materials   |
| Sorting rush| Market      | Supplies    |
| Block puzzle| Builder's yard | Materials|

Each round lasts 1–3 minutes, has a score, and pays out via star rating (1–3).

## Monetisation
Free: first district, city level ≤ 3, Match-3 and Memory.
One-time purchase unlocks everything. No ads, energy, timers or currency sales.

## Milestones
1. Foundation  2. City builder  3. Family  4. Mini-games (Match-3, Memory)
5. Home + remaining mini-games + tuning  6. Playtest build  7. Store release work
