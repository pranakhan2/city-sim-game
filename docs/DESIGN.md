# Game design

## Pitch
Build a cosy city around a single newcomer, grow a family of any kind over generations, and make their lives better. Money and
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

## Family layer (residents)
The game starts with **one randomly generated adult resident** (data-driven
name, surname, colours, personality trait, gender - woman, man or
non-binary - with matching she/he/they pronouns, and who they are attracted
to). The family is built gradually by improving that resident's life:

- **Needs** (0-100): hunger, energy, fun, social, comfort. Residents walk
  the city autonomously to buildings that serve their lowest need; the
  player can tap one and direct them. Household happiness = average of all
  needs.
- **Neighbours**: a handful of named townsfolk (3 + 1 per social place, up
  to 7) stroll between social places (café, park, community hall, market,
  library...). They are tappable (yellow "New!" tag until met). Residents meet
  them by being inside the same place, or with **Say hello** on their card
  (the resident walks over).
- **Relationships** grow stranger -> acquaintance -> friend -> dating ->
  partner -> living together -> married. Points come from time spent at the
  same place and from interactions on the neighbour's card (chat, gift,
  hang out, date - each with a cooldown and a small coin/supply cost).
  Friendships advance by themselves; romantic steps are the player's
  choice ("Ask Sam on a date", "Invite Sam to move in", "Propose") and are
  gated on happiness, places to go together, home comfort and a spare bed.
  The growth rate is scaled by the resident's life quality (happiness, home
  comfort, amenities): 0.5x to 1.6x.
- **Attraction is random and data-driven** (any combination of genders;
  same- and different-gender couples are both common). Two people only
  become romantic if each is attracted to the other's gender; otherwise
  they stay friends, which the card says kindly ("Sam sees Maya as a dear
  friend").
- **Weddings** are a moment card (with hearts and petals) held at the
  community hall, town square, park, fountain or café if the town has one;
  the couple walks there.
- **Children**: anyone can **adopt** - single residents (who need a friend
  in town) and couples alike. A couple living together can alternatively
  **welcome a baby** (no biology, any couple). Both need a happy household,
  a comfortable home, a spare bed and space (household cap 6, enforced
  kindly), and cost 20 supplies of first care. The player names the child
  (random suggestion, editable, shuffle, pronoun choice). Adoption sometimes
  brings a teen.
- **Life stages**: child (45 min of play) -> teen (45) -> adult (5 h) ->
  elder (2 h). Ageing only runs while the city or home is open (not in
  mini-games, menus or a closed game). Children and teens are smaller and
  do not socialise; elders have grey hair and walk a little slower.
  Settings > "Pause aging" stops the clock entirely.
- **Grown-up children stay** at home (the household is one family). The
  member card offers "Move to own place" (they become a neighbour; still
  family in the tree) to make room.
- **Passing**: at the end of the elder stage a resident passes away
  gently in the city (never indoors): their figure fades, a farewell card
  remembers them, a keepsake frame appears at home if there is space, and
  the family tree keeps a memorial. Heirs carry on. If the last resident
  passes, a **newcomer** arrives to start the next generation - city, home
  and history all stay.
- The **family tree** lists every generation, including memorials and
  people who moved out.

## Home layer (milestone 5)
Interior view of the family house; place furniture that boosts needs.
Beds decide how many residents can sleep at home (single bed 1, double or
bunk bed 2), which gates moving in and children.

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
