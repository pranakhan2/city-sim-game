# Architecture

## Folder layout
```
core/            Autoload singletons and shared code (owned by foundation)
  art/           PlaceholderArt factory (procedural meshes/colours)
city/            Grid, placement, building catalogue, city scene
family/          Family members, needs, movement, AI
home/            Home interior decorating (later milestone)
minigames/
  common/        MinigameBase, MinigameResult, shared widgets
  match3/ memory/ ...   One folder per mini-game
ui/              HUD, menus, theme, reusable widgets
data/            JSON game data (buildings, rewards, needs, unlocks)
tests/           Headless smoke tests
tools/           run_tests.sh, screenshot.sh
docs/
```

## Autoloads (in `core/`)
| Name         | Responsibility |
|--------------|----------------|
| `EventBus`   | Global signals only; no state. |
| `GameState`  | The single source of truth that gets saved: resources, city level/xp, placed buildings, family members, unlock flag. |
| `Economy`    | `can_afford(cost)`, `spend(cost)`, `grant(reward)`; turns mini-game results into rewards using `data/rewards.json`. |
| `SaveManager`| Serialises `GameState` to `user://save.json`; autosaves on change (debounced) and on quit. Versioned format. |
| `GameData`   | Loads and serves the JSON in `data/`. |
| `SceneRouter`| Switches between city view, mini-games and menus with a fade. |

Costs and rewards are `Dictionary` values keyed by resource id:
`{"coins": 100, "materials": 5}`. Resource ids: `coins`, `materials`, `supplies`.

## Key signals on EventBus
- `resources_changed(resources: Dictionary)`
- `building_placed(building_id: String, cell: Vector2i)` / `building_removed(cell: Vector2i)`
- `city_level_changed(level: int)`
- `need_changed(member_id: String, need: String, value: float)`
- `minigame_requested(minigame_id: String)`
- `minigame_finished(minigame_id: String, result: MinigameResult)`

## Mini-game contract
Each mini-game is a self-contained scene `minigames/<id>/<id>.tscn` whose root
script extends `MinigameBase` (`minigames/common/minigame_base.gd`):

- Override `_start_game()`; call `finish(score)` when the round ends.
- Declare star thresholds via `get_star_thresholds() -> Array[int]`.
- Pure game rules live in a separate plain class (e.g. `match3_board.gd`,
  no nodes) so they can be smoke-tested headlessly.
- Never touch `GameState` directly; `MinigameBase.finish` builds a
  `MinigameResult` (score, stars) and `SceneRouter`/`Economy` handle payout.
- Must be playable stand-alone (run the scene directly) for testing.

Mini-games are registered in `data/minigames.json` (id, title, scene path,
host building, reward profile, requires_full_game).

## City ↔ family contract
`city/` exposes a `CityMap` API: `get_buildings_serving(need) -> Array`,
`find_path(from_cell, to_cell) -> Array[Vector2i]` (along roads),
`cell_to_world(cell) -> Vector3`. `family/` only uses that API.

## Save format
One JSON object with a `version` integer. Systems contribute through
`GameState`; they never write files themselves.
