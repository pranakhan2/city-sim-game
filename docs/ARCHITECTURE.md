# Architecture

## Folder layout
```
core/            Autoload singletons and shared code (owned by foundation)
  art/           PlaceholderArt factory (procedural meshes/colours)
  camera/        CameraRig (pan/zoom/rotate, mouse + touch, tap signal)
city/            City scene: CityGrid (pure rules), CityMap (API), CityView, BuildController
family/          FamilyController, MemberActor (walking + autonomy), FamilyMember, NeedsLogic
home/            Home interior: HomeScene, HomeRoomView, HomeDecorator, HomeLayout, HomeComfort, HomeStore
minigames/
  common/        MinigameBase, MinigameResult, results panel, pause menu
  example/       "Tap Rush" template mini-game (not registered)
  match3/ memory/ ...   One folder per mini-game
ui/              HUD, menus, theme, reusable widgets
  theme/         ThemeBuilder (source) + main_theme.tres (generated)
  build/         BuildMenu (catalogue, placement and bulldoze bars)
  building_info/ BuildingInfoCard (tap a building)
  family/        MemberCard, FamilyPanel, HappinessChip
  home/          FurnitureMenu (catalogue / placement / selection bars), ComfortPanel
  settings/      SettingsPanel (main menu overlay), GameSettings (device preferences)
  onboarding/    Onboarding autoload (first-time guide progress), OnboardingHint (bubble + next-goal chip), NextGoal
  toast/         Toast (brief messages)
  widgets/       CostRow, LockIcon, SafeArea
data/            JSON game data (buildings, rewards, levels, resources, minigames, needs, family, home, furniture, onboarding)
tests/           Headless smoke tests (tests/test_*.gd) + tests/framework/
tools/           run_tests.sh, screenshot.sh, build_theme.gd
docs/            DESIGN, ARCHITECTURE, BALANCE (economy assumptions and tuning notes)
```

## Autoloads (in `core/`, loaded in this order)
| Name         | Responsibility |
|--------------|----------------|
| `EventBus`   | Global signals only; no state. |
| `GameData`   | Loads and serves the JSON in `data/` (read-only). |
| `GameState`  | The single source of truth that gets saved: resources, city level/xp, placed buildings, family members, unlock flag, per-system sections. |
| `Economy`    | `can_afford(cost)`, `spend(cost)`, `grant(reward)`; turns mini-game results into rewards using `data/rewards.json`; pays out on `minigame_finished`. |
| `SaveManager`| Serialises `GameState` to `user://save.json`; loads at startup; autosaves on change (debounced 2 s), on window close and when the app is backgrounded. Versioned format. |
| `SceneRouter`| Switches between menus, city, home interior and mini-games with a fade; remembers where to return after a mini-game; hands context to the home scene; adapts the UI base size to portrait/landscape. |
| `Onboarding` | (`ui/onboarding/onboarding_controller.gd`) First-time guide progress: current step, completion on EventBus events, step rewards, skip. Draws nothing; see "Onboarding" below. |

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
| `family_viewed(member_id: String)` | FamilyController | Member card opened (`""` = family panel). Onboarding's "check on the family" step. |
| `home_entered` | HomeScene | End of the home interior's `_ready`. Onboarding's "visit our home" step. |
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
- `is_at_free_level_cap() -> bool` - not unlocked, at the free cap, and higher levels exist (the HUD, level-up toast and next-goal chip say so instead of stalling silently)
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
- `go_to_home(context = {})` - opens `HOME_SCENE`; `context` is readable there as `scene_context` (cleared by any other navigation). The home reads `"present_member_ids"`.
- `start_minigame(minigame_id) -> bool` - registry lookup; refuses unknown ids and `requires_full_game` games when locked
- `open_minigame_scene(scene_path, minigame_id)` - bypasses the registry (prototypes/debug)
- `return_from_minigame()`, `is_routed_minigame_active() -> bool`, `current_minigame_id`
- `is_transitioning() -> bool` - a fade is running; every navigation call is ignored meanwhile (double taps on Play / Continue / Enter home / New Game cannot open two scenes or clear the hand-over context)
- signal `scene_changed(scene_path)`; constants `MAIN_MENU_SCENE`, `CITY_SCENE`, `HOME_SCENE`

### CameraRig (`core/camera/camera_rig.gd`, `class_name CameraRig`)
A Node3D whose position is the ground focus point; it creates its own Camera3D.
Touch: 1-finger pan, pinch zoom, twist rotate. Mouse: left-drag pan (via
"emulate touch from mouse"), wheel zoom, right/middle-drag rotate + tilt.
Keys: WASD/arrows pan, Q/E rotate, +/- zoom. Uses `_unhandled_input`, so UI
presses never move the camera.
- signal `tapped(screen_position: Vector2)` - press+release without dragging
- `screen_to_ground(screen_position) -> Vector3` (`Vector3.INF` on miss), `focus_on(world_position, instant = false)`, `get_camera() -> Camera3D`
- exports: `min_distance`, `max_distance`, `start_distance`, `min/max/start_pitch_degrees`, `start_yaw_degrees`, `pan_limit`, `input_enabled` (disable while dragging a building),
  `rotate_enabled` (false = fixed angle; the home uses this), `rotate_sensitivity` / `invert_rotation` (player settings, see `GameSettings.apply_to_camera`)
- Screen insets: `bottom_inset`, `top_inset`, `left_inset` (pixels covered by UI). The view glides (camera `h/v_offset`) so the focus point sits in the middle of the uncovered area. `keep_in_view(world_point, top_margin = 0)` glides the focus there only if the point would be hidden (under a panel, under the HUD, off-screen). Scenes set the insets every frame from their panels' `get_covered_height()`.

### PlaceholderArt (`core/art/placeholder_art.gd`, static)
- `CELL_SIZE = 2.0` world units per grid cell - **the city grid must use this**
- `create_building(id) -> Node3D` / `create_building_from_definition(def)` - origin at footprint centre on the ground, front (door) facing +z; the definition's `style` picks the look (`block`, `house`, `shop`, `park`, `plaza`, `tree`, `bench`, `flowers`, `fountain`, `road`)
- `create_road_piece(connections: int) -> Node3D` - one road cell; `connections` is a `CityGrid.ROAD_*` bit mask (lane markings towards joined neighbours, kerbs elsewhere)
- `create_warning_marker() -> Node3D` - billboard "!" for buildings that aren't working
- `get_ghost_material(colour)`, `apply_ghost_look(node, colour)` - see-through previews
- `create_person(body_colour, hair_colour = transparent) -> Node3D` - origin at feet, faces +z (eyes), legs + body + head, optional hair cap; `PERSON_TOTAL_HEIGHT` = top of head
- `create_ground_tile(colour)`, `create_ground(cells: Vector2i)` (centred on origin), `create_box(size, colour)`
- `create_furniture(definition, cell_size) -> Node3D` - a piece from data/furniture.json (style: chair, armchair, sofa, bed, bunk_bed, table, fridge, stove, counter, screen, bookshelf, game_table, piano, lamp, rug, side_table, plant, fern); origin at footprint centre, front +z
- `create_room(cells, cell_size, wall_height) -> Node3D` - board floor centred on the origin plus walls along the north (-z) and west (-x) edges
  (both built in `core/art/placeholder_furniture.gd`, `PlaceholderFurniture`)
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
- Queries (family etc.): `get_buildings() -> Array[Dictionary]`, `get_building_at(cell) -> Dictionary` (any covered cell; `{}` if none), `get_definition(building) -> Dictionary`,
  `get_serves(building) -> Dictionary` (**use this, not the definition's "serves"**: the family house's comes from its furniture via `HomeStore.get_home_serves()`), `refresh_home_serves()` (re-read the home; done on load), `get_buildings_serving(need) -> Array` (working buildings only - road-connected where required - biggest restore first), `get_building_entrance_cell(building) -> Vector2i` (adjacent road cell, door side preferred; `CityGrid.NO_CELL` if none), `is_connected_to_road(building) -> bool`, `find_path(from_cell, to_cell) -> Array[Vector2i]` (4-way along roads, both ends included; empty if either cell isn't a road or they're not joined), `get_family_home() -> Dictionary`
- Picking: `pick_building(ray_origin, ray_direction) -> Dictionary` - first non-road building whose box (`get_building_pick_box(building) -> AABB`: footprint x data height + `PICK_ROOF_ALLOWANCE`) the ray hits. City taps, bulldoze selection and "Send to" use it, so tapping a roof picks that building rather than the ground cell behind it.
- Rules: `can_place(building_id, cell, rotation = 0) -> CityGrid.PlacementCheck` (`.ok`, `.reason`; checks bounds, overlap, buildable, unlock level, cost - a missing road is allowed, it just shows a warning), `place(building_id, cell, rotation = 0) -> bool` (spends via Economy, grants `build_xp`), `can_move(origin, new_cell, new_rotation)`, `move_building(origin, new_cell, new_rotation) -> bool` (free), `get_remove_refusal(building) -> String` (`""` = removable), `get_refund(building) -> Dictionary`, `remove(cell) -> bool` (refund = cost x `refund_ratio`)
- Catalogue: `is_unlocked(id)`, `get_unlock_level(id)`, `is_buildable(id)`, `get_cost(id)`, `get_categories() -> Array[Dictionary]`, `get_catalogue(category) -> Array[Dictionary]`
- `get_grid() -> CityGrid` for read-only queries (e.g. `get_road_neighbour_mask`, `get_footprint_cells`, `get_door_position`).
  `CityGrid.get_serves(id)` / `set_serves_override(id, serves)` / `clear_serves_override(id)` let one building id serve something other than its definition (used for the family house).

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
`BuildMenu`. The building info card refreshes when the map changes and
closes if its building was removed or moved; a hosted game that needs the
full game shows a disabled "Full game only" button with a one-line
explanation. A new city gets `starting_layout` from `data/city.json` once
(flag `starting_layout_placed` in `GameState.get_system_data("city")`).
Input: pressing on the ghost is claimed by BuildController (it is added after
CameraRig, so its `_unhandled_input` runs first); everything else reaches
CameraRig. Only `InputEventScreenTouch/Drag` drive world taps, so a touch is
never handled twice (the emulated mouse copy is ignored).

### Hud (`ui/hud/hud.tscn`, `class_name Hud`, CanvasLayer 10)
Resource chips, level + xp bar, Menu button; updates itself from EventBus.
- `add_action_button(text, on_pressed: Callable) -> Button` - add buttons to the top-right group
- `add_status_control(control)` - append a compact widget to the resource bar (used by the family happiness chip)
- `get_bottom_edge() -> float` - y of the bar's bottom (it wraps in portrait), for placing panels below it
- Keeps clear of notches / system bars using `SafeArea.get_insets(viewport)` (`ui/widgets/safe_area.gd`; checked on mobile and full-screen windows, 0 elsewhere)
- `format_amount(amount) -> String` (static, thousands separators)
- The level chip shows "Full game: more levels" (with a tooltip) while `GameState.is_at_free_level_cap()`.

#### Family (`family/`, Milestone 3)
`FamilyController` (node "Family" in the city scene, created by `city.gd`)
owns the members, their characters and the family UI. Nothing of it exists
outside the city scene, which is why needs only decay while the city is
open (not in mini-games, menus, or while the game is closed).

- `setup(city_map, camera_rig, hud, toast)` - called once by city.gd
- `handle_tap(screen_position) -> bool` - city.gd calls it after build mode; consumes taps on members (opens the card) and the building tap of "Send to"
- `open_member_card(member_id)`, `close_cards()`, `set_build_mode(active)` (closes cards, stops following, disables the chip)
- `get_visitor_names(building) -> PackedStringArray`, `get_visitors(building) -> Array[Dictionary]` (`{"id", "name", "colour"}`) - who is inside (the building info card shows each as a button that opens their card)
- `get_member_ids_at_home() -> PackedStringArray` (at the house door or inside it; handed to the home interior), `save_now()`
- `get_covered_height()`, `get_card_member_id()`, `get_focus_point()` - for keeping the carded member visible above the card
- `get_happiness_chip() -> Control` - the HUD heart, so the onboarding hint can point at it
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
Members inside a building are not tap targets: a tap there opens the
building's card (which lists who is inside).
Public: `member`, `get_activity_text()`, `is_at_home()`, `get_pick_position()`,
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

## Home interior (`home/`, Milestone 5a)
Opened from the family house's info card ("Enter home" ->
`SceneRouter.go_to_home({"present_member_ids": ...})`); "Back to city"
returns with `go_to_city()`. The city saves the family and the game before
leaving, and the home only reads them (care actions write the family back
through `GameState.set_family`), so needs survive the round trip exactly.
Needs do not decay indoors (only the open city runs the clock).

- `HomeLayout` (node-free) - the furniture on an 8x6 floor grid. Reuses
  `CityGrid` for footprints, rotation and overlap (same record shape:
  `{"id", "cell": Vector2i, "rotation"}`). `check_placement`, `add`,
  `remove`, `move`, `get_items` (sorted), `get_item_ids`, `get_item_at`,
  `clamp_origin`, `find_spot_near(item, taken)` (where a member stands),
  `find_free_cell`, `to_save_data()` / static `from_save_data(data, size, definitions, starter_set)`
  (no saved `"furniture"` list -> the starter set).
- `HomeComfort` (node-free) - furniture -> what the house restores.
  Per need: `base_serves` + boosts sorted biggest first, each further one
  counting `diminishing_factor` of the previous (x1, x0.5, x0.25...),
  clamped to the need's cap. `compute_serves(item_ids)` (same shape as a
  building's "serves"), `compute_need`, `preview_add`, `preview_remove`,
  `get_cap`, `get_boost`, `get_rating` (0..1 of cap), `get_rating_label`.
- `HomeStore` (static, autoload glue + **public API**) - data tables,
  `get_categories()`, `get_catalogue(category)`, `is_unlocked(id)`,
  `get_buy_refusal(id)`, `get_refund(id)`, `create_comfort()`,
  `load_layout()`, `save_layout(layout)`, and `get_home_serves()` which
  `CityMap` uses for the family house.
- `HomeScene` (`home/home.gd`, scene `home/home.tscn`) wires it up:
  `HomeRoomView` (room shell, furniture, members; ray-picks furniture by
  its box and members by screen distance), `HomeDecorator` (catalogue,
  ghost placement with the city's tap-then-confirm model, select ->
  Move / Rotate / Sell), `FurnitureMenu` and `ComfortPanel` (`ui/home/`),
  the reused `MemberCard` (Follow / Send hidden via
  `set_city_actions_visible(false)`; Care works) and a floating Decorate
  button. The camera has a fixed angle (`rotate_enabled = false`) with pan
  and zoom; the room is framed beside the comfort summary (landscape) or
  below it (portrait).
- Members at home stand next to the furniture that best boosts their
  lowest need (no indoor pathfinding). Positions are not saved.

## Onboarding (`ui/onboarding/`)
A light, skippable first-time guide, then a permanent "next goal" chip.

- `Onboarding` (autoload, `onboarding_controller.gd`) walks the steps in
  `data/onboarding.json`: welcome (button) -> lay a road -> build the café
  (skipped if it already stands) -> play Café Match -> check on the family ->
  visit the home. A step completes on its EventBus event (`building_placed`,
  `minigame_finished`, `family_viewed`, `home_entered`) - in whatever scene it
  happens, which is why it is an autoload - and grants its `reward` via
  `Economy.grant`. API: `is_active()`, `is_over()`, `get_current_step()`
  (texts filled with the family's names), `get_step_number()`,
  `get_step_count()`, `press_step_button()`, `skip()`,
  `consume_pending_celebration()`, `get_next_goal_texts()`; signals `changed`,
  `step_completed(step, reward)`.
- `OnboardingHint` (CanvasLayer 12, created by city.gd and home.gd) shows the
  step as a speech bubble from a family member below the HUD: goal, help
  text, reward, Skip guide (confirmation) and a minimise button. It never
  blocks input outside itself: the highlight around a registered target
  (`register_target("build_button" | "family_chip", control)`) ignores the
  mouse, and the bubble drops to a one-line header whenever a bottom panel
  needs the room (`set_available_bottom(y)`). Scenes read `get_bottom_edge()`
  (toasts go below it, `Toast.set_top_offset`), `get_top_inset()` (portrait:
  camera top inset) and `get_left_inset()` (landscape: the city frames the
  town to its right). A completed step shows "Done - ... +rewards" the next
  time a hint is on screen (e.g. back from the mini-game); the last step shows
  a "You're all set" bubble with Got it.
- After the guide (finished or skipped), the city calls
  `enable_next_goals(city_map)`: a slim chip refreshed every 2 s from
  `NextGoal.suggest(city_map)` (node-free, `next_goal.gd`): a need no
  connected building serves with at least `well_served_amount` ("Pip wants
  some fun - build something for Fun"), a building without a road, an
  affordable new building, the next level's unlock, saving up, the free
  level cap, decorating. Buildings that would do nothing for the player
  (no needs served and a locked mini-game) are never suggested.
- Saved in system section `"onboarding"`: `{"step", "finished", "skipped"}`.
  A save without the section but with xp counts as finished (no tour for
  existing players).

## Settings
`SettingsPanel` (main menu) offers rotate speed, invert rotation and
"Reset save..." (confirmation, then `SaveManager.start_new_game()`).
Preferences live in `user://settings.cfg` via `GameSettings` (static),
separate from the save so a reset keeps them; scenes call
`GameSettings.apply_to_camera(rig)`.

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
- Continue/Quit: when opened via SceneRouter, returns to the previous scene
  (once - repeat taps during the fade are ignored); when run stand-alone
  (F6), a new round starts. Quit pays nothing.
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
| `minigames.json` | Mini-game registry (id, title, description, scene, host_building, reward_profile, requires_full_game). |
| `buildings.json` | Building catalogue: id, name, category (catalogue tab), cost, build_xp, footprint `[w, d]`, unlock_level, serves `{need: amount}`, hosted_minigame, requires_road, optional buildable / removable, style, colour, height. |
| `city.json` | District size, bulldoze refund_ratio, catalogue categories (tabs), family_home_building, starting_layout for a new city. |
| `needs.json` | Needs (id, name, icon_text for bubbles, want_text for the card, colour, decay_per_minute), seek_threshold, satisfied_value, visit timing, mood labels, care_actions (id, name, cost, restores), progression (happy xp, satisfy bonus, cooldown, daily cap), behaviour (walk speed, idle/stroll timings, bubble timing). |
| `family.json` | Starting family: surname, default_start_need, members (id, name, colour, hair_colour, scale, trait, start_needs) and traits (name, description, decay_multipliers). |
| `home.json` | Home interior: room_size, cell_size, sell refund_ratio, comfort rules (base_serves, caps, diminishing_factor, rating_labels) and the starter_set. |
| `onboarding.json` | First-time guide steps (title, text, speaker, event + building/minigame, highlight, reward, skip_if_built), finish text, next-goal texts and `next_goal_rules.well_served_amount`. |
| `furniture.json` | Furniture catalogue: categories (tabs) and items (id, name, category, cost, footprint, unlock_level, boosts {need: points}, style, colour, height). |

## City ↔ family contract
`city.gd` creates `FamilyController`, routes world taps to it after build
mode (`handle_tap`), closes the family cards when a building card opens
(and vice versa via `card_opened`), shows `get_visitors` on the building
info card as buttons (each opens `open_member_card`), and calls
`set_build_mode`. It also keeps the subject of any open bottom panel
(ghost, selected building, tapped member) visible: every frame it sets
`CameraRig.bottom_inset` from the panels' `get_covered_height()` and
`top_inset` from the HUD, and calls `keep_in_view` when a panel opens or
changes subject.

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
`"family"`: `{"xp_day": "YYYY-MM-DD", "xp_today": int}` (daily xp cap).
System section `"home"`: `{"furniture": [{"id", "cell": [x, y], "rotation"}]}`
(missing = the starter set; written on the first home visit or change). System
section `"city"`: `{"starting_layout_placed": bool, "announced_level": int}` -
the last level-up shown to the player; most level-ups happen while a
mini-game pays out, so the city announces any newer level (with its
unlocks) when it next opens. System section `"onboarding"`: see Onboarding. Systems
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

## Audio (`core/audio/`)
`AudioManager` (autoload) plays all sound. Most sounds are triggered from
`EventBus` signals inside the manager, so gameplay code rarely calls it.

- `AudioManager.play(sfx_id, pitch_scale := 1.0, volume_db := 0.0)` — one-shot effect.
- `AudioManager.play_combo(sfx_id, step)` — same sound, pitch rising with a combo step.
- `AudioManager.play_countdown_tick()` — the shared "time is running out" tick.
- `AudioManager.play_music(track_id)` — crossfades to `town` or `games`; follows the scene automatically.
- Every button gets a tap sound automatically; override one with `button.set_meta(&"sfx", id)`.

Sound ids, volumes, pitch variance and rate limits live in `data/audio.json`.
The WAV files in `core/audio/sfx/` and `core/audio/music/` are generated by
`tools/audio/generate_audio.gd` and can be replaced by real recordings of the
same name. Run the game with `-- --audio-log` to print every sound played.
