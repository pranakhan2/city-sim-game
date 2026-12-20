## The city screen: wires the map, view, build mode and UI together.
##
## Node layout (most created here in code; CameraRig and Hud come from city.tscn):
## - [CityMap]  ("Map")       grid + rules, mirrors GameState.buildings
## - [CityView] ("World")     draws ground, buildings, roads, warnings
## - [MinigameMarkers]         floating badges over buildings that host a mini-game
## - [AmbientLife]             cosmetic cars and townsfolk
## - [BuildController]         build / bulldoze tools and the ghost preview
## - [FamilyController] ("Family") the family's characters, needs and cards
## - [BuildMenu], [BuildingInfoCard], [GamesList], [Toast]   UI layers
##
## This script itself only routes: HUD buttons, world taps (to build mode
## first, then the family - members and "Send to" - then mini-game badges,
## otherwise the building info card), the HUD's Games list (Go flies to a
## host building and opens its card, Play starts the game, Build jumps to
## placing the host), the info card's Play button (SceneRouter.start_minigame),
## its "Enter home" button on the family house (SceneRouter.go_to_home),
## its list of who is inside (each name opens the member card) and
## level-up announcements. It also keeps whatever a bottom panel is about
## (ghost, selected building, tapped member) visible above that panel by
## giving the camera a bottom inset ([member CameraRig.bottom_inset]). The family only uses public APIs (CityMap,
## CameraRig, Hud, Toast); this script keeps its cards and the building
## info card from showing at the same time.
extends Node3D

## Direction of the sun (pitch, yaw, roll in degrees): low enough for soft
## readable shadows, angled so building sides are shaded differently.
const SUN_ROTATION_DEGREES: Vector3 = Vector3(-55.0, 35.0, 0.0)

## Camera may pan this many cells beyond the district edge.
const PAN_MARGIN_CELLS: float = 2.0

## HUD button labels.
const BUILD_TEXT: String = "Build"
const BUILD_DONE_TEXT: String = "Done"
const GAMES_TEXT: String = "Games"

## The Games button wears the play accent colour (like the rooftop signs
## and badges): lighter when hovered, darker when pressed.
const GAMES_BUTTON_HOVER_LIGHTEN: float = 0.12
const GAMES_BUTTON_PRESSED_DARKEN: float = 0.15

## "Go" cycles to the next host only while the camera is still within
## this distance (world units) of the last one; otherwise it picks the
## nearest again.
const GO_CYCLE_RADIUS: float = 3.0

## Info card text.
const SERVES_PREFIX: String = "Helps with: "
const SERVES_NOTHING: String = "Makes the town look lovely."
const SERVE_ENTRY: String = "%s +%d"
const WARNING_NO_ROAD: String = "Not connected to a road - it won't open until a road touches it."
const PLAY_TEXT: String = "Play %s"
const NOTE_COMING_SOON: String = "A mini-game will open here soon."
const NOTE_FULL_GAME: String = "%s is part of the full game: one unlock opens every mini-game and city levels beyond %d."
const PLAY_LOCKED_TEXT: String = "Full game only"
const NOTE_NEEDS_ROAD: String = "Connect it to a road to play here."

## Targets the onboarding hint may point at (data/onboarding.json "highlight").
const HINT_TARGET_BUILD: String = "build_button"
const HINT_TARGET_FAMILY: String = "family_chip"

## Gap between the onboarding hint and toasts below it.
const TOAST_GAP: float = 8.0

## Context key the home interior reads (see home/home.gd).
const HOME_CONTEXT_PRESENT: String = "present_member_ids"

## Level-up announcement ("Level 3! New: Market Hall, Community Hall").
const LEVEL_UP_TEXT: String = "Level %d!"
const LEVEL_UP_UNLOCKS_TEXT: String = "Level %d! New: %s"
## Added when the level-up reaches the free version's cap, so the next
## level not coming is never a silent stall.
const LEVEL_CAP_SUFFIX: String = "\nThat's the top free level - the full game unlocks more."

@onready var _sun: DirectionalLight3D = $Sun
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _hud: Hud = $Hud

var _city_map: CityMap
var _view: CityView
var _build: BuildController
var _build_menu: BuildMenu
var _info_card: BuildingInfoCard
var _toast: Toast
var _family: FamilyController
var _build_button: Button
var _hint: OnboardingHint
var _markers: MinigameMarkers
var _ambient: AmbientLife
var _games_list: GamesList
var _games_button: Button
var _games: GamesDirectory

## Mini-game id -> the host building "Go" last flew to, so another Go
## while the camera is still there cycles to the next copy.
var _last_go_hosts: Dictionary = {}

## Building whose info card is open ({} if none).
var _info_building: Dictionary = {}

## Key in the "city" system data holding the last level announced to the
## player. Saved because most level-ups happen while a mini-game pays out,
## when the city is not open: the city announces them when it opens again.
const ANNOUNCED_LEVEL_KEY: String = "announced_level"

## Last level announced, to announce only real level-ups with their unlocks.
var _known_level: int = 1

## Bottom panel height last given to the camera, and what the open panel
## was about last frame, to react only when they change.
var _applied_inset: float = 0.0
var _attention_subject: String = ""


func _ready() -> void:
	_sun.rotation_degrees = SUN_ROTATION_DEGREES
	_create_nodes()
	_configure_camera()
	GameSettings.apply_to_camera(_camera_rig)
	_camera_rig.tapped.connect(_on_world_tapped)
	EventBus.city_level_changed.connect(_on_city_level_changed)
	_build_button = _hud.add_action_button(BUILD_TEXT, _on_build_pressed)
	_build_button.theme_type_variation = &"AccentButton"
	_games_button = _hud.add_action_button(GAMES_TEXT, _on_games_pressed)
	_style_games_button(_games_button)
	_create_onboarding_hint()
	_announce_missed_level_up()


func _create_nodes() -> void:
	_city_map = CityMap.new()
	_city_map.name = "Map"
	add_child(_city_map)

	_view = CityView.new()
	_view.name = "World"
	add_child(_view)
	_view.setup(_city_map)

	_markers = MinigameMarkers.new()
	_markers.name = "MinigameMarkers"
	add_child(_markers)
	_markers.setup(_city_map, _camera_rig)

	_toast = Toast.new()
	_toast.name = "Toast"
	add_child(_toast)

	_build_menu = BuildMenu.new()
	_build_menu.name = "BuildMenu"
	add_child(_build_menu)
	_build_menu.setup(_city_map)

	_info_card = BuildingInfoCard.new()
	_info_card.name = "BuildingInfoCard"
	add_child(_info_card)
	_info_card.play_pressed.connect(_on_play_pressed)
	_info_card.home_pressed.connect(_on_enter_home_pressed)
	_info_card.visitor_pressed.connect(_on_visitor_pressed)
	_info_card.closed.connect(func() -> void: _info_building = {})
	_city_map.map_changed.connect(_on_map_changed)

	_family = FamilyController.new()
	_family.name = "Family"
	add_child(_family)
	_family.setup(_city_map, _camera_rig, _hud, _toast)
	_family.card_opened.connect(_info_card.close)
	_family.visitors_changed.connect(_on_visitors_changed)

	_ambient = AmbientLife.new()
	_ambient.name = "AmbientLife"
	add_child(_ambient)
	_ambient.setup(_city_map, _family_positions)

	_games = GamesDirectory.new(_city_map)
	_games_list = GamesList.new()
	_games_list.name = "GamesList"
	add_child(_games_list)
	_games_list.go_pressed.connect(_on_games_go_pressed)
	_games_list.action_pressed.connect(_on_games_action_pressed)
	EventBus.resources_changed.connect(_refresh_games_list.unbind(1))
	EventBus.city_level_changed.connect(_refresh_games_list.unbind(1))
	EventBus.full_game_unlock_changed.connect(_refresh_games_list.unbind(1))

	# Added last so it sees pointer input before the CameraRig (unhandled
	# input runs from the last node backwards) and can claim ghost drags.
	_build = BuildController.new()
	_build.name = "BuildController"
	add_child(_build)
	_build.setup(_city_map, _camera_rig, _build_menu, _toast)
	_build.mode_changed.connect(_on_build_mode_changed)
	_build.moving_building_changed.connect(_view.set_hidden_origin)
	_build.moving_building_changed.connect(_markers.set_hidden_origin)


## The first-time guide's bubble (then the next-goal chip), pointing at the
## Build button and the family's happiness heart when a step asks.
func _create_onboarding_hint() -> void:
	_hint = OnboardingHint.new()
	_hint.name = "OnboardingHint"
	add_child(_hint)
	_hint.setup(_hud)
	_hint.register_target(HINT_TARGET_BUILD, _build_button)
	_hint.register_target(HINT_TARGET_FAMILY, _family.get_happiness_chip())
	_hint.enable_next_goals(_city_map)


func _configure_camera() -> void:
	var half_extent: Vector2 = (Vector2(_city_map.get_district_size()) / 2.0 + Vector2.ONE * PAN_MARGIN_CELLS) * PlaceholderArt.CELL_SIZE
	_camera_rig.pan_limit = half_extent
	var home: Dictionary = _city_map.get_family_home()
	if not home.is_empty():
		_camera_rig.focus_on(_city_map.get_building_world_centre(home), true)


# --- Taps and the info card --------------------------------------------------------

func _on_world_tapped(screen_position: Vector2) -> void:
	_games_list.close()
	if _build.handle_tap(screen_position):
		return
	if _family.handle_tap(screen_position):
		return
	_family.close_cards()
	# A badge floats above its building, so a tap on it means that building.
	var building: Dictionary = _markers.pick(screen_position)
	if building.is_empty():
		var camera: Camera3D = _camera_rig.get_camera()
		building = _city_map.pick_building(
			camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))
	if building.is_empty():
		_info_card.close()
		return
	_show_info_card(building)


func _show_info_card(building: Dictionary) -> void:
	_info_building = building
	var definition: Dictionary = _city_map.get_definition(building)
	var connected: bool = _city_map.is_connected_to_road(building)
	var play_text: String = ""
	var play_enabled: bool = false
	var note: String = ""
	var minigame_id: String = String(definition.get("hosted_minigame", ""))
	if not minigame_id.is_empty():
		var minigame: Dictionary = GameData.get_minigame(minigame_id)
		if minigame.is_empty():
			note = NOTE_COMING_SOON
		else:
			var title: String = String(minigame.get("title", minigame_id))
			play_text = PLAY_TEXT % title
			var locked: bool = bool(minigame.get("requires_full_game", false)) and not GameState.full_game_unlocked
			play_enabled = connected and not locked
			if locked:
				# Say plainly why it can't be played so it never looks broken.
				play_text = PLAY_LOCKED_TEXT
				note = NOTE_FULL_GAME % [title, GameData.get_free_level_cap()]
			elif not connected:
				note = NOTE_NEEDS_ROAD
	var details: String = _describe_serves(_city_map.get_serves(building))
	_info_card.show_info(
		String(definition.get("name", building["id"])),
		details,
		"" if connected else WARNING_NO_ROAD,
		note, play_text, play_enabled)
	_info_card.set_home_button_visible(_is_family_home(building))
	_info_card.set_visitors(_family.get_visitors(building))


## "Helps with: Hunger +40, Social +15" (needs in data order).
static func _describe_serves(serves: Dictionary) -> String:
	if serves.is_empty():
		return SERVES_NOTHING
	var parts: PackedStringArray = []
	for need: Variant in serves:
		parts.append(SERVE_ENTRY % [String(need).capitalize(), int(serves[need])])
	return SERVES_PREFIX + ", ".join(parts)


## Keeps an open info card's "Inside now" line current.
func _on_visitors_changed() -> void:
	if not _info_building.is_empty() and _info_card.visible:
		_show_info_card(_info_building)


## Keeps an open info card truthful when the map changes under it: a
## removed or moved building closes it (its Play button must not launch a
## game from a building that is gone); anything else refreshes it (a new
## road may have connected it).
func _on_map_changed() -> void:
	_refresh_games_list()
	if _info_building.is_empty() or not _info_card.visible:
		return
	if _city_map.get_building_at(_info_building["cell"]) != _info_building:
		_info_card.close()
	else:
		_show_info_card(_info_building)


func _is_family_home(building: Dictionary) -> bool:
	var home: Dictionary = _city_map.get_family_home()
	return not home.is_empty() and home["id"] == building.get("id") and home["cell"] == building.get("cell")


## Opens the home interior; the members at home now appear inside.
func _on_enter_home_pressed() -> void:
	var present: PackedStringArray = _family.get_member_ids_at_home()
	_family.save_now()
	SaveManager.save_game()
	SceneRouter.go_to_home({HOME_CONTEXT_PRESENT: present})


func _on_visitor_pressed(member_id: String) -> void:
	_info_card.close()
	_family.open_member_card(member_id)


func _on_play_pressed() -> void:
	if _info_building.is_empty():
		return
	var minigame_id: String = String(_city_map.get_definition(_info_building).get("hosted_minigame", ""))
	SaveManager.save_game()
	if SceneRouter.start_minigame(minigame_id):
		_info_card.close()


# --- Games list ----------------------------------------------------------------------

## Opens (or closes) the list of every mini-game and where to play it.
func _on_games_pressed() -> void:
	if _games_list.visible:
		_games_list.close()
		return
	if _build.is_active():
		_build.close()
	_info_card.close()
	_family.close_cards()
	_games_list.show_entries(_games.get_entries())


## Keeps an open list current (money, level, unlock and map changes).
func _refresh_games_list() -> void:
	if _games_list.visible:
		_games_list.show_entries(_games.get_entries())


## Flies to a building hosting [param minigame_id] and opens its card:
## the nearest to the view first; pressing Go again while still looking at
## the one it flew to moves on to the next.
func _on_games_go_pressed(minigame_id: String) -> void:
	var current: Dictionary = _last_go_hosts.get(minigame_id, {})
	if not current.is_empty() and _city_map.get_building_world_centre(current).distance_to(_camera_rig.position) > GO_CYCLE_RADIUS:
		current = {}
	var host: Dictionary = _games.next_host(minigame_id, _camera_rig.position, current)
	if host.is_empty():
		return
	_last_go_hosts[minigame_id] = host
	_games_list.close()
	_camera_rig.focus_on(_city_map.get_building_world_centre(host))
	_show_info_card(host)


## Play starts the game; Build starts placing its host building.
func _on_games_action_pressed(minigame_id: String) -> void:
	if _games.can_play(minigame_id):
		SaveManager.save_game()
		if SceneRouter.start_minigame(minigame_id):
			_games_list.close()
		return
	var host_id: String = String(GameData.get_minigame(minigame_id).get("host_building", ""))
	if _city_map.is_unlocked(host_id) and Economy.can_afford(_city_map.get_cost(host_id)):
		_games_list.close()
		_build.begin_placement(host_id)


## Gives the Games button the play accent colour.
func _style_games_button(button: Button) -> void:
	var accent: Color = PlaceholderArt.get_play_accent_colour()
	var tints: Dictionary = {
		"normal": accent,
		"hover": accent.lightened(GAMES_BUTTON_HOVER_LIGHTEN),
		"pressed": accent.darkened(GAMES_BUTTON_PRESSED_DARKEN),
	}
	for state: String in tints:
		var base: StyleBox = button.get_theme_stylebox(state)
		if base is StyleBoxFlat:
			var style: StyleBoxFlat = base.duplicate()
			style.bg_color = tints[state]
			button.add_theme_stylebox_override(state, style)


## Where the family members stand (cars give way to them).
func _family_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for member: FamilyMember in _family.get_members():
		var actor: MemberActor = _family.get_actor(member.id)
		if actor != null and actor.get_visited_building().is_empty():
			positions.append(actor.global_position)
	return positions


# --- Build mode --------------------------------------------------------------------

func _on_build_pressed() -> void:
	if _build.is_active():
		_build.close()
	else:
		_build.open_catalogue()


func _on_build_mode_changed(active: bool) -> void:
	_build_button.text = BUILD_DONE_TEXT if active else BUILD_TEXT
	_family.set_build_mode(active)
	_markers.set_build_mode(active)
	if active:
		_info_card.close()
		_games_list.close()


# --- Keeping things visible above bottom panels ------------------------------------

func _process(_delta: float) -> void:
	var inset: float = maxf(maxf(_build_menu.get_covered_height(), _info_card.get_covered_height()), _family.get_covered_height())
	var subject: String = _current_attention_subject()
	# The HUD (and a full-width guide bubble) covers the top; centre things
	# in the space between it and the panel.
	_camera_rig.top_inset = maxf(_hud.get_bottom_edge(), _hint.get_top_inset())
	_camera_rig.left_inset = _hint.get_left_inset()
	_games_list.set_top(_hud.get_bottom_edge())
	_toast.set_top_offset(_hint.get_bottom_edge() + TOAST_GAP)
	_hint.set_available_bottom(get_viewport().get_visible_rect().size.y - inset if inset > 0.0 else INF)
	var inset_changed: bool = not is_equal_approx(inset, _applied_inset)
	if inset_changed:
		_applied_inset = inset
		_camera_rig.bottom_inset = inset
	# Only nudge the camera when a panel opens/resizes or starts being about
	# something else - never while the player pans or drags the ghost about.
	if not subject.is_empty() and (inset_changed or subject != _attention_subject):
		_camera_rig.keep_in_view(_current_attention_point(), _camera_rig.top_inset)
	_attention_subject = subject


## A key naming what the open bottom panel is about ("" if nothing), so a
## change of subject can be told from the subject merely moving.
func _current_attention_subject() -> String:
	if _build.is_active():
		var build_subject: String = _build.get_focus_subject()
		return "build_" + build_subject if not build_subject.is_empty() else ""
	if not _info_building.is_empty() and _info_card.visible:
		return "building_" + str(_info_building["cell"])
	var member_id: String = _family.get_card_member_id()
	return "member_" + member_id if not member_id.is_empty() else ""


## The world point for [method _current_attention_subject] (INF if none).
func _current_attention_point() -> Vector3:
	if _build.is_active():
		return _build.get_focus_point()
	if not _info_building.is_empty() and _info_card.visible:
		return _city_map.get_building_world_centre(_info_building)
	return _family.get_focus_point()


# --- Progress ----------------------------------------------------------------------

## Announces a level reached since the city was last open (e.g. from a
## mini-game's rewards). Saves without an announcement count as seen.
func _announce_missed_level_up() -> void:
	var saved: Dictionary = GameState.get_system_data(CityMap.SYSTEM_KEY)
	_known_level = int(saved.get(ANNOUNCED_LEVEL_KEY, GameState.city_level))
	_on_city_level_changed(GameState.city_level)


func _on_city_level_changed(level: int) -> void:
	if level <= _known_level:
		_known_level = level
		_remember_announced_level()
		return
	var names: PackedStringArray = []
	for definition: Dictionary in GameData.get_buildings():
		var unlock_level: int = int(definition.get("unlock_level", 1))
		if unlock_level > _known_level and unlock_level <= level and bool(definition.get("buildable", true)):
			names.append(String(definition.get("name", "")))
	_known_level = level
	var message: String = LEVEL_UP_UNLOCKS_TEXT % [level, ", ".join(names)] if not names.is_empty() else LEVEL_UP_TEXT % level
	if GameState.is_at_free_level_cap():
		message += LEVEL_CAP_SUFFIX
	_toast.show_message(message)
	_remember_announced_level()


func _remember_announced_level() -> void:
	var saved: Dictionary = GameState.get_system_data(CityMap.SYSTEM_KEY)
	if int(saved.get(ANNOUNCED_LEVEL_KEY, -1)) == _known_level:
		return
	saved[ANNOUNCED_LEVEL_KEY] = _known_level
	GameState.set_system_data(CityMap.SYSTEM_KEY, saved)
