# Architecture

## Folder layout
```
core/            Autoload singletons and shared code (owned by foundation)
  art/           PlaceholderArt factory (procedural meshes/colours)
  camera/        CameraRig (pan/zoom/rotate, mouse + touch, tap signal)
city/            City scene: CityGrid (pure rules), CityMap (API), CityView, BuildController
family/          FamilyController, MemberActor (walking + autonomy), FamilyMember, NeedsLogic
home/            Home interior decorating (later milestone)
minigames/
  common/        MinigameBase, MinigameResult, results panel, pause menu
  example/       "Tap Rush" template mini-game (not registered)
  match3/ memory/ ...   One folder per mini-game
ui/              HUD, menus, theme, reusable widgets
  theme/         ThemeBuilder (source) + main_theme.tres (generated)
  build/         BuildMenu (catalogue, placement and bulldoze bars)
  building_info/ BuildingInfoCard (tap a building)
  family/        MemberCard, FamilyPanel, HappinessChip
  toast/         Toast (brief messages)
  widgets/       CostRow, LockIcon
data/            JSON game data (buildings, rewards, levels, resources, minigames)
tests/           Headless smoke tests (tests/test_*.gd) + tests/framework/
tools/           run_tests.sh, screenshot.sh, build_theme.gd
docs/
```

## Autoloads (in `core/`, loaded in this order)
| Name         | Responsibility |
|--------------|----------------|
| `EventBus`   | Global signals only; no state. |
| `GameData`   | Loads and serves the JSON in `data/` (read-only). |
| `GameState`  | The single source of truth that gets saved: resources, city level/xp, placed buildings, family members, unlock flag, per-system sections. |
| `Economy`    | `can_afford(cost)`, `spend(cost)`, `grant(reward)`; turns mini-game results into rewards using `data/rewards.json`; pays out on `minigame_finished`. |
| `SaveManager`| Serialises `GameState` to `user://save.json`; loads at startup; autosaves on change (debounced 2 s), on window close and when the app is backgrounded. Versioned format. |
| `SceneRouter`| Switches between menus, city and mini-games with a fade; remembers where to return after a mini-game; adapts the UI base size to portrait/landscape. |

Costs and rewards are `Dictionary` values keyed by resource id:
`{"coins": 100, "materials": 5}`. Resource ids: `coins`, `materials`, `supplies`
(defined in `data/resources.json`). Rewards may also contain the special key
`"xp"` (`GameData.XP_KEY`), which `Economy.grant` routes to city experience.

## Public API reference
Everything other engineers are expected to call. Anything starting with `_`
is private.

### EventBus signals
| Signal | Emitted by | Notes |
|--------|-----------|-------|
| `resources_changed(resources: Dictionary)` | GameState | Full balance copy. |
| `city_level_changed(level: int)` | GameState | Only on an actual change (and on load). |
| `city_xp_changed(xp: int, level_progress: float)` | GameState | `level_progress` 0..1 towards next level. |
| `purchase_failed(cost: Dictionary)` | Economy | `spend` refused; show "not enough …". |
| `full_game_unlock_changed(unlocked: bool)` | GameState | |
| `building_placed(building_id: String, cell: Vector2i)` | GameState.add_building | `cell` = origin cell. |
| `building_removed(cell: Vector2i)` | GameState.remove_building_at | |
| `need_changed(member_id: String, need: String, value: float)` | FamilyController | 0..100; emitted when a need moves by a whole point (not every frame). |
| `minigame_requested(minigame_id: String)` | anyone (e.g. a building tap) | SceneRouter opens it. |
| `minigame_finished(minigame_id: String, result: MinigameResult)` | MinigameBase.finish | Economy grants `result.rewards`. |
| `state_changed` | GameState mutators | SaveManager debounces into an autosave. |
| `game_loaded` | GameState | State replaced wholesale (load / new game) - rebuild views. |
| `game_saved` | SaveManager | |

### GameData (read-only; treat returned containers as read-only)
- `get_table(table_name) -> Dictionary` - any `data/<name>.json` (cached). Use for new data files, e.g. `get_table("needs")`.
- `load_json_file(path) -> Dictionary` (static)
- `get_resource_definitions() -> Array[Dictionary]`, `get_resource_ids() -> Array[String]`, `get_resource_definition(id) -> Dictionary`, `get_starting_resources() -> Dictionary`
- `get_level_thresholds() -> Array[int]` (cumulative xp per level), `get_max_level() -> int`, `get_free_level_cap() -> int`
- `get_reward_for_stars(profile_id, stars) -> Dictionary`, `has_reward_profile(id) -> bool`
- `get_buildings() -> Array[Dictionary]`, `get_building(id) -> Dictionary`, `get_buildings_unlocked_at(level) -> Array[Dictionary]`
- `get_minigames() -> Array[Dictionary]`, `get_minigame(id) -> Dictionary`, `get_minigame_reward_profile(id) -> String`
- Constants: `XP_KEY = "xp"`, `DEFAULT_REWARD_PROFILE = "default"`

### GameState
Fields (read freely, write only via methods): `resources`, `city_xp`,
`city_level`, `buildings: Array[Dictionary]` (`{"id", "cell": Vector2i, "rotation": int}`),
`family: Array[Dictionary]` (JSON-friendly, shape owned by `family/`),
`full_game_unlocked`.
- `reset_to_new_game()`, `to_save_dict() -> Dictionary`, `load_from_save_dict(data)`
- `get_resource(id) -> int`; `apply_resource_delta(delta)` (**Economy only**)
- `add_xp(amount)`, `get_level_progress() -> float`, `get_xp_to_next_level() -> int`
- `set_full_game_unlocked(unlocked)` - level cap lifts immediately (xp keeps accumulating while capped)
- `add_building(id, cell, rotation = 0)`, `remove_building_at(cell) -> bool`, `get_building_at(cell) -> Dictionary`
  (GameState only records; validation - cost, overlap, roads - is the city system's job)
- `set_family(members: Array[Dictionary])`
- `get_system_data(key) -> Dictionary`, `set_system_data(key, data)` - saved per-system sections (e.g. `"home"`); prefer this to adding fields
- `mark_dirty()` - call after mutating `family` etc. in place so it autosaves

### Economy
- `can_afford(cost) -> bool`, `spend(cost) -> bool` (emits `purchase_failed` on refusal), `grant(reward)`
- `calculate_reward(profile_id, stars) -> Dictionary`, `calculate_minigame_reward(minigame_id, stars) -> Dictionary`

### SaveManager
- `save_game() -> bool` (atomic: writes `.tmp` then renames), `load_game() -> bool`, `has_save() -> bool`, `delete_save() -> bool`, `start_new_game()`
- `save_path` (tests/tools redirect it), `autosave_enabled`, `loaded_existing_save`
- `SAVE_VERSION`; migrations go in `_migrate()`

### SceneRouter
- `go_to_scene(path)`, `go_to_main_menu()`, `go_to_city()`, `quit_game()` (saves first)
- `start_minigame(minigame_id) -> bool` - registry lookup; refuses unknown ids and `requires_full_game` games when locked
- `open_minigame_scene(scene_path, minigame_id)` - bypasses the registry (prototypes/debug)
- `return_from_minigame()`, `is_routed_minigame_active() -> bool`, `current_minigame_id`
- signal `scene_changed(scene_path)`; constants `MAIN_MENU_SCENE`, `CITY_SCENE`

### CameraRig (`core/camera/camera_rig.gd`, `class_name CameraRig`)
A Node3D whose position is the ground focus point; it creates its own Camera3D.
Touch: 1-finger pan, pinch zoom, twist rotate. Mouse: left-drag pan (via
"emulate touch from mouse"), wheel zoom, right/middle-drag rotate + tilt.
Keys: WASD/arrows pan, Q/E rotate, +/- zoom. Uses `_unhandled_input`, so UI
presses never move the camera.
- signal `tapped(screen_position: Vector2)` - press+release without dragging
- `screen_to_ground(screen_position) -> Vector3` (`Vector3.INF` on miss), `focus_on(world_position, instant = false)`, `get_camera() -> Camera3D`
- exports: `min_distance`, `max_distance`, `start_distance`, `min/max/start_pitch_degrees`, `start_yaw_degrees`, `pan_limit`, `input_enabled` (disable while dragging a building)

### PlaceholderArt (`core/art/placeholder_art.gd`, static)
- `CELL_SIZE = 2.0` world units per grid cell - **the city grid must use this**
- `create_building(id) -> Node3D` / `create_building_from_definition(def)` - origin at footprint centre on the ground, front (door) facing +z; the definition's `style` picks the look (`block`, `house`, `shop`, `park`, `plaza`, `tree`, `bench`, `flowers`, `fountain`, `road`)
- `create_road_piece(connections: int) -> Node3D` - one road cell; `connections` is a `CityGrid.ROAD_*` bit mask (lane markings towards joined neighbours, kerbs elsewhere)
- `create_warning_marker() -> Node3D` - billboard "!" for buildings that aren't working
- `get_ghost_material(colour)`, `apply_ghost_look(node, colour)` - see-through previews
- `create_person(body_colour, hair_colour = transparent) -> Node3D` - origin at feet, faces +z (eyes), legs + body + head, optional hair cap; `PERSON_TOTAL_HEIGHT` = top of head
- `create_ground_tile(colour)`, `create_ground(cells: Vector2i)` (centred on origin), `create_box(size, colour)`
- `get_material(colour)`, `colour_from_definition(def) -> Color`, `footprint_world_size(def) -> Vector2`

### CityMap (`city/city_map.gd`, `class_name CityMap`, node "Map" in the city scene)
The city's public API. Find it with `CityMap.find_in_tree(get_tree())` (group
`"city_map"`); it only exists while the city scene is open. It mirrors
`GameState.buildings` (rebuilds on `game_loaded`) and writes every change back
through GameState, so the city is saved automatically. Pure grid logic lives
in `CityGrid` (`city/city_grid.gd`, node-free, smoke-tested).

Building records: `{"id": String, "cell": Vector2i, "rotation": int}` -
`cell` is the origin (top-left = smallest x/y cell of the rotated footprint),
`rotation` is quarter turns 0-3. A `[w, d]` footprint has its door on the +y
(world +z) side at rotation 0; each turn swaps w/d and turns the door
south -> east -> north -> west. Grid cells run (0,0)..(size-1); +x = world +x,
+y = world +z; the district is centred on the world origin.
Treat returned records as read-only.

- signal `map_changed` - after any place / move / remove / reload (re-path walkers here)
- Geometry: `get_district_size() -> Vector2i`, `cell_to_world(cell) -> Vector3` (cell centre, y = 0), `world_to_cell(world) -> Vector2i`, `get_building_world_centre(building) -> Vector3`, `get_building_door_world(building) -> Vector3`, `is_in_bounds(cell)`, `is_cell_free(cell)`, `is_road(cell)`
- Queries (family etc.): `get_buildings() -> Array[Dictionary]`, `get_building_at(cell) -> Dictionary` (any covered cell; `{}` if none), `get_definition(building) -> Dictionary`, `get_buildings_serving(need) -> Array` (working buildings only - road-connected where required - biggest restore first), `get_building_entrance_cell(building) -> Vector2i` (adjacent road cell, door side preferred; `CityGrid.NO_CELL` if none), `is_connected_to_road(building) -> bool`, `find_path(from_cell, to_cell) -> Array[Vector2i]` (4-way along roads, both ends included; empty if either cell isn't a road or they're not joined), `get_family_home() -> Dictionary`
- Rules: `can_place(building_id, cell, rotation = 0) -> CityGrid.PlacementCheck` (`.ok`, `.reason`; checks bounds, overlap, buildable, unlock level, cost - a missing road is allowed, it just shows a warning), `place(building_id, cell, rotation = 0) -> bool` (spends via Economy, grants `build_xp`), `can_move(origin, new_cell, new_rotation)`, `move_building(origin, new_cell, new_rotation) -> bool` (free), `get_remove_refusal(building) -> String` (`""` = removable), `get_refund(building) -> Dictionary`, `remove(cell) -> bool` (refund = cost x `refund_ratio`)
- Catalogue: `is_unlocked(id)`, `get_unlock_level(id)`, `is_buildable(id)`, `get_cost(id)`, `get_categories() -> Array[Dictionary]`, `get_catalogue(category) -> Array[Dictionary]`
- `get_grid() -> CityGrid` for read-only queries (e.g. `get_road_neighbour_mask`, `get_footprint_cells`, `get_door_position`)

Typical family use:
```gdscript
var map: CityMap = CityMap.find_in_tree(get_tree())
var home: Dictionary = map.get_family_home()
var targets: Array = map.get_buildings_serving("hunger")
var route: Array[Vector2i] = map.find_path(
    map.get_building_entrance_cell(home), map.get_building_entrance_cell(targets[0]))
# walk: map.get_building_door_world(home) -> cell_to_world(each cell) -> door of target
```

### City scene internals (`city/`, not for other systems)
`city.gd` wires the nodes and routes taps (build mode first, else the
building info card); `CityView` draws from CityMap; `BuildController` runs the
catalogue / placement ghost / road painting / bulldoze-move tools and drives
`BuildMenu`. A new city gets `starting_layout` from `data/city.json` once
(flag `starting_layout_placed` in `GameState.get_system_data("city")`).
Input: pressing on the ghost is claimed by BuildController (it is added after
CameraRig, so its `_unhandled_input` runs first); everything else reaches
CameraRig. Only `InputEventScreenTouch/Drag` drive world taps, so a touch is
never handled twice (the emulated mouse copy is ignored).

### Hud (`ui/hud/hud.tscn`, `class_name Hud`, CanvasLayer 10)
Resource chips, level + xp bar, Menu button; updates itself from EventBus.
- `add_action_button(text, on_pressed: Callable) -> Button` - add buttons to the top-right group
- `add_status_control(control)` - append a compact widget to the resource bar (used by the family happiness chip)
- `format_amount(amount) -> String` (static, thousands separators)

#### Family (`family/`, Milestone 3)
`FamilyController` (node "Family" in the city scene, created by `city.gd`)
owns the members, their characters and the family UI. Nothing of it exists
outside the city scene, which is why needs only decay while the city is
open (not in mini-games, menus, or while the game is closed).

- `setup(city_map, camera_rig, hud, toast)` - called once by city.gd
- `handle_tap(screen_position) -> bool` - city.gd calls it after build mode; consumes taps on members (opens the card) and the building tap of "Send to"
- `open_member_card(member_id)`, `close_cards()`, `set_build_mode(active)` (closes cards, stops following, disables the chip)
- `get_visitor_names(building) -> PackedStringArray` - who is inside (shown on the building info card)
- `get_members() -> Array[FamilyMember]`, `get_member(id)`, `get_actor(id) -> MemberActor`, `get_happiness() -> float`
- `care(member_id, action_id) -> bool` - spends the care action's cost via Economy, restores needs, no xp
- `send_member_to(member_id, building) -> String` - "" or a player-facing refusal
- signals `card_opened` (city closes its info card), `visitors_changed` (city refreshes an open info card)

`MemberActor` (one per member) is the visible character and its autonomy:
think (lowest need below `seek_threshold` that a reachable working building
serves; biggest restore first, shorter walk on ties) -> walk the road path
(`find_path` between entrance cells, door to door) -> visit (figure hides,
"Ada: Food" bubble over the door, needs restored at the building's `serves`
rate) -> think again / stroll / walk home. Nothing serves a need: a
"Food?" thought bubble and the card says "nothing in town offers it yet"
(or "can't get there by road" when the only places are unreachable).
`map_changed`: walks are re-routed from the nearest road, a removed or moved
target makes them re-think, a removed building ends the visit, and a member
stranded off the roads hops home. A house without a road keeps everyone home.
Public: `member`, `get_activity_text()`, `get_pick_position()`,
`get_pick_height()`, `get_visited_building()`, `send_to(building) -> String`,
`reset_to_home()`; signals `need_satisfied(actor, need)`, `visit_changed(actor)`.

`NeedsLogic` (node-free, smoke-tested in `tests/test_family_needs.gd`) holds
every rule: `decay`, `restore` (clamped 0..100), `needs_to_seek`,
`lowest_need`, `visit_restore`, `is_visit_over`, `member_score` /
`member_mood` / `mood_for_score`, `family_happiness` (average of member
averages), `tick_happy_xp`, `is_satisfy_bonus_due`, `cap_to_daily_allowance`,
care actions, need names / colours / bubble words.
`FamilyMember` (node-free) is one member's data with `from_dict` / `to_dict`
and `create_starting_family`.

Progression (all values in `data/needs.json` "progression"): `happy_xp` per
`happy_interval_seconds` of open-city time while happiness >= `happy_threshold`;
`satisfy_bonus_xp` when a member lifts a need from below the seek threshold to
`satisfied_value` at a building, at most once per member and need per
`satisfy_bonus_cooldown_seconds` (real time, saved); all family xp is capped
by `daily_xp_cap` per calendar day. Care actions never give xp. No failure
states: low needs only mean sad moods and no bonus.

Saving: members go to `GameState.family` (shape below) every 15 s, after
care, on every visit start/end and when the city scene closes - so a
mini-game round trip keeps needs exactly. **Positions are not saved**: every
time the city scene opens (new session, after a mini-game, after a load)
the family starts at home. An empty `GameState.family` (new game) gets the
starting family from `data/family.json`.

Family UI (`ui/family/`, display only, driven by FamilyController):
`MemberCard` (name, trait, mood, activity, five need bars, Care / Follow /
Send to; slim "tap a building" prompt mode), `FamilyPanel` (all members with
mood and lowest need; a row opens that member's card), `HappinessChip` (heart
+ % on the HUD resource bar; opens the panel). Follow keeps the camera on the
member until the player drags the map or presses Stop following.

## UI theme
`ui/theme/main_theme.tres` is the project-wide theme (Project Settings > GUI >
Theme > Custom), generated from `ui/theme/theme_builder.gd`
(`godot --headless --path . -s tools/build_theme.gd`). Type variations:
`HeaderLarge`, `HeaderMedium`, `Caption` (Label) and `AccentButton` (Button).
Default buttons are ~64 px tall.

Portrait support: the base size is 1280x720; when the window is taller than
wide, SceneRouter swaps it to 720x1280 so UI keeps its physical size. Lay out
UI with containers/anchors (the HUD uses an HFlowContainer that wraps).

## Mini-game contract
Each mini-game is a self-contained scene `minigames/<id>/<id>.tscn` whose root
is a **Control** with a script extending `MinigameBase`
(`minigames/common/minigame_base.gd`). See `minigames/example/` for a
complete template.

- Set the exported `minigame_id` (and optionally `display_title`).
- Override `_start_game()` to set up a fresh round (called for each round,
  deferred after `_ready`, so your `_ready` may build nodes first - no `super()` needed).
- Override `get_star_thresholds() -> Array[int]` - minimum score for 1/2/3 stars, e.g. `[0, 500, 1000]`.
  Any finished round earns at least 1 star (no failure states).
- Call `finish(score) -> MinigameResult` when the round ends. It rates the
  score, looks up the reward (profile from `minigames.json`, else `default`),
  emits `EventBus.minigame_finished` (Economy pays out), and shows the shared
  results panel (score, stars, rewards, Continue).
- Optionally override `_stop_game()` (called on finish and on quit) to stop timers.
- Also available: `start_round()`, `quit_round()`, `is_round_active`, `last_result`,
  signals `round_started`, `round_finished(result)`.
- The base adds a pause button (top-right, also Esc/back and auto-pause on
  app background) that pauses the tree; your nodes stop automatically.
- Continue/Quit: when opened via SceneRouter, returns to the previous scene;
  when run stand-alone (F6), a new round starts.
- Pure game rules live in a separate plain class (e.g. `match3_board.gd`,
  no nodes) so they can be smoke-tested headlessly.
- Never touch `GameState` directly.

`MinigameResult` (`RefCounted`): `minigame_id`, `score`, `stars`, `rewards`;
static `stars_for_score(score, thresholds) -> int`.

Mini-games are registered in `data/minigames.json` (id, title, description,
scene, host_building, reward_profile, requires_full_game); the file contains a
documented `_example_entry`.

## Data files
| File | Contents |
|------|----------|
| `resources.json` | Resource ids, names, HUD colours/letters, starting purse. |
| `levels.json` | Cumulative xp per level, `free_level_cap` (3). |
| `rewards.json` | Reward profiles: 3 grants (1/2/3 stars) each; keys are resource ids + `xp`. |
| `minigames.json` | Mini-game registry (empty until Milestone 4). |
| `buildings.json` | Building catalogue: id, name, category (catalogue tab), cost, build_xp, footprint `[w, d]`, unlock_level, serves `{need: amount}`, hosted_minigame, requires_road, optional buildable / removable, style, colour, height. |
| `city.json` | District size, bulldoze refund_ratio, catalogue categories (tabs), family_home_building, starting_layout for a new city. |
| `needs.json` | Needs (id, name, icon_text for bubbles, want_text for the card, colour, decay_per_minute), seek_threshold, satisfied_value, visit timing, mood labels, care_actions (id, name, cost, restores), progression (happy xp, satisfy bonus, cooldown, daily cap), behaviour (walk speed, idle/stroll timings, bubble timing). |
| `family.json` | Starting family: surname, default_start_need, members (id, name, colour, hair_colour, scale, trait, start_needs) and traits (name, description, decay_multipliers). |

## City ↔ family contract
`city.gd` creates `FamilyController`, routes world taps to it after build
mode (`handle_tap`), closes the family cards when a building card opens
(and vice versa via `card_opened`), appends "Inside now: ..." from
`get_visitor_names` to the building info card, and calls `set_build_mode`.

`family/` only uses the `CityMap` API above (notably `get_family_home`,
`get_buildings_serving`, `get_building_entrance_cell`, `find_path`,
`cell_to_world`, `get_building_door_world`, signal `map_changed`). It adds its
own node to the city scene rather than reaching into city nodes.

## Save format
One JSON object: `{"version": 1, "saved_at": <unix time>, "state": {...}}`
where `state` is `GameState.to_save_dict()` (resources, city_xp, buildings
with `cell` as `[x, y]`, family, full_game_unlocked, systems).
Family entries: `{"id", "name", "colour": "#rrggbb", "hair_colour", "scale",
"trait", "needs": {need: float}, "bonus_times": {need: unix seconds}}`
(trait details are looked up from `family.json` on load). System section
`"family"`: `{"xp_day": "YYYY-MM-DD", "xp_today": int}` (daily xp cap). Systems
contribute through `GameState`; they never write files themselves. Missing
fields load as new-game defaults; a corrupt file is moved to
`save.corrupt.json` and a fresh game starts.

## Testing and tools
- `tools/run_tests.sh [filter]` - imports, then runs every `tests/test_*.gd`
  (`extends TestCase`, methods `test_*`, helpers `assert_true/false/eq`).
  Each test gets a fresh new game; saves go to a scratch file. Exits non-zero
  on failure or any script error.
- `tools/screenshot.sh <res://scene.tscn> <out.png> [WxH] [frames]` - renders
  under xvfb with software GL. Reads your save, never writes it.
