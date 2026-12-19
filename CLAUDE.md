# City Sim Game — project guide

A casual 3D city builder + family life sim. The player builds a city, moves a
family in, and earns coins and resources by playing mini-games. Premium game
(one-time unlock, no ads, no timers). Targets desktop, mobile and web.

Full design: `docs/DESIGN.md`. Architecture and contracts: `docs/ARCHITECTURE.md`.
**Read both before changing code.**

## Tech

- Godot **4.7.2**, typed **GDScript**, `gl_compatibility` renderer (runs on
  mobile and web). Binary: `godot` (on PATH in the dev container).
- Run tests: `tools/run_tests.sh` (headless, fast).
- Take a screenshot of any scene: `tools/screenshot.sh <res://scene.tscn> <out.png>`
  (uses xvfb + software GL). Look at the image to verify visual work.
- Import check (catches parse errors): `godot --headless --path . --import`

## Code standards (the owner wants human-readable, well-documented code)

- Static typing everywhere (`var x: int`, typed arrays, return types).
- Every script starts with a `##` doc comment saying what it is and how it fits in.
  Every public function, signal and exported property gets a `##` doc comment.
  Comment *why*, not *what*.
- Small functions, descriptive names, no magic numbers (use named constants).
- Tunable game data (building stats, rewards, needs) lives in `data/` files,
  not in code.
- Systems talk through the `EventBus` autoload or documented public APIs —
  never reach into another system's nodes.
- Must work with mouse **and** touch. UI sized for phones (min 48 px targets).
- Placeholder art is procedural (primitive meshes, flat colours) and created
  through `core/art/placeholder_art.gd` so real models can be swapped in later.
- Original game: no names, characters or assets from existing games.

## Testing policy

Light until the first human playtest: smoke tests for save/load, economy and
each mini-game's core rules only.
