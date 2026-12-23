# Architecture

## Folder layout
```
core/            Autoload singletons and shared code (owned by foundation)
  art/           PlaceholderArt factory (procedural meshes/colours), MeshParts (merges shapes into one mesh), TownBatch (MultiMesh town drawing)
  camera/        CameraRig (pan/zoom/rotate, mouse + touch, tap signal)
  debug/         DebugMode autoload, DebugRegistry, DebugCheats, DebugPresets, frame stats, log capture
city/            City scene: CityGrid (pure rules), CityMap (API), CityView, BuildController,
                 MinigameMarkers (play badges), GamesDirectory (Games list logic),
                 Walkways + WalkRoute (pavements, zebra crossings, pedestrian routes; node-free), ParkingBays (kerbside bays; node-free), RoadExtras (draws bays and the roads out of town)
  ambient/       AmbientLife: cosmetic cars (CarTraffic) and townsfolk (PedestrianCrowd), DrivePath, RoadLanes, JunctionBookings, TrafficCar, ActorFade, AmbientPopulation
family/          FamilyController, MemberActor (walking + autonomy), NeighbourActor, NeedsLogic, Resident + household model (Household, HouseholdLife, LifeStages, RelationshipRules, HouseholdRules, ...), FamilyDebug
home/            Home interior: HomeScene, HomeRoomView, HomeDecorator, HomeLayout, HomeComfort, HomeStore
minigames/
  common/        MinigameBase, MinigameResult, results panel, pause menu
  example/       "Tap Rush" template mini-game (not registered)
  match3/ memory/ ...   One folder per mini-game
ui/              HUD, menus, theme, reusable widgets
  theme/         ThemeBuilder (source) + main_theme.tres (generated)
  build/         BuildMenu (catalogue, placement and bulldoze bars)
  building_info/ BuildingInfoCard (tap a building)
  games/         GamesList (the HUD's "Games" panel)
  family/        MemberCard, FamilyPanel, HappinessChip
  home/          FurnitureMenu (catalogue / placement / selection bars), ComfortPanel
  splash/        SplashScreen (boot logo animation, played over the main menu) + boot_splash.png (generated)
  main_menu/     Main menu, MenuBackdrop (3D town behind it), AboutPanel, SaveSummary
  settings/      SettingsPanel (main menu overlay), GameSettings (device preferences)
  onboarding/    Onboarding autoload (first-time guide progress), OnboardingHint (bubble + next-goal chip), NextGoal
  toast/         Toast (brief messages)
  debug/         Debug overlay: DebugOverlay, DebugBugButton, DebugPanel, DebugPerfReadout + sections/ (built-in tabs)
  style/         The "Paper Town" look: UiStyle (tokens), UiIcons (icon set), UiKit (widget factory), PaperEdge, NeedMeter, ModelThumb - see "UI style"
  widgets/       BottomSheet (holder for panels along the bottom edge), PaperDialog, ConfirmDialog, Catalogue, ActionBar, WorldTag + WorldTagLayer (name tags and bubbles over the town), CostRow, SafeArea, MinigameIcon (procedural mini-game badges), GameLogo (procedural logo), ButtonJuice (hover/press scale)
data/            JSON game data (buildings, rewards, levels, resources, minigames, needs, family, home, furniture, onboarding, main_menu, markers, ambient)
tests/           Headless smoke tests (tests/test_*.gd) + tests/framework/
tools/           run_tests.sh, screenshot.sh, traffic_sweep.sh, build_theme.gd, build_boot_splash.gd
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
| `UiScale`    | (`core/ui_scale.gd`) Sizes the logical canvas to the physical screen and the player's "Interface size". See "UI scale" below. |
| `SceneRouter`| Switches between menus, city, home interior and mini-games with a fade; remembers where to return after a mini-game; hands context to the home scene. |
| `Onboarding` | (`ui/onboarding/onboarding_controller.gd`) First-time guide progress: current step, completion on EventBus events, step rewards, skip. Draws nothing; see "Onboarding" below. |
| `DebugMode`  | (`core/debug/debug_mode.gd`) Playtest tools: the bug button and debug panel in every scene, once switched on. Off = nothing created or processed. See "Debug mode" below. |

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
| `resident_met(resident_id: String, other_id: String)` | FamilyController | A resident met someone for the first time. Onboarding's "meet a neighbour" step. |
| `relationship_changed(resident_id: String, other_id: String, stage: String)` | FamilyController | A relationship reached a new stage. |
| `household_changed` | FamilyController | Someone joined, moved in / out or passed away. |
| `resident_passed(resident_id: String, memorial: Dictionary)` | FamilyController | `memorial` is the family-history entry. |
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
- `create_building(id) -> Node3D` / `create_building_from_definition(def)` - origin at footprint centre on the ground, front (door) facing +z; the definition's `style` picks the look (`block`, `house`, `shop`, `park`, `plaza`, `tree`, `bench`, `flowers`, `fountain`, `road`). The node holds ONE MeshInstance3D (`MESH_NODE_NAME`, "Mesh") with the merged mesh of `get_building_mesh(def) -> Mesh` (cached per look); `casts_shadow(def) -> bool` (roads, benches, flower beds, fountains: no)
- `create_road_piece(connections: int, mid_crossing = false) -> Node3D` - one road cell (one merged mesh, `get_road_mesh(connections, mid_crossing) -> Mesh`); `connections` is a `CityGrid.ROAD_*` bit mask. Cross-section of a 2.0 cell: carriageway +-`ROAD_CARRIAGEWAY_HALF_WIDTH` (0.6; two lanes, cars on the right) and a raised pavement band (`SIDEWALK_*`, kerb stones `KERB_*`) on every side that does not join a road, plus the corner squares between two joined sides. Centre-line dashes on straights, bends and dead ends; a junction (3+ joined sides) has a zebra (`CROSSING_*`) across every joined arm instead; `mid_crossing` adds a zebra across the middle of a straight. So there are at most 16 x 2 road looks
- `get_vehicle_length(style)`, `get_vehicle_width(style)` - vehicle body size before the data `scale`
- `create_warning_marker() -> Node3D` - billboard "!" for buildings that aren't working (not used on play buildings: their badge shows it)
- `is_play_building(definition) -> bool` - hosts a mini-game registered in `minigames.json`; such buildings get a **rooftop play sign** (accent-coloured roof trim + a sign board with a white "play" triangle, sizes in `data/markers.json` "sign") added by `create_building*`; `get_play_accent_colour()` (the shared "play" colour, `markers.json`)
- Ambient actors, each ONE merged vertex-coloured mesh (one draw call), cached per look: `create_vehicle_mesh(style, colour) -> Mesh` (`VEHICLE_CAR` / `VEHICLE_VAN` / `VEHICLE_BUS`; origin on the ground, front +z), `get_vehicle_length(style)`, `create_townsperson_mesh(body, hair = transparent) -> Mesh` (same build as `create_person`), `get_vertex_colour_material()`
- `get_parking_bay_mesh()`, `get_tunnel_road_mesh()` - the kerbside bay and the road out of town (sizes: `BAY_*`, `TUNNEL_*`), drawn by `RoadExtras`
- `get_ghost_material(colour)`, `apply_ghost_look(node, colour)` - see-through previews
- `create_person(body_colour, hair_colour = transparent) -> Node3D` - origin at feet, faces +z (eyes), legs + body + head, optional hair cap; `PERSON_TOTAL_HEIGHT` = top of head. One merged mesh (the `create_townsperson_mesh` one) under the node: move / turn / scale / hide the node, there are no per-part children
- `create_ground_tile(colour)`, `create_ground(cells: Vector2i)` (centred on origin; ONE mesh, checker in vertex colours, `get_ground_mesh(cells)`), `create_box(size, colour)`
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
- `get_walkways() -> Walkways` - the pavement network for the current roads (built on first use after each map change, then shared by everyone: road art, cars, townsfolk, residents, neighbours). See "Pavements and crossings" below
- Geometry: `get_district_size() -> Vector2i`, `cell_to_world(cell) -> Vector3` (cell centre, y = 0), `world_to_cell(world) -> Vector2i`, `get_building_world_centre(building) -> Vector3`, `get_building_door_world(building) -> Vector3`, `is_in_bounds(cell)`, `is_cell_free(cell)`, `is_road(cell)`
- Queries (family etc.): `get_buildings() -> Array[Dictionary]`, `get_building_at(cell) -> Dictionary` (any covered cell; `{}` if none), `get_definition(building) -> Dictionary`,
  `get_serves(building) -> Dictionary` (**use this, not the definition's "serves"**: the family house's comes from its furniture via `HomeStore.get_home_serves()`), `refresh_home_serves()` (re-read the home; done on load), `get_buildings_serving(need) -> Array` (working buildings only - road-connected where required - biggest restore first), `get_building_entrance_cell(building) -> Vector2i` (adjacent road cell, door side preferred; `CityGrid.NO_CELL` if none), `is_connected_to_road(building) -> bool`, `find_path(from_cell, to_cell) -> Array[Vector2i]` (4-way along roads, both ends included; empty if either cell isn't a road or they're not joined), `get_family_home() -> Dictionary`
- Picking: `pick_building(ray_origin, ray_direction) -> Dictionary` - first non-road building whose box (`get_building_pick_box(building) -> AABB`: footprint x data height + `PICK_ROOF_ALLOWANCE`) the ray hits. City taps, bulldoze selection and "Send to" use it, so tapping a roof picks that building rather than the ground cell behind it.
- Unlock and cost checks honour the debug cheats (`DebugCheats`, see "Debug mode").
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
# walk (on the pavements, crossing only at zebras):
var walk: WalkRoute = map.get_walkways().route_to_point(
    map.get_building_door_world(home), map.get_building_door_world(targets[0]))
# each frame: position = walk.advance(position, speed * delta, delta, map.get_walkways(), Engine.get_process_frames())
```

### Pavements and crossings (`city/walkways.gd`, `city/walk_route.gd`, node-free, tested in `tests/test_walkways.gd`)
People never walk in the carriageway except straight across a zebra.
`Walkways` is built from the road cells (`Walkways.new(grid, ambient.json "walkways")`):
- **Pedestrian graph** (an `AStar2D`, no nodes): four corner points per road
  cell on the walk line (`SIDEWALK_WALK_LINE`, 0.83 from the cell middle -
  always on pavement), joined along each pavement edge (a side with no road)
  and on to the neighbouring road cells' corners. Crossing edges: across
  every arm of a junction, and across a straight at a **mid-block crossing**.
  Crossing edges cost `crossing_cost` x their length, so a walker only
  crosses when it saves a real detour, and always perpendicular to the road.
  Roads running into the district edge stay open there (`effective_mask`):
  no pavement across them, no way across.
- **Mid-block crossings** (`find_mid_block_crossings`, deterministic, used by
  the road art too): along each run of two-way cells, every building
  entrance must be within `crossing_reach_cells` of a junction / dead end /
  crossing; if not, a zebra goes on the entrance cell if it is straight,
  else the nearest straight within reach. A closed loop always gets one.
- **Routes**: `route_to_point(from, to, lateral)` (door to door) and
  `route_to_cell(from, cell, lateral)` (a stroll) return a `WalkRoute`
  (points, which legs are crossings, cells). A walker starting or ending
  in the carriageway (old saves, a road built under them) steps out at the
  nearest crossing end. Walkers keep to their right: on a pavement next to
  the carriageway they shift `pass_offset` outwards when it is on their
  left, plus a per-walker `lateral`, so people walking opposite ways pass
  on different lines; on a zebra they keep right by a quarter of that.
- **Parking bays** (`ParkingBays.find`, `get_parking_bays()`, at most
  `max_parking_bays`): a lay-by two straight road cells long, let into the
  pavement on the right-hand side near a home, shop or fun building - only
  where the building plots beside it leave room to walk behind, away from
  zebras, junctions and front doors. It takes no buildable cell and simply
  goes away when something is built that leaves no room. The walk line
  swings out behind it (1.17 instead of 0.83); no route cuts through one,
  and `keep_off_bays(point)` moves a standing spot behind it. Bays and
  zebras depend only on the map, so art, cars and people always agree.
- **Right of way** (per crossing, stamps keyed by frame number; "recent" =
  this frame or the one before): a walker at the kerb of a crossing leg
  `claim_approach`es it and waits while `is_blocked_for_people` (a car has
  marked itself committed - on the zebra or unable to stop - or has
  priority), at most `kerb_wait_max_seconds` (counted in
  `Walkways.stats.kerb_timeouts`); on the zebra it `claim_on`s it, and it
  claims the next crossing within `approach_distance` ahead. Cars see
  `is_occupied` / `is_approached` (see Ambient life). `is_in_carriageway`
  and `crossing_at` are for tools and tests.

### City scene internals (`city/`, not for other systems)
`city.gd` wires the nodes and routes taps (build mode first, else the
building info card); `CityView` draws from CityMap (ground mesh + a `TownBatch`, see "Rendering and performance"); `BuildController` runs the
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

### Finding mini-games in the city
Play buildings (`PlaceholderArt.is_play_building`) stand out three ways:
- **Rooftop play sign** (PlaceholderArt, see above) in the shared accent colour.
- **Floating badges** (`MinigameMarkers`, `city/minigame_markers.gd`, node in
  the city scene): a billboard map-pin over each play building with its
  mini-game's icon. Icons are drawn by `MinigameIcon`
  (`ui/widgets/minigame_icon.gd`; a Control for UI, or the static
  `draw_badge` / `draw_pin_badge` from any CanvasItem) and baked once per icon
  and state into mipmapped textures. States: playable (bright, bobbing),
  locked (full game: grey + padlock), no road (amber ring + "!" - CityView
  then draws no separate "!"). Size eases from `points_near` to `points_far`
  (points, `data/markers.json` "marker") with camera distance, so badges
  stay readable when zoomed out and never dominate up close. Drawn without
  depth test (over buildings) under all UI. API: `setup(map, rig)`,
  `pick(screen_position) -> Dictionary` (building whose badge is there; `{}`
  in build mode), `set_build_mode(active)` (fade to `build_mode_alpha`),
  `set_hidden_origin(origin)` (building being moved), `rebuild()` (automatic
  on `map_changed` and unlock changes). Not physics-pickable: city.gd asks
  `pick` from its tap handler (build -> family -> badge -> building box), so a
  badge tap opens the building card exactly once on mouse and touch.
- **Games list**: the HUD's accent-coloured **Games** button opens
  `GamesList` (`ui/games/games_list.gd`, display only, signals `go_pressed(id)`,
  `action_pressed(id)`, `closed`) filled from `GamesDirectory`
  (`city/games_directory.gd`, plain object over CityMap): per registered
  mini-game its icon, title and status - "Play now at the Corner Café",
  "The Library needs a road to open", "Build the Market Hall first - unlocks
  at level 3" / "- needs 300 coins, 20 materials", "Full game only". Buttons:
  **Go** (placed hosts; "Go (3)" when there are several) flies the camera to
  the host nearest the view and opens its card - pressing Go again while
  still there cycles to the next copy; **Play** starts the game directly
  (needs a road-connected host and the unlock); **Build** starts placing the
  host building (when unlocked and affordable). The list refreshes on money,
  level, unlock and map changes and closes on a world tap or build mode.

### Ambient life (`city/ambient/`)
Purely cosmetic cars and townsfolk. `AmbientLife` (node in the city scene,
created by city.gd with `setup(map, family_positions_callable)`; the
callable only feeds `get_people_positions()` for tools) owns
`CarTraffic` and `PedestrianCrowd` and moves them all from its own
`_process` (one loop per kind, no per-actor scripts, no physics bodies,
one merged mesh per actor). Nothing is saved: every time the city opens the
town is filled straight away (people already mid-walk), then topped up.
- Population (`AmbientPopulation`, node-free, tested): per kind
  `per_road_cell x road cells + per_building x road-connected buildings +
  per_level x (level - 1)`, capped at `max`, none below `min_road_cells`. A
  fractional target becomes an occasional visitor. All in `data/ambient.json`
  (also the master `enabled` switch and `cast_shadows`).
- **Nobody ever shrinks, pops or teleports in view.** Cars and people are
  added and taken away only behind something (a front door, the tunnel out
  of town) or where the camera can't see (`AmbientLife._can_see`: frustum
  test). The one exception: the player bulldozes the road or bay under
  somebody - they fade out over half a second (`ActorFade`).
- Roads (`RoadLanes`, node-free, tested): built from `CityGrid` road cells on
  every `map_changed`; states are (cell, heading). `explore` / `trace` find
  ways, `get_border_exits` the roads that run into the district edge (out of
  town), `get_endless_states` the loops a bus can go round for ever.
- How a car moves (`DrivePath`, node-free, tested): a whole trip is ONE
  smooth path planned before setting off, made of pieces (straight, turn,
  three-point turn, into / out of a bay, to / from the tunnel). A point on
  it is where the rear axle is and the car points along it, so the pose is
  a function of the distance driven and nothing else: **a standing car
  cannot turn**, and every turn is as wide as its path. Never smooth or
  nudge a car's position or heading separately. Speed limits are part of
  the path (bends by `grip`, bays, the end) with braking worked out
  backwards. Piece shapes are cached and shared: read only (packed arrays
  are passed by reference - reversing one in place once made every car
  swivel in its lane). Cars drive on the right, `lane_offset` from the
  centre line.
- Trips (`CarTraffic`): a car starts in a parking bay (waits for a gap,
  pulls out) or drives in from out of town, and ends in a free bay
  (reserved for it) or out of town. Dead ends are avoided; only when
  nothing can be reached otherwise does a car (never a van or bus) make a
  slow three-point turn at the end of the road, and vans don't park where
  they could not leave. Buses don't park: through town, or round and round.
  The population target counts cars on the road; besides those,
  `parked_share` of the bays (at most `max_parked`) hold a parked car. A new
  town has one bay: one parked car that goes for the occasional drive. A
  road at the district edge goes on for 7 units and into a tunnel under a
  hill, inside which cars come and go.
- Traffic rules (no physics):
  - keep `gap` behind the car ahead on their path (oncoming cars don't
    count); when that one is queuing, stop short of a zebra;
  - junctions and dead ends take one car at a time, bends one direction at
    a time (`JunctionBookings`). A car books the next such cell - and any
    directly after it with no room to stop between, so two cars never each
    hold what the other needs - when it gets close, waits with its bumper
    `JUNCTION_STOP_MARGIN` back, longest-waiting first, frees it once its
    tail is out;
  - **zebras**: stop before the line (any part of the body, plus
    `PERSON_CLEARANCE`) for anyone on or walking up to a crossing; mark
    crossings the car is on or can no longer stop for (`crossing_stop_margin`,
    harder braking for someone who stepped out late), so people wait; after
    `crossing_patience_seconds` stopped, take the turn (people not yet on
    the zebra let it go). No braking for people anywhere else: nobody is
    ever in the carriageway outside a zebra;
  - after `give_up_wait_seconds` waiting, a car ignores other cars for 2 s
    (a safety net; 0 times in all measurements) but still stops for people.
    `CarTraffic.stats` counts `ghost_through`, `crossing_stops`,
    `priority_turns`, `faded`.
- Checks: `tests/test_traffic.gd` watches every car every step through
  `TrafficProbe` (turn rate, sideslip, jumps, scale, kerbs, touching,
  appearing / vanishing in view) on small maps (`TrafficMaps`);
  `tools/traffic_sweep.sh` does it for much longer. Run it after any change
  here - and look at the cars: counters alone missed the swivelling.
- Townsfolk (`PedestrianCrowd`): smaller, muted, no family hair colours, no
  bubbles, never tappable. They step out of a building, walk the pavements
  (`Walkways.route_to_point` / `route_to_cell`, reachability from
  `CityMap.find_path`), linger by benches / parks / fountains / flower beds
  or window-shop, then walk in through the front door of a shop or home (one
  tall enough to hide them) and are gone; new ones come out the same way.
- Map changes: a car whose way ahead is removed plans another one from where
  it can still get to (none: it stops and is removed once out of view, or
  fades after a while); a parked car whose bay went drives off; every booking
  is redone; people whose route or destination vanished re-plan on the new
  pavements. Build mode
  carries on regardless; nothing here takes input.
- Cost (measured, big city preset: ~15 cars + ~26 people): ~0.5 ms of
  script per frame headless (cars, crossings and walkers); +10-20 draw
  calls on screen. Building the pavement graph after a map change: ~3.4 ms
  in the big city (most of it finding building entrances).

### Hud (`ui/hud/hud.tscn`, `class_name Hud`, CanvasLayer 10)
Top left: level badge (xp ring) and one chip per resource (icon + amount).
Top right: speaker and menu (upright phones: bottom left). Bottom right, in
thumb reach: the dock with the scene's own big buttons (Build and Games, or
City and Decorate), which hides while a bottom panel is open. Updates itself
from EventBus.
- `add_action_button(text, icon_name, on_pressed, variation = &"AccentButton") -> Button` - add a button to the dock (in the order added); `set_dock_visible(shown)`, `get_dock_height()`
- `add_status_control(control)` - append a compact widget to the resource bar (used by the family happiness chip)
- `get_bottom_edge() -> float` - y of the bar's bottom (it wraps in portrait), for placing panels below it
- Keeps clear of notches / system bars using `SafeArea.get_insets(viewport)` (`ui/widgets/safe_area.gd`; checked on mobile and full-screen windows, 0 elsewhere)
- `format_amount(amount) -> String` (static, thousands separators)
- The level badge's tooltip explains "Full game: more levels" while `GameState.is_at_free_level_cap()`.

#### Family / residents (`family/`)
The household is a generational life sim built from node-free logic
classes (smoke-tested in `tests/test_residents.gd`) plus a scene layer that
only exists in the city. Tunables: `data/family.json`.

**Node-free model and rules**
- `Resident` - one person (household member or named neighbour): id,
  first name, surname, gender (`woman` / `man` / `non_binary`), attraction
  (genders they can fall for), colours, trait, life `stage` +
  `stage_progress` (0..1), needs, `parent_ids`, `generation`, `origin`
  (first / newcomer / neighbour / moved_in / adopted / born). Pronouns come
  from the gender's data; `fill_text("{name} ... {their} ...", other)` fills
  name/pronoun fields (`{They}`, `{is}`, `{s}` for verbs ...).
  `from_dict` / `to_dict`.
- `ResidentGenerator` - random people from data (names, colours, traits,
  gender weights, attraction chances); `make_newcomer`, `make_neighbour`,
  `make_compatible_with` (guarantees each single grown-up has someone who
  could date them).
- `LifeStages` - child -> teen -> adult -> elder (minutes of play per
  stage, age range, figure scale, walk speed, elder grey hair);
  `advance(resident, seconds)` returns grew_up / passed;
  `advance_without_passing` (indoors).
- `RelationshipRules` - stages stranger -> acquaintance -> friend ->
  dating -> partner -> living_together -> married, points per stage,
  automatic vs. player-chosen ("romantic") steps and their gates,
  interactions (chat / gift / hang out / date: points, cooldown, cost),
  `are_mutually_attracted`, `get_status(actor, other, ...)` -> stage,
  progress, state (`not_met` / `growing` / `ready` / `blocked` / `friends`
  / `complete`), next action text, missing requirements and a hint.
- `HouseholdRules` - household cap, life-quality multiplier (happiness,
  home comfort, amenities -> 0.5..1.6x), beds (sleeping places from
  furniture), requirement checks, child status (adopt for anyone; baby for
  a couple living together), neighbour population (`top_up_neighbours`),
  unique names.
- `Household` - members, neighbours, relationships (`"a|b"` ->
  `{stage, points, met_at}`), history (memorials and people who moved out),
  play clock, cooldowns; `from_save` / `from_game_state` /
  `save_to_game_state`, `move_in`, `move_out`, `pass_away`,
  `welcome_newcomer`, `get_lead`, `get_partner_id`.
- `HouseholdMigration` - converts version-1 saves (fixed family of three
  from data) into residents with a relationship (see Save format).
- `HouseholdLife` - the one service every caller uses (city controller,
  home scene, debug tools): `ensure_someone_lives_here`, `advance_time(seconds,
  aging_rate, allow_passing)`, `meet`, `add_shared_time`,
  `get_interaction_refusal` / `apply_interaction`, `get_status`,
  `take_step(actor, other, context, force)`, `set_relationship_stage`,
  `get_child_status` / `welcome_child`, `pass_away`, `move_out`,
  `top_up_neighbours`, `suggest_name`. Every change returns **events**
  (`{"type": first_resident | newcomer | grew_up | passed | met | stage |
  moved_in | married | child | moved_out, ...}`) for the caller to show.
  Costs are not spent here: the caller pays through `Economy`.
- `LifeContext` - what the rules need to know about the world right now
  (per-person happiness, home comfort 0..1, connected social places,
  meeting place name, sleeping places).
- `HouseholdPresenter` - every player-facing text and UI data dictionary
  (cards, People rows, family tree, next goal, moment cards, toasts).

**City scene layer.** `FamilyController` (node "Family" in the city scene,
created by `city.gd`) owns the `HouseholdLife`, one `MemberActor` per
resident, one `NeighbourActor` per neighbour and the household UI. Each
frame: needs decay, ageing (`0` when Settings > Pause aging, else
`DebugCheats.aging_speed()`), happy xp; every 0.5 s grown-ups inside a social
place grow closer to neighbours standing at it (first time = they meet);
every 2 s the `LifeContext` is rebuilt (`HomeStore.get_comfort_score()`,
beds from `HomeStore.get_item_ids()`, connected social places).
- `setup(city_map, camera_rig, hud, toast)`; `handle_tap(screen_position)
  -> bool` (residents and visible neighbours are tap targets)
- `open_member_card(id)` (a neighbour id opens their card),
  `open_person_card(id)`, `open_people_panel(id = "")`,
  `open_child_flow(parent_id = "")`, `open_family_tree()`, `close_cards()`,
  `set_build_mode(active)`
- `get_visitors(building)` (residents inside + neighbours at the door),
  `get_visitor_names`, `get_member_ids_at_home()`, `get_people_positions()`
  (tools: overlap checks), `save_now()`, `get_covered_height()`,
  `get_card_member_id()`, `get_focus_point()`, `get_happiness_chip()`,
  `get_next_goal()` (fed to the next-goal chip)
- `get_life()`, `get_context()`, `get_members() -> Array[Resident]`,
  `get_member(id)`, `get_actor(id) -> MemberActor`,
  `get_neighbour_actor(id)`, `get_moments()`, `get_actor_id()` (the
  grown-up doing the socialising), `get_happiness()`
- actions: `care`, `send_member_to`, `say_hello(member, neighbour)` (walks
  over; they meet on arrival), `interact(member, other, interaction_id)`,
  `take_relationship_step(member, other)`, `welcome_child(parent, route,
  name, gender)`, `move_out(member)`
- `apply_events(events)` - show the results of a change made directly
  through `get_life()` (debug tools)
- signals `card_opened`, `visitors_changed`

Events become moments (`MomentCard`: wedding, child, grew up, farewell,
newcomer, moved in - a short tweened card with procedural hearts /
sparkles / petals from `MomentArt`), toasts, sounds (AudioManager ids
`member_selected`, `star_earned`, `level_up`, `need_restored`,
`panel_open`) and EventBus signals. A wedding sends the couple to the
first standing venue in `wedding.venues`. A passing fades the figure out,
places the keepsake item (`HomeStore.give_item`) if there is room, and if
nobody is left a newcomer arrives (city and home untouched).

`MemberActor` (one per resident) is the visible character and its autonomy:
think (lowest need below `seek_threshold` that a reachable working building
serves) -> walk there on the pavements (`Walkways` route; road reachability
and choices still from `find_path`) -> visit (figure hides, bubble over the door,
needs restored) -> think again / stroll / walk home. Size, walk speed and
hair follow the life stage (`refresh_look()` after growing up). Extra
public API: `go_to_event(building)`, `fade_away(on_done)`, `get_slot()`.
`NeighbourActor` walks between social places, stays a while, shows a name
tag (a yellow "New!" until met, then coloured by closeness), and can `hold(seconds)`
for a resident coming to say hello. Residents and neighbours walk the
pavements like townsfolk (zebras only, waiting at the kerb for cars) and
stand on the pavement by a door; `WorldTagLayer` keeps
the tags of people standing together from covering each other.

UI (`ui/family/`, display only): `MemberCard` (one compact card: portrait, stage,
age bar, relationships, People, Grow the family, Move to own place),
`FamilyPanel` (all residents + People / Family tree / Grow the family),
`PersonCard` (a neighbour or housemate as seen by the socialising grown-up:
stage bar, hint, missing requirements, Say hello, interactions with cost
and cooldown, the next romantic step), `PeoplePanel` (known people with
their next step, new faces), `NewChildPanel` (adopt / baby, then naming
with pronoun choice, editable LineEdit with on-screen keyboard, Shuffle),
`FamilyTreePanel` (generations, memorial rings), `MomentCard`,
`HappinessChip`.

Home: `home/home.gd` builds a `HouseholdLife` from GameState, shows the
residents at home (stage size, grey hair), ages them while open but never
lets anyone pass indoors, and saves the household back.

Progression (`data/needs.json` "progression") is unchanged: happy xp per
interval while happiness >= threshold, satisfy bonus, daily cap; care never
gives xp. Saving: every 15 s, after every event and when the scene closes.
Positions are not saved.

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
  `set_city_actions_visible(false)`; Care works) and a Decorate
  button in the HUD's dock. The camera has a fixed angle (`rotate_enabled = false`) with pan
  and zoom; the room is framed beside the comfort summary (landscape) or
  below it (portrait).
- Members at home stand next to the furniture that best boosts their
  lowest need (no indoor pathfinding). Positions are not saved.

## Onboarding (`ui/onboarding/`)
A light, skippable first-time guide, then a permanent "next goal" chip.

- `Onboarding` (autoload, `onboarding_controller.gd`) walks the steps in
  `data/onboarding.json`: welcome (button) -> lay a road -> build the café
  (skipped if it already stands) -> play Café Match -> check on the resident ->
  visit the home -> meet a neighbour. A step completes on its EventBus event
  (`building_placed`, `minigame_finished`, `family_viewed`, `home_entered`,
  `resident_met`) - in whatever scene it
  happens, which is why it is an autoload - and grants its `reward` via
  `Economy.grant`. API: `is_active()`, `is_over()`, `get_current_step()`
  (texts filled from the saved household: `{first_name}` = the lead
  resident, `{surname}`, `{names}`), `get_lead_resident()`, `get_step_number()`,
  `get_step_count()`, `press_step_button()`, `skip()`,
  `consume_pending_celebration()`, `get_next_goal_texts()`; signals `changed`,
  `step_completed(step, reward)`.
- `OnboardingHint` (CanvasLayer 12, created by city.gd and home.gd) shows the
  step as a speech bubble from the lead resident (step `"speaker": "lead"`)
  below the HUD: goal, help
  text, reward, Skip guide (confirmation) and a minimise button. It never
  blocks input outside itself: the highlight around a registered target
  (`register_target("build_button" | "family_chip", control)`) ignores the
  mouse, and the bubble drops to a one-line header whenever a bottom panel
  needs the room (`set_available_bottom(y)`). Scenes read `get_bottom_edge()`
  (toasts go below it, `Toast.set_area`), `get_top_inset()` (portrait:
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

## Boot, splash and main menu
- Engine boot: `application/boot_splash/bg_color` is the splash's navy and
  `show_image` is off, so native builds go straight from a navy screen into
  the animated splash. `boot_splash/image` (`ui/splash/boot_splash.png`,
  made by `tools/build_boot_splash.gd`) is still exported: the web preset's
  `html/head_include` CSS shows it, with a themed progress bar, on the HTML
  loading screen while the wasm downloads.
- `run/main_scene` is the main menu. The first time it opens in a run (and
  only when it is the boot scene: `SplashScreen.should_play`) it adds a
  `SplashScreen` on top: the `GameLogo` builds itself (~2 s), then glides
  onto the menu's own logo while the navy fades out. Any click / tap / key
  / gamepad button skips. A static flag stops it replaying when the player
  returns from the city. Skipping counts as the web audio-unlock gesture
  (AudioManager listens in `_input`, before the GUI).
- `MenuBackdrop` (Node3D under the menu) draws a read-only town with
  `CityGrid` + `PlaceholderArt` (no CityMap/CityView, so the menu can never
  write to the save): the player's city if the save has at least
  `own_city_min_buildings` non-road buildings, otherwise the island diorama
  from `data/main_menu.json` with the family strolling. The menu passes the
  screen area left free by the UI to `frame_area(rect)`; the orbiting camera
  zooms and offsets (`h_offset`/`v_offset`) so the town sits there.
- Layout: landscape = logo + buttons in a left column on a paper sheet;
  portrait = logo top, buttons bottom, town between (paper with a scalloped
  edge, `PaperEdge`). Primary button is
  Continue (with `SaveSummary.describe()`) or New Game; the others are
  plain buttons.
- `GameInfo` (`core/game_info.gd`) is the one place that reads the title
  (`application/config/name`) and version (`application/config/version`).

## Settings
`SettingsPanel` (main menu) offers interface size (see "UI scale"), rotate speed, invert rotation and
"Reset save..." (confirmation, then `SaveManager.start_new_game()`).
Preferences live in `user://settings.cfg` via `GameSettings` (static),
separate from the save so a reset keeps them; scenes call
`GameSettings.apply_to_camera(rig)`. Debug mode keeps its preferences in the
same file's `[debug]` section (`get_debug_setting` / `has_debug_setting` /
`set_debug_setting`). The old "Full game unlocked (playtest switch)" moved
to the debug panel (Economy tab).

## Debug mode (`core/debug/`, `ui/debug/`)
Playtest tools reachable in **release and web builds** but invisible to
normal players. `DebugMode` (autoload) owns the on/off state; while off it
creates nothing, processes nothing and draws nothing (registering controls
only stores a few callables).

Switching on: automatically in debug (editor) builds when the game's main
scene boots (never for boot scenes under `res://tools/` or `res://tests/`, so
screenshots and tests stay clean); **7 quick taps on the main menu's version
label** (`DebugMode.attach_unlock_gesture(label)`, the one hook in
`main_menu.gd`; adds a 96x64 transparent tap area; taps go through
`MinigamePointer`, so each finger/mouse press counts once); `?debug=1` in the
web page URL (`?debug=0` forces off; read with `JavaScriptBridge`, guarded by
`OS.has_feature("web")`; may not reach a game hosted in an iframe, hence the
gesture); `-- --debug-mode` / `-- --no-debug-mode` on the command line. The
gesture and the panel's "Turn debug mode off" are remembered in
`settings.cfg`; URL and command line only last for that run. Startup logs
`DebugMode: on (<reason>)`.

What it draws (`DebugOverlay`, CanvasLayer 128 - above the scene fade - under
the autoload, so it survives scene changes; processes while paused; its
animations ignore `Engine.time_scale`): a draggable bug button
(`DebugBugButton`, remembers its position as a share of the screen, clamped
to the safe area, hidden while the panel is open), the panel
(`DebugPanel`: right-hand column in landscape, bottom sheet in portrait;
tabs, scrolling content, 48 px targets; swallows every tap on it while the
rest of the screen stays playable), the compact perf readout
(`DebugPerfReadout`, mouse-transparent, any corner) and short messages.
F3 or backquote toggles the panel.

Public API (besides the registry below): `is_enabled()`,
`set_enabled(on, remember = true)`, signal `enabled_changed(enabled)`,
`toggle_panel()`, `is_panel_open()`, `show_message(text)`,
`set_game_speed(scale)` / `get_game_speed()` / `step_frame()` (Engine.time_scale;
while paused a scene fade still runs so navigation never hangs),
`set_game_ui_hidden(hidden)` (hides the current scene's CanvasLayers),
`set_audio_muted(muted)` (master bus), `share_text(text) -> bool` (prints, and
copies where possible - call from a press), `replace_game_state(state)`
(load a state dictionary, save, open the city), `reload_state_in_place()`,
`frame_stats` (`DebugFrameStats`, real-time frame times), `get_log_entries()`
(last 50 warnings/errors, captured by a `Logger` added only while on).

Cheats are consulted through **one query point**, `DebugCheats` (static,
`core/debug/debug_cheats.gd`): `ignores_unlock_levels()` (used by
`CityMap.is_unlocked` and `HomeStore.is_unlocked`) and `ignores_costs()`
(used by `Economy.can_afford` / `Economy.spend`; CityMap's and HomeStore's
affordability checks go through Economy). Never write `if debug:` checks
elsewhere - add a query to DebugCheats. Cheats reset when debug mode turns
off and are not saved.

`DebugPresets` (static) builds test saves as `GameState.to_save_dict()`
dictionaries - fresh game, small town (level 2), big city (level 6),
end game (level 8, rich) - laying buildings out on a scratch `CityGrid` with
the real data, so they stay valid when data changes (smoke-tested).

### Adding your own debug controls (the registry)
Any system can add a tab or controls without touching `ui/debug/`. All
calls are cheap and safe while debug mode is off; registering the same
section title / control label again replaces it.

- `DebugMode.register_section(title, builder = Callable(), order = 100, visible_when = Callable())` -
  creates/updates a tab. `builder(container: VBoxContainer)` (optional) adds
  custom controls after the registered entries each time the tab is shown;
  `visible_when() -> bool` hides the tab when it does not apply. Built-in tabs
  use orders 10-70.
- `DebugMode.register_action(section, label, on_pressed)` - a button.
- `DebugMode.register_toggle(section, label, getter, setter)` - `getter() -> bool`, `setter(bool)`.
- `DebugMode.register_slider(section, label, min, max, step, getter, setter)` - applied on release.
- `DebugMode.register_info(section, label, getter)` - a live line, `getter() -> String`.
- `DebugMode.unregister_section(title)`.
- Builders can use `DebugPanel.make_button`, `make_button_row`,
  `make_confirm_button` (second tap confirms), `make_label`, `make_heading`,
  and `DebugPanel.add_live_label(container, getter)` /
  `add_refresher(container, callable)` for values that change.

Toggles, sliders and info lines are re-read four times a second while shown.
Register either from your own code (e.g. in `_ready`) or with a provider
script listed in `DebugMode.PROVIDER_SCRIPTS`, whose
`static func register_debug_controls() -> void` runs the first time debug
mode turns on (that is how the built-in tabs in `ui/debug/sections/` and
`family/family_debug.gd` load, so they cost nothing for normal players).

```gdscript
## family/family_debug.gd (shortened)
static func register_debug_controls() -> void:
    DebugMode.register_section("Family", Callable(), 70)
    DebugMode.register_action("Family", "All needs full", set_all_needs.bind(100.0))
    DebugMode.register_slider("Family", "Hunger (everyone)", 0.0, 100.0, 1.0,
        average_need.bind("hunger"), func(value: float) -> void: set_need("hunger", value))
    DebugMode.register_toggle("Family", "Some switch", func() -> bool: return _on,
        func(on: bool) -> void: _on = on)
```

Built-in tabs: **Perf** (readout toggle and corner, live numbers + graph,
"Copy / log snapshot"), **Time** (pause, 1x/2x/5x/20x, step a frame),
**Economy** (full-game unlock, unlock all, free building, set level,
+/- resources, +xp), **Games** (play any mini-game ignoring locks; inside one:
score/thresholds, Win 1/2/3 stars through `finish()` with
`DebugMinigameSection.score_for_stars`, quit), **Save** (save, reload, reset,
presets, export/import JSON), **Misc** (hide game UI, hide debug UI 5 s, mute,
skip/restart onboarding, build/device info, log, turn off), **Family**
(`family/family_debug.gd`, a custom-built tab: live household summary;
ageing speed (0-300x, `DebugCheats.aging_multiplier`), friendship speed
(`DebugCheats.relationship_multiplier`) and the Pause aging setting; pick a
resident and another person; next life stage / almost at the end of the
stage; adopt or baby now; pass away (selected / everyone -> newcomer);
start over with a new random resident; meet now, full points, take the
next step (forced), wedding now; new neighbours; needs full/low/empty, per
need, everyone home. In the city it changes the live controller (moments
play); elsewhere it edits the saved household).

## Rendering and performance
Targets: phones and the single-threaded web build on the `gl_compatibility`
renderer, where draw calls (CPU) cost far more than triangles. Budgets
(draw calls include shadow passes and the 2D UI; measure with
`tools/benchmark_city.sh` or the debug Perf tab): **empty starting city
< 100 draw calls (now ~50, 16 of them 3D); full 24x24 city a few hundred
at most (now ~105-140, 80-115 of them 3D) and < 150k primitives (now
~50-65k); menu backdrop and home similar (3D: ~35 and ~10); placing one
road or building < a few ms** (now ~2 ms for the view, ~3-4 ms in all, on
a desktop CPU). The main menu takes ~75 in all, about
36 of them 2D UI.

How the city is drawn:
- **Ground**: one mesh for the whole district (`PlaceholderArt.create_ground`;
  the checkerboard is vertex colours) plus one outskirts box. Neither casts
  shadows.
- **Buildings and roads**: `TownBatch` (`core/art/town_batch.gd`, used by
  `CityView` and `MenuBackdrop`). Every look - a building id, or a road
  piece's 4-bit connection mask (`Walkways.effective_mask`) plus "has a
  mid-block zebra" - has ONE cached merged mesh, and every
  copy of it in a chunk of `CHUNK_CELLS` cells (24 = the whole current
  district) is an instance of one `MultiMeshInstance3D`. So draw calls
  scale with the number of different looks on screen, not with the number
  of buildings. `rebuild(grid, hidden_origin, mid_crossings = null)` runs on every map change
  (deferred, once per frame): it only recomputes instance transforms and
  re-uploads MultiMeshes whose instances changed - no vertex work, no
  node churn. There are no per-building nodes: picking uses CityMap's
  boxes (`pick_building`), the moved building is left out via
  `hidden_origin`, warning "!" labels are kept per building origin.
- **Parking bays and roads out of town**: `RoadExtras` (`city/road_extras.gd`),
  one MultiMesh each, laid over the road pieces from `Walkways`.
- **Merged meshes**: `MeshParts` (`core/art/mesh_parts.gd`) collects boxes,
  cylinders, spheres, prisms, capsules (low-poly: `LOW_POLY_*` /
  `SMALL_*` segment counts) and bakes them into one vertex-coloured
  `ArrayMesh` using the single shared `PlaceholderArt.get_vertex_colour_material()`.
  Buildings, road pieces, the ground, furniture, the room shell, cars,
  townsfolk and family members are all built this way.
- **Ghosts** (build mode, home decorating) are separate `create_building` /
  `create_furniture` nodes with `apply_ghost_look` (overrides the merged
  mesh's material) - a handful of draw calls, only while placing.
- **Shadows**: one directional light per scene. City: 2 PSSM splits,
  max distance 120 (4 splits doubled every caster's cost). Home: orthogonal,
  40. Menu: orthogonal, 80. `directional_shadow/size.mobile` is 2048.
  Small or flat things do not cast (`PlaceholderArt.casts_shadow`, ground,
  outskirts, island, markers, ghosts); ambient actors follow
  `ambient.json` `cast_shadows`.
- Avoid: transparent materials on anything numerous (they are sorted and
  never batched), unique materials per object, default-detail
  `SphereMesh` / `CapsuleMesh` / `CylinderMesh` (64 segments: a single
  default sphere is ~2k triangles), one node per small part.

Rules when adding art (placeholder or real models):
1. **One mesh + one shared material per object.** Bake a model's parts into
   a single mesh/surface (vertex colours or one texture atlas shared by the
   whole town); return it from `PlaceholderArt.get_building_mesh` /
   `get_road_mesh` so `TownBatch` instances it. Keep `create_building`
   returning a Node3D wrapping that mesh (ghosts and previews use it).
2. **Repeats go through MultiMesh** (TownBatch does this for anything placed
   on the grid). Decoration scattered inside a building belongs in that
   building's mesh.
3. **Low poly**: roughly < 300 triangles for decor, < 1.5k for a big
   building; rounded parts at `MeshParts` segment counts.
4. **Shadows**: only things big enough to matter cast; add a style to
   `STYLES_WITHOUT_SHADOW` for flat/small ones.
5. **Moving actors** are one merged mesh each (cars, people); prefer
   MultiMesh if crowds grow past ~50.
6. Re-run `tools/benchmark_city.sh` and compare with the numbers above
   before and after an art change.

## UI style
The look is **Paper Town**: cut-paper stickers and shop signs. Warm paper
panels, a 2 pt ink outline, 8-10 pt corners, hard offset shadows (never
blurred), tilted yellow title plates, heavy type, outlined-and-filled icons.
Yellow = the main action, mint = play a mini-game, red text = destructive.

**Points and units.** The style is designed in *points* (1 pt is about one
CSS pixel: 1/390 of a phone's short side). `UiStyle.density` converts them to
the canvas's logical units ("UI scale" below), chosen by `density_for()` from
the screen, never from the Interface size setting - that still scales
everything afterwards. Convert with `UiStyle.px()` / `pxi()` / `size()`.
Buttons are `UiStyle.touch()` tall: 44 pt, and never under 48 units.

| Screen (CSS px) | Units per point | Button height | Body text |
|---|---|---|---|
| Phone 390x844 | 1.85 | 81 units = 44 CSS px | 15 CSS px |
| iPad mini 1133x744 | 1.21 | 53 units = 44 CSS px | 15 CSS px |
| iPad Pro 1366x1024 | 1.07 | 48 units = 45 CSS px | 15 CSS px |
| Desktop 1920x1080 | 1.07 | 48 units = 46 CSS px | 15.5 CSS px |

**Where things live**
- `UiStyle` (`ui/style/ui_style.gd`): every colour, text size, gap, radius and
  the fonts. Four text sizes (SMALL 13, BODY 15, NUMBER 17, TITLE 21 pt) plus
  DISPLAY 32 for one big number.
- `ThemeBuilder` (`ui/theme/theme_builder.gd`): turns the tokens into the
  project theme. `ui/theme/main_theme.tres` is the generated copy for the
  editor (`godot --headless --path . -s tools/build_theme.gd`); when the game
  runs, `UiScale` refills the theme for the screen's density. Type variations -
  buttons: default (secondary), `AccentButton` (primary), `PlayButton`,
  `DangerButton`, `GhostButton` (icon only, no frame), `TabButton`,
  `TileButton`; labels: `HeaderLarge`, `HeaderMedium`, `Strong`,
  `SmallStrong`, `Number`, `BigNumber`, `Caption`, `Overline`; panels:
  `DialogPanel`, `ChipPanel`, `InsetPanel`. Boxes for custom drawing:
  `panel_box`, `chip_box`, `bar_box`, `outlined`, `flat`.
- `UiIcons` (`ui/style/ui_icons.gd`): the icon set, drawn from small vector
  descriptions and cached as textures. `create_rect("coins", points)`,
  `get_icon()`, `get_bubble()` (thought bubble), `get_portrait()` (faces).
  Resource and need icons are named after their id in `data/`.
- `UiKit` (`ui/style/ui_kit.gd`): ready-made labels, rows, buttons, section
  headings, progress bars.
- Bigger pieces: `PaperDialog` (dimmed, titled, scrolls when it must),
  `ConfirmDialog` (ask before something destructive), `Catalogue` + `ActionBar`
  (build and furniture menus), `ModelThumb` (a picture of the real 3D model),
  `NeedMeter`, `BottomSheet`, and for mini-games `MinigameHud` +
  `MinigameStarMeter`.
- `WorldTag` + `WorldTagLayer`: names, thought bubbles and warnings over the
  town. A tag is a Node3D with text and/or icon and a `Priority`. The layer
  draws them all in screen space; one that would cover a more important tag or
  a mini-game badge moves up a line, or waits until there is room.

**Rules for a new screen**
1. No colour, font size or pixel literals: tokens and theme variations only.
   Sizes of your own layout are named constants *in points*.
2. One `AccentButton` (or `PlayButton`) per panel; everything else is a plain
   button. Destructive = `DangerButton` behind a `ConfirmDialog` or second tap.
3. Never a letter or a word where an icon exists. New icons go in `UiIcons`,
   with the same outline; icon-only buttons need a tooltip.
4. Panels hug their content, with a widest size (see "UI scale"); wrap content
   in a scroll area with `UiKit.shadow_room()` so shadows are not cut off.
5. Body text needs a contrast of 4.5:1 (`tests/test_paper_ui.gd` checks the
   token pairs). `PLAY` and `POSITIVE` are fills, not text colours: use
   `GAIN_TEXT` for green text.
6. Prefer `StyleBoxFlat` and cached textures to many nodes with their own
   drawing: they batch into few draw calls.
7. `data/markers.json` holds the "play" accent used on 3D signs; keep it equal
   to `UiStyle.PLAY`.

**Another display font**: put a .ttf/.otf in `ui/fonts/` and set
`UiStyle.DISPLAY_FONT_PATH` to it (`BODY_FONT_PATH` for running text), then
rebuild the theme. Both are empty now: the engine's built-in font, emboldened.

## UI scale
Everything 2D is laid out in **logical units** (no touch target is under 48;
see "UI style" for how the style's points become units). The `UiScale` autoload decides how many
units the screen gets and sets `Window.content_scale_size` to a canvas of
the window's own shape, so orientation needs no special case. Fonts are
rasterised at the final size, so text stays sharp.

**How the size is computed** - all numbers live in `core/ui_scale_rules.gd`
(`UiScaleRules`, node-free, tested in `tests/test_ui_scale.gd`):
1. Shorter window side in CSS pixels = real pixels / pixel ratio. On the web
   the ratio and touch support come from the browser (inside an iframe: the
   frame's own size); natively from `DisplayServer`. Re-read on every resize.
2. `CURVE` maps that to logical units for the shorter side (piecewise
   linear, so no jumps): phones 720, iPad mini 900, iPad Pro 12.9" 1100.
3. Divided by the player's **Interface size** (`SIZE_FACTORS`, Settings; kept
   in `GameSettings`), then clamped: a unit is never under
   `MIN_CSS_PER_UNIT`, the shorter side never under `MIN_SHORT_UNITS`. Steps
   that the clamps make equal are skipped by the Settings buttons.

| Screen (CSS px) | Logical canvas |
|---|---|
| Phone 390x844 | 720x1558 |
| Small phone 667x375 | 1281x720 |
| iPad mini 1133x744 | 1371x900 |
| iPad Pro 12.9" 1366x1024 | 1467x1100 |
| Desktop 1920x1080 | 2003x1127 |

The debug panel's **Screen** tab shows all of this live, with a temporary
extra scale slider.

API: signal `changed`, `is_roomy()` (shorter side has 850+ units: tablets and
desktops), `get_logical_size()`, `get_device_class()` (a label only; never
branch layouts on it), `get_interface_size()` / `set_interface_size(index)`.

**Writing an adaptive layout**
- Never assume 1280x720. Read `get_viewport_rect().size`, use containers and
  anchors, and lay out again on the viewport's `size_changed`.
- Give every panel a widest size; only upright phones get full width.
- Panels along the bottom go in a `BottomSheet`
  (`add_panel(panel, max_width_callable)`): centred, safe-area aware.
- Boards in mini-games grow with the free space. `MinigameHud.fit_margins()`
  keeps columns near the board on ultrawides and the pause button's corner free.
- Autowrapped labels and flow containers know their height one frame late:
  measure after `await get_tree().process_frame`.
- A scroll area that may overflow uses `SCROLL_MODE_RESERVE`, so the bar does
  not cover buttons; keep Close outside it.

**Check new screens at**: 844x390, 390x844, 667x375, 1366x1024, 1024x1366,
1133x744, 1440x900, 1920x1080, 2560x1080, 960x540, and the first four at the
smallest and largest Interface size. On a desktop, fake a device with
`godot --path . --resolution 1366x1024 -- --ui-touch` (`--ui-dpr=2` treats
the window's pixels as a 2x screen).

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
- Optionally override `get_current_score() -> int` (default -1) so tools such
  as the debug panel can show the live score.
- The base adds a pause button (top-right, also Esc/back and auto-pause on
  app background) that pauses the tree; your nodes stop automatically.
- Continue/Quit: when opened via SceneRouter, returns to the previous scene
  (once - repeat taps during the fade are ignored); when run stand-alone
  (F6), a new round starts. Quit pays nothing.
- Show title, counters and progress with a `MinigameHud`
  (`minigames/common/minigame_hud.gd`): `Shape.SIGN` stands beside the board
  (landscape) or above it (portrait), `Shape.STRIP` is one row along the top.
  `add_counter(caption, widest_text)`, `add_line(text)`, `meter.set_score()`;
  `MinigameHud.outlined_label()` for score texts flying over the board.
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
| `resources.json` | Resource ids (also their icon names), names, colours, starting purse. |
| `levels.json` | Cumulative xp per level, `free_level_cap` (3). |
| `rewards.json` | Reward profiles: 3 grants (1/2/3 stars) each; keys are resource ids + `xp`. |
| `minigames.json` | Mini-game registry (id, title, description, scene, host_building, reward_profile, requires_full_game). |
| `buildings.json` | Building catalogue: id, name, category (catalogue tab), cost, build_xp, footprint `[w, d]`, unlock_level, serves `{need: amount}`, hosted_minigame, requires_road, optional buildable / removable, style, colour, height. |
| `city.json` | District size, bulldoze refund_ratio, catalogue categories (tabs), family_home_building, starting_layout for a new city. |
| `needs.json` | Needs (id - also the icon name -, name, want_text for the card, colour, decay_per_minute), seek_threshold, satisfied_value, visit timing, mood labels, care_actions (id, name, cost, restores), progression (happy xp, satisfy bonus, cooldown, daily cap), behaviour (walk speed, idle/stroll timings, bubble timing). |
| `family.json` | Residents: `household` (cap, start needs/progress), `genders` (weights, pronouns), `names`, `attraction` chances, `appearance` palettes and elder hair, `traits`, `life_stages` (minutes, ages, scale, walk speed), `relationships` (stages, points, romantic steps and their gates, interactions), `growth` (life-quality multiplier), `children` (requirements, cost, teen chance), `sleeping_places` (beds), `neighbours` (population, social places, timings), `wedding` venues, `keepsake_item`, `menu_strollers`, `legacy` (v1 save migration). |
| `home.json` | Home interior: room_size, cell_size, sell refund_ratio, comfort rules (base_serves, caps, diminishing_factor, rating_labels) and the starter_set. |
| `onboarding.json` | First-time guide steps (title, text, speaker, event + building/minigame, highlight, reward, skip_if_built), finish text, next-goal texts and `next_goal_rules.well_served_amount`. |
| `markers.json` | How play buildings stand out: `play_accent_colour`, rooftop `sign` sizes, floating badge `marker` tuning (on-screen size near/far in points, bob, roof gap, tap radius, build-mode alpha, texture size) and per-mini-game `icons` (icon name + colour). |
| `ambient.json` | Ambient cars and townsfolk: `enabled`, `cast_shadows`, spawn interval, visitor period; per kind population scaling and caps, speeds, lane offset, crossing manners (`crossing_stop_margin`, `crossing_patience_seconds`, `give_up_wait_seconds`), spacing, parking (`parked_share`, `max_parked`, `park_seconds`), styles (`parks`, `turns_round`, `pivot`) and colours; `walkways` (mid-block `crossing_reach_cells`, `crossing_cost`, `pass_offset`, `approach_distance`, `kerb_wait_max_seconds`, `max_parking_bays`). |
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

`city.gd` also feeds `get_next_goal` to the next-goal chip
(`get_people_positions()` is only used by tools now: cars and people share
the road through the zebra crossings in `Walkways`).

`family/` only uses the `CityMap` API above (notably `get_family_home`,
`get_buildings_serving`, `get_building_entrance_cell`, `find_path`, `get_walkways`,
`cell_to_world`, `get_building_door_world`, signal `map_changed`). It adds its
own node to the city scene rather than reaching into city nodes.

## Save format
One JSON object: `{"version": 2, "saved_at": <unix time>, "state": {...}}`
where `state` is `GameState.to_save_dict()` (resources, city_xp, buildings
with `cell` as `[x, y]`, family, full_game_unlocked, systems).
`family` holds the residents living at home: `{"id", "name", "surname",
"gender", "attraction": [genders], "colour": "#rrggbb", "hair_colour",
"trait", "stage", "stage_progress", "needs": {need: float}, "bonus_times":
{need: unix seconds}, "parents": [ids], "generation", "origin"}` (trait
details and pronouns are looked up from `family.json` on load). System
section `"household"`: `{"surname", "neighbours": [resident dicts],
"relationships": {"a|b": {"stage", "points", "met_at"}}, "history":
[{"kind": "memorial" | "moved_out", "id", "name", "surname", "gender",
"colour", "generation", "stage", "age", "partner_names", "parents",
"child_names", "at"}], "next_id", "play_seconds", "cooldowns": {"a|b|interaction":
play second}}`. System section `"family"`: `{"xp_day": "YYYY-MM-DD", "xp_today": int}` (daily xp cap).
**Migration v1 -> v2** (`SaveManager._migrate` -> `HouseholdMigration`):
the old fixed family (ids/names/colours/scale/trait/needs) becomes
residents - genders and attraction from `family.json` "legacy" (unknown
members: non-binary, open attraction), small members (scale below
`child_scale_below`) become children with the legacy parents, the legacy
couple is married, everyone keeps their needs and the surname is kept. The
same conversion runs defensively in `Household.from_save` for imported
old JSON without a version.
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
- `tools/benchmark_city.sh [WxH]` - prints a table of draw calls, primitives, objects, nodes, frame times (headless and xvfb software GL) and single-placement time for the city (fresh / small town / big city / end game presets, default and zoomed-out camera), main menu and home. Runner: `tools/benchmark/benchmark_runner.tscn -- <city|menu|home>:<preset> [default|far|near|ghost] [shot.png]`.
- `tools/traffic_sweep.sh [steps] [seeds] [map]` - long headless traffic
  simulations that report anything a car does that would look wrong (see
  Ambient life). Exits non-zero if there was any.
- `tools/screenshot.sh <res://scene.tscn> <out.png> [WxH] [frames]` - renders
  under xvfb with software GL. Reads your save, never writes it.

## Audio (`core/audio/`)
`AudioManager` (autoload) plays all sound. Most sounds are triggered from
`EventBus` signals inside the manager, so gameplay code rarely calls it.

- `AudioManager.play(sfx_id, pitch_scale := 1.0, volume_db := 0.0)` — one-shot effect.
- `AudioManager.play_combo(sfx_id, step)` — same sound, pitch rising with a combo step.
- `AudioManager.play_countdown_tick()` — the shared "time is running out" tick.
- `AudioManager.play_music(track_id)` — crossfades to `town` or `games`; follows the scene automatically.
- `AudioManager.set_muted(bool)` / `is_muted()` + signal `muted_changed(muted)` — the speaker
  button (saved in GameSettings `muted`); silences Music, SFX and Ambience only.
- `AudioManager.get_current_soundscape()`, `get_ambience() -> AmbiencePlayer`, `is_unlocked()`.
- Every button gets a tap sound automatically; override one with `button.set_meta(&"sfx", id)`.

Buses come from `default_bus_layout.tres` (Master, Music, SFX, Ambience, all
sending to Master). Never add buses at runtime with `AudioServer.add_bus()`
(index -1): on the web the new bus is inserted *before* Master and the browser
mixer forms a gain loop, which is silent. Ambience follows the SFX slider plus
`ambience.level_db`.

**Music** (`music_deck.gd`, `MusicDeck`) is live-sequenced: each track in
`data/audio.json` (`music.tracks`) is a recipe of chords and voices (pad, bass,
rolled chord, melody, bells, percussion pattern) played with short instrument
samples from `core/audio/music/`, pitched to the note. It plans one bar ahead,
so it never repeats exactly and never relies on long looping files (looped
samples restart late and from the wrong offset on the web).
`tools/audio/render_music_preview.gd -- <out_dir> [seconds]` renders each track
to a WAV for listening.

**Ambience** (`ambience_player.gd`, `AmbiencePlayer`, owned by AudioManager):
per-scene soundscapes (`ambience.scene_soundscapes`, `ambience.soundscapes`).
Beds (breeze, town hum that grows with city level, room tone) are played as
overlapping passes with 1.5 s crossfades; one-shots (birds, clock) are
scattered at random; in the city a car whoosh plays when cars come near the
camera's focus (moving cars only, read from the `ambient_life` group's
`get_car_positions()`), rate-limited. Mini-games have no ambience.

**Web** (`web_audio.gd`, `WebAudio`, static): a helper script in the Web
export preset's `html/head_include` captures the engine's AudioContext and
resumes it synchronously inside every tap/click/key on the page (iOS refuses
Godot's own touchstart resume), asks WebKit for a `playback` audio session
(silent-switch), falls back to a silent `<audio>` loop on older iOS, retries
after interruptions, and catches every refusal. `WebAudio.get_status()`,
`try_unlock()` and `play_test_tone()` talk to it. `tools/playtest/package_web.py`
embeds the audio worklets as blob: URLs, because a sandboxed iframe without
`allow-same-origin` cannot fetch them (every sound waits on that worklet).
`ui/audio/`: `SoundToggleButton` (speaker on the main menu and HUD),
`SoundUnlockChip` ("Tap to enable sound", shown when the browser is still
locked after a tap). The debug panel's **Sound** section (`audio_debug.gd`)
shows the browser context state, sample rate, playback type and unlock, and
can play a browser test tone or a game sound.

Sound ids, volumes, pitch variance and rate limits live in `data/audio.json`.
The WAV files in `core/audio/sfx/`, `core/audio/music/` and `core/audio/ambience/`
are generated by `godot --headless --path . -s tools/audio/generate_audio.gd [-- sfx|music|ambience]`
(then `--import`) and can be replaced by real recordings of the same name.
Run the game with `-- --audio-log` to print every sound played.
