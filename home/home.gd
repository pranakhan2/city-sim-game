## The home interior screen: the family house seen from inside, where the
## player buys and arranges furniture that makes the house better at
## restoring the family's needs.
##
## Opened from the family house's info card in the city
## ([method SceneRouter.go_to_home]); "Back to city" returns with
## [method SceneRouter.go_to_city]. City state and the family's needs are
## saved before leaving the city and are only read here (plus care
## actions, which write the family back through GameState), so the round
## trip keeps everything. Needs do not fall indoors, like in mini-games;
## residents do keep growing older here ([HouseholdLife], unless Settings
## > Pause aging), but nobody passes away indoors - farewells happen in
## the city.
##
## Node layout (built here; CameraRig and Hud come from home.tscn):
## - [HomeRoomView] ("Room")       room shell, furniture, members at home
## - [HomeDecorator]                catalogue, placement ghost, select/move/sell
## - [FurnitureMenu], [ComfortPanel], [MemberCard], [Toast]   UI
## Rules live in [HomeLayout] / [HomeComfort]; data access in [HomeStore].
##
## Scene context ([member SceneRouter.scene_context]):
## "present_member_ids" (PackedStringArray) - who was at home in the city.
## Missing (scene run on its own) means everyone is home.
class_name HomeScene
extends Node3D

## Context key with the ids of members at home.
const CONTEXT_PRESENT: String = "present_member_ids"

## Sun direction (pitch, yaw, roll in degrees), soft and from the open side.
const SUN_ROTATION_DEGREES: Vector3 = Vector3(-60.0, 40.0, 0.0)

## Starting camera distance: a landscape screen has less height for the
## room (the comfort summary sits beside it), so it starts closer.
const LANDSCAPE_START_DISTANCE: float = 10.0
const PORTRAIT_START_DISTANCE: float = 11.5

## In landscape the summary only covers the top-left, where the far wall
## is, so the room shifts right by this share of its width - enough to
## clear it without viewing the room from far off to the side.
const LANDSCAPE_SUMMARY_SHIFT: float = 0.5

## The camera may pan this many cells past the room edge.
const PAN_MARGIN_CELLS: float = 1.0

## Button labels.
const BACK_TEXT: String = "Back to city"
const DECORATE_TEXT: String = "Decorate"

## The Decorate button floats at the bottom right (thumb reach on phones,
## and the HUD row stays short enough for portrait): gap from the edges,
## size, and its layer (with the HUD).
const DECORATE_BUTTON_MARGIN: int = 16
const DECORATE_BUTTON_SIZE: Vector2 = Vector2(220, 80)
const DECORATE_BUTTON_LAYER: int = 10

## Gap between the onboarding hint and toasts below it.
const TOAST_GAP: float = 8.0

## Member card texts.
const CARD_TITLE: String = "%s %s"
const CARD_TRAIT: String = "%s: %s"
const ACTIVITY_NEAR: String = "Relaxing by the %s at home"
const ACTIVITY_HOME: String = "Pottering about at home"
const CARE_OK: String = "%s enjoyed a %s"
const CARE_TOO_DEAR: String = "Not enough supplies - play a mini-game to earn more"
const NOBODY_HOME: String = "Nobody is home right now - they're out in town."
const GREW_UP_TOAST: String = "{name} is a %s now!"

## Seconds between writing the household's ages to GameState.
const SAVE_INTERVAL_SECONDS: float = 15.0

@onready var _sun: DirectionalLight3D = $Sun
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _hud: Hud = $Hud

var _layout: HomeLayout
var _comfort: HomeComfort
var _logic: NeedsLogic
var _family_table: Dictionary = {}
var _view: HomeRoomView
var _decorator: HomeDecorator
var _menu: FurnitureMenu
var _comfort_panel: ComfortPanel
var _card: MemberCard
var _toast: Toast
var _hint: OnboardingHint
var _decorate_button: Button

## The household (care and ageing write it back), and who is at home.
var _life: HouseholdLife
var _members: Array[Resident] = []
var _save_timer: float = 0.0
var _present_ids: PackedStringArray = []
## Member id -> furniture record they stand by ({} if none).
var _member_spots: Dictionary = {}
## Member whose card is open ("").
var _card_member_id: String = ""
## Comfort change being previewed (need -> points).
var _preview_delta: Dictionary = {}

## Bottom panel height last given to the camera and what it was about.
var _applied_inset: float = 0.0
var _attention_subject: String = ""


func _enter_tree() -> void:
	# Before the CameraRig's own _ready reads its start distance.
	var screen: Vector2 = get_viewport().get_visible_rect().size
	($CameraRig as CameraRig).start_distance = LANDSCAPE_START_DISTANCE if screen.x > screen.y else PORTRAIT_START_DISTANCE


func _ready() -> void:
	_sun.rotation_degrees = SUN_ROTATION_DEGREES
	_logic = NeedsLogic.from_game_data()
	_family_table = GameData.get_table(Resident.FAMILY_TABLE)
	_comfort = HomeStore.create_comfort()
	_load_layout()
	_load_members()
	_create_nodes()
	_configure_camera()
	_camera_rig.tapped.connect(_on_world_tapped)
	EventBus.game_loaded.connect(_on_game_loaded)
	_hud.add_action_button(BACK_TEXT, _on_back_pressed)
	_decorate_button = _create_decorate_button()
	_place_members()
	_refresh_comfort()
	if _present_ids.is_empty() and not _members.is_empty():
		_toast.show_message(NOBODY_HOME)
	_create_onboarding_hint()
	# Last, so the guide's "visit our home" step finishes with the room ready.
	EventBus.home_entered.emit()


## The first-time guide's bubble, kept below the comfort summary.
func _create_onboarding_hint() -> void:
	_hint = OnboardingHint.new()
	add_child(_hint)
	_hint.setup(_hud, func() -> float: return _comfort_panel.get_covered_rect().end.y)


func _load_layout() -> void:
	_layout = HomeStore.load_layout()
	if GameState.get_system_data(HomeStore.SYSTEM_KEY).is_empty():
		# First visit (new game or a save from before homes existed): keep
		# the starter set so the city and the room agree from now on.
		HomeStore.save_layout(_layout)


func _load_members() -> void:
	_life = HouseholdLife.new(Household.from_game_state(_logic), _logic, _family_table, HomeStore.get_comfort_labels())
	_members = _life.household.members
	var context: Dictionary = SceneRouter.scene_context
	_present_ids.clear()
	if context.has(CONTEXT_PRESENT):
		_present_ids = PackedStringArray(context[CONTEXT_PRESENT])
	else:
		for member: Resident in _members:
			_present_ids.append(member.id)


func _create_nodes() -> void:
	_view = HomeRoomView.new()
	_view.name = "Room"
	add_child(_view)
	_view.setup(_layout, HomeStore.get_cell_size())

	_toast = Toast.new()
	add_child(_toast)

	var need_names: Dictionary = {}
	var need_rows: Array[Dictionary] = []
	for need: String in _logic.get_need_ids():
		need_names[need] = _logic.get_need_name(need)
		need_rows.append({"id": need, "name": _logic.get_need_name(need), "colour": _logic.get_need_colour(need)})

	_comfort_panel = ComfortPanel.new()
	add_child(_comfort_panel)
	_comfort_panel.set_need_rows(need_rows)

	_menu = FurnitureMenu.new()
	add_child(_menu)
	_menu.setup(need_names)

	_card = MemberCard.new()
	add_child(_card)
	_card.set_need_rows(need_rows)
	_card.set_care_actions(_logic.get_care_actions())
	_card.set_city_actions_visible(false)
	_card.care_pressed.connect(_care)
	_card.closed.connect(func() -> void: _card_member_id = "")

	# Added after the CameraRig so it sees pointer input first and can
	# claim drags on the ghost.
	_decorator = HomeDecorator.new()
	_decorator.name = "Decorator"
	add_child(_decorator)
	_decorator.setup(_layout, _view, _camera_rig, _menu, _toast, _comfort)
	_decorator.layout_changed.connect(_on_layout_changed)
	_decorator.preview_changed.connect(_on_preview_changed)
	_decorator.mode_changed.connect(_on_decorate_mode_changed)


func _configure_camera() -> void:
	GameSettings.apply_to_camera(_camera_rig)
	# A fixed, pleasant angle from the open south-east corner: the walls
	# stay behind the furniture, so rotation is off; pan and zoom remain.
	_camera_rig.rotate_enabled = false
	_camera_rig.pan_limit = _view.get_half_extent() + Vector2.ONE * PAN_MARGIN_CELLS * _view.get_cell_size()
	_camera_rig.focus_on(Vector3.ZERO, true)


# --- Taps ----------------------------------------------------------------------------

func _on_world_tapped(screen_position: Vector2) -> void:
	if _decorator.handle_tap(screen_position):
		return
	var member_id: String = _view.pick_member(_camera_rig.get_camera(), screen_position)
	if not member_id.is_empty():
		_decorator.close()
		_open_member_card(member_id)
		return
	_card.close()
	_decorator.select_at(screen_position)


func _create_decorate_button() -> Button:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = DECORATE_BUTTON_LAYER
	add_child(layer)
	var corner: MarginContainer = MarginContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	corner.add_theme_constant_override("margin_right", DECORATE_BUTTON_MARGIN + roundi(float(insets["right"])))
	corner.add_theme_constant_override("margin_bottom", DECORATE_BUTTON_MARGIN + roundi(float(insets["bottom"])))
	layer.add_child(corner)
	var button: Button = Button.new()
	button.text = DECORATE_TEXT
	button.custom_minimum_size = DECORATE_BUTTON_SIZE
	button.theme_type_variation = &"AccentButton"
	button.pressed.connect(_on_decorate_pressed)
	corner.add_child(button)
	return button


func _on_decorate_pressed() -> void:
	_card.close()
	_decorator.open_catalogue()


func _on_decorate_mode_changed(active: bool) -> void:
	if active:
		_card.close()


func _on_back_pressed() -> void:
	_decorator.close()
	_save_household()
	SaveManager.save_game()
	SceneRouter.go_to_city()


func _on_game_loaded() -> void:
	# State replaced (e.g. a reset from elsewhere): the old room is stale.
	SceneRouter.go_to_city()


# --- Comfort ---------------------------------------------------------------------------

func _on_layout_changed() -> void:
	_place_members()
	_refresh_comfort()


func _on_preview_changed(delta: Dictionary) -> void:
	_preview_delta = delta
	_refresh_comfort()


func _refresh_comfort() -> void:
	var ids: Array[String] = _layout.get_item_ids()
	var ratings: Dictionary = {}
	for need: String in _logic.get_need_ids():
		var amount: int = _comfort.compute_need(ids, need)
		var rating: float = _comfort.get_rating(need, amount)
		ratings[need] = {"amount": amount, "rating": rating, "label": _comfort.get_rating_label(rating)}
	_comfort_panel.show_comfort(ratings, _preview_delta)


# --- Members -------------------------------------------------------------------------

## Stands each member who is home next to the furniture that best helps
## their lowest need (no pathfinding indoors - they are simply there).
func _place_members() -> void:
	var entries: Array[Dictionary] = []
	var taken: Array[Vector2i] = []
	_member_spots.clear()
	for member: Resident in _members:
		if not _present_ids.has(member.id):
			continue
		var item: Dictionary = _best_item_for(_logic.lowest_need(member.needs))
		var cell: Vector2i = HomeLayout.NO_CELL
		if not item.is_empty():
			cell = _layout.find_spot_near(item, taken)
		if cell == HomeLayout.NO_CELL:
			item = {}
			cell = _layout.find_free_cell(taken)
		if cell == HomeLayout.NO_CELL:
			continue
		taken.append(cell)
		_member_spots[member.id] = item
		var facing: Vector3 = Vector3.BACK
		if not item.is_empty():
			facing = _view.get_item_world_centre(item) - _view.cell_to_world(cell)
		entries.append({"member": member, "cell": cell, "facing": facing,
			"scale": _life.stages.get_scale(member.stage), "hair": _life.stages.get_display_hair(member)})
	_view.show_members(entries)


## The placed item boosting [param need] the most ({} if none does).
func _best_item_for(need: String) -> Dictionary:
	var best: Dictionary = {}
	var best_boost: float = 0.0
	for item: Dictionary in _layout.get_items():
		var boost: float = _comfort.get_boost(item["id"], need)
		if boost > best_boost:
			best_boost = boost
			best = item
	return best


func _open_member_card(member_id: String) -> void:
	var member: Resident = _get_member(member_id)
	if member == null:
		return
	_card_member_id = member_id
	_card.show_member(
		CARD_TITLE % [member.first_name, member.surname],
		CARD_TRAIT % [member.trait_name, member.trait_description],
		member.colour)
	_card.set_city_actions_visible(false)
	_refresh_card()


func _refresh_card() -> void:
	var member: Resident = _get_member(_card_member_id)
	if member == null:
		return
	var presenter: HouseholdPresenter = HouseholdPresenter.new(_life, _logic)
	_card.set_life(presenter.life_line(member), member.stage_progress)
	_card.set_life_details(presenter.life_details(member), false, false, false)
	var spot: Dictionary = _member_spots.get(member.id, {})
	var activity: String = ACTIVITY_HOME
	if not spot.is_empty():
		activity = ACTIVITY_NEAR % String(HomeStore.get_definition(spot["id"]).get("name", spot["id"]))
	_card.update_status(_logic.member_mood(member.needs), activity, member.needs, _logic.seek_threshold)


## A care action bought from the member card (same rules as in the city:
## costs supplies, restores needs, never gives xp).
func _care(action_id: String) -> void:
	var member: Resident = _get_member(_card_member_id)
	var action: Dictionary = _logic.get_care_action(action_id)
	if member == null or action.is_empty():
		return
	if not Economy.spend(action.get("cost", {})):
		_toast.show_message(CARE_TOO_DEAR)
		return
	_logic.restore(member.needs, action.get("restores", {}))
	AudioManager.play("need_restored")
	_save_household()
	_toast.show_message(CARE_OK % [member.first_name, String(action.get("name", action_id))])
	_refresh_card()


func _get_member(member_id: String) -> Resident:
	return _life.household.get_member(member_id)


## Writes the household (needs, ages) back to GameState.
func _save_household() -> void:
	_save_timer = 0.0
	_life.household.save_to_game_state()


## Residents grow older indoors too, but never reach the end of their
## life here (allow_passing false): a grown-up moment refreshes the room.
func _age_household(delta: float) -> void:
	var rate: float = 0.0 if GameSettings.is_aging_paused() else DebugCheats.aging_speed()
	var grew_up: bool = false
	for event: Dictionary in _life.advance_time(delta, rate, false):
		if String(event.get("type", "")) == HouseholdLife.EVENT_GREW_UP:
			var member: Resident = _get_member(String(event["resident_id"]))
			if member != null:
				grew_up = true
				_toast.show_message(member.fill_text(GREW_UP_TOAST % _life.stages.get_stage_name(member.stage).to_lower()))
	if grew_up:
		AudioManager.play("need_restored")
		_place_members()
		_save_household()
	_save_timer += delta
	if _save_timer >= SAVE_INTERVAL_SECONDS:
		_save_household()


func _exit_tree() -> void:
	if _life != null:
		_save_household()


# --- Keeping things visible above bottom panels ----------------------------------------

func _process(delta: float) -> void:
	_age_household(delta)
	_comfort_panel.set_top(_hud.get_bottom_edge())
	_frame_room_beside_panels()
	_toast.set_area(_camera_rig.top_inset + TOAST_GAP, _hint.get_right_edge())
	var inset: float = maxf(_menu.get_covered_height(), _card.get_covered_height())
	_hint.set_available_bottom(get_viewport().get_visible_rect().size.y - inset if inset > 0.0 else INF)
	# The floating Decorate button gives way to any bottom panel.
	_decorate_button.visible = inset <= 0.0 and not _decorator.is_active()
	var subject: String = ""
	var point: Vector3 = Vector3.INF
	if _decorator.is_active():
		point = _decorator.get_focus_point()
		subject = "decor" if point != Vector3.INF else ""
	elif _card.visible and not _card_member_id.is_empty():
		point = _view.get_member_position(_card_member_id)
		subject = "member_" + _card_member_id
	var inset_changed: bool = not is_equal_approx(inset, _applied_inset)
	if inset_changed:
		_applied_inset = inset
		_camera_rig.bottom_inset = inset
	if not subject.is_empty() and (inset_changed or subject != _attention_subject):
		_camera_rig.keep_in_view(point, _hud.get_bottom_edge())
	_attention_subject = subject


## The comfort summary sits beside the room in landscape and above it in
## portrait; the camera centres the room in the space that is left.
func _frame_room_beside_panels() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var summary: Rect2 = _comfort_panel.get_covered_rect()
	if screen.x > screen.y:
		_camera_rig.left_inset = summary.end.x * LANDSCAPE_SUMMARY_SHIFT
		_camera_rig.top_inset = _hud.get_bottom_edge()
	else:
		_camera_rig.left_inset = 0.0
		_camera_rig.top_inset = maxf(summary.end.y, _hint.get_top_inset())
