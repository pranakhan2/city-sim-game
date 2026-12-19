## The family system in the city scene: owns the members' data, their
## walking characters ([MemberActor]) and the family UI (member card,
## family panel, HUD happiness indicator).
##
## Added by city.gd with [method setup]; talks to the city only through
## [CityMap], [CameraRig] (taps are routed in by city.gd via
## [method handle_tap]) and the [Hud] / [Toast] public APIs.
##
## Each frame while the city is open it decays every member's needs
## ([NeedsLogic]), emits [signal EventBus.need_changed] when a value moves
## by a whole point, and turns happiness into city xp (capped per day,
## see data/needs.json "progression"). Nothing decays while the city scene
## is not open (mini-games, menus, game closed) because this node only
## exists in the city.
##
## Saving: members are written to [code]GameState.family[/code] every few
## seconds, after care / visits, and when the scene closes, so a mini-game
## round trip keeps needs exactly. Positions are NOT saved: when the city
## scene opens (first time, after a mini-game or a reload) everyone starts
## at home. The daily xp tally lives in GameState system data "family".
class_name FamilyController
extends Node3D

## The member card or family panel opened (the city closes its own cards).
signal card_opened

## Someone went into or came out of a building (refresh "who is inside").
signal visitors_changed

## Saved section key in GameState system data.
const SYSTEM_KEY: String = "family"

## Seconds between writing members to GameState (each write autosaves).
const FLUSH_INTERVAL_SECONDS: float = 15.0

## Seconds between UI refreshes (card bars, HUD happiness chip).
const UI_REFRESH_SECONDS: float = 0.25

## Tap targets: smallest radius in pixels (touch friendly), and how much
## of the character's on-screen height counts as the radius.
const MIN_PICK_RADIUS_PIXELS: float = 40.0
const PICK_RADIUS_HEIGHT_RATIO: float = 0.8

## Player-facing texts.
const PANEL_TITLE: String = "The %s family"
const PANEL_SUMMARY: String = "Happiness %d%%  -  %s"
const CARD_TITLE: String = "%s %s"
const CARD_TRAIT: String = "%s: %s"
const SEND_PROMPT: String = "Tap a building for %s to visit."
const SEND_OK: String = "%s is off to %s"
const FOLLOW_HINT: String = "Following %s - drag the map to stop"
const CARE_OK: String = "%s enjoyed a %s"
const CARE_TOO_DEAR: String = "Not enough supplies - play a mini-game to earn more"
const BONUS_TEXT: String = "%s feels great! +%d xp"
const NO_SUCH_MEMBER: String = "Nobody by that name lives here"

var _logic: NeedsLogic
var _family_table: Dictionary = {}
var _city_map: CityMap
var _camera_rig: CameraRig
var _toast: Toast
var _happiness_chip: HappinessChip
var _card: MemberCard
var _panel: FamilyPanel

var _members: Array[FamilyMember] = []
## Member id -> MemberActor.
var _actors: Dictionary = {}

## Member being shown on the card ("" if none).
var _card_member_id: String = ""
## Member waiting for the player to tap a building ("" if none).
var _send_member_id: String = ""
## Member the camera follows ("" if none).
var _follow_member_id: String = ""
## Where the current touch started (to tell a deliberate drag from a tap).
var _press_position: Vector2 = Vector2.ZERO
var _build_mode: bool = false

## "member_id/need" -> last whole value announced on EventBus.need_changed.
var _announced: Dictionary = {}
var _flush_timer: float = 0.0
var _ui_timer: float = 0.0


## Wires the family into the city. Call once, before adding to the tree
## is fine or after; creates the UI and characters.
func setup(city_map: CityMap, camera_rig: CameraRig, hud: Hud, toast: Toast) -> void:
	_city_map = city_map
	_camera_rig = camera_rig
	_toast = toast
	_logic = NeedsLogic.from_game_data()
	_family_table = GameData.get_table(FamilyMember.FAMILY_TABLE)
	_happiness_chip = HappinessChip.new()
	_happiness_chip.pressed.connect(_on_happiness_chip_pressed)
	hud.add_status_control(_happiness_chip)
	_create_ui()
	_load_members()
	_spawn_actors()
	_refresh_ui()


func _ready() -> void:
	EventBus.game_loaded.connect(_on_game_loaded)


func _exit_tree() -> void:
	# The city scene is closing (mini-game, menu, quit): keep needs exact.
	_save_members()


func _process(delta: float) -> void:
	for member: FamilyMember in _members:
		_logic.decay(member.needs, delta, member.decay_multipliers)
	_announce_need_changes()
	var happy_xp: int = _logic.tick_happy_xp(delta, get_happiness())
	if happy_xp > 0:
		_grant_family_xp(happy_xp)
	_follow_camera()
	_flush_timer += delta
	if _flush_timer >= FLUSH_INTERVAL_SECONDS:
		_save_members()
	_ui_timer += delta
	if _ui_timer >= UI_REFRESH_SECONDS:
		_ui_timer = 0.0
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	# Only watches (never consumes) touches: a real drag stops following.
	if event is InputEventScreenTouch and event.pressed:
		_press_position = event.position
	elif event is InputEventScreenDrag and not _follow_member_id.is_empty():
		if event.position.distance_to(_press_position) > CameraRig.TAP_MAX_MOVEMENT:
			_set_follow("")


# --- Public API ----------------------------------------------------------------------

## Handles a world tap (city.gd calls this after build mode). Returns true
## if the family used it: choosing a building for "Send to", or tapping a
## member (opens their card). Members inside a building are not tap
## targets: a tap there opens the building's card, which lists them.
func handle_tap(screen_position: Vector2) -> bool:
	if _build_mode:
		return false
	if not _send_member_id.is_empty():
		_send_to_tapped_building(screen_position)
		return true
	var actor: MemberActor = _actor_at_screen(screen_position)
	if actor == null:
		return false
	open_member_card(actor.member.id)
	return true


## The happiness heart on the HUD (opens the family panel), so a guide can
## point at it. Treat as read-only.
func get_happiness_chip() -> Control:
	return _happiness_chip


## Opens the card for [param member_id].
func open_member_card(member_id: String) -> void:
	var member: FamilyMember = get_member(member_id)
	if member == null:
		return
	_panel.close()
	_cancel_send()
	_card_member_id = member_id
	_card.show_member(
		CARD_TITLE % [member.display_name, String(_family_table.get("surname", ""))],
		CARD_TRAIT % [member.trait_name, member.trait_description],
		member.colour)
	AudioManager.play("member_selected")
	_card.set_following(_follow_member_id == member_id)
	_card.set_actions_enabled(not _build_mode)
	_refresh_card()
	card_opened.emit()
	EventBus.family_viewed.emit(member_id)


## Closes the member card, family panel and any pending "Send to".
func close_cards() -> void:
	_cancel_send()
	_card.close()
	_panel.close()


## Build mode on/off: family taps and actions pause, cards close and the
## camera stops following so the player can build freely.
func set_build_mode(active: bool) -> void:
	_build_mode = active
	_happiness_chip.disabled = active
	if active:
		close_cards()
		_set_follow("")


## Names of members currently inside [param building] (for its info card).
func get_visitor_names(building: Dictionary) -> PackedStringArray:
	var names: PackedStringArray = []
	for visitor: Dictionary in get_visitors(building):
		names.append(String(visitor["name"]))
	return names


## Members currently inside [param building]: [code][{"id", "name", "colour"}][/code]
## in family order (the info card makes each one a button to their card).
func get_visitors(building: Dictionary) -> Array[Dictionary]:
	var visitors: Array[Dictionary] = []
	for member: FamilyMember in _members:
		var visited: Dictionary = (_actors[member.id] as MemberActor).get_visited_building()
		if not visited.is_empty() and visited["cell"] == building.get("cell") and visited["id"] == building.get("id"):
			visitors.append({"id": member.id, "name": member.display_name, "colour": member.colour})
	return visitors


## Ids of members at the family house right now (at the door or inside),
## in family order - the home interior shows them.
func get_member_ids_at_home() -> PackedStringArray:
	var ids: PackedStringArray = []
	for member: FamilyMember in _members:
		if (_actors[member.id] as MemberActor).is_at_home():
			ids.append(member.id)
	return ids


## Writes every member's needs to GameState now (e.g. just before leaving
## the city scene); normally this happens on its own.
func save_now() -> void:
	_save_members()


## Height in pixels the open member card / family panel covers at the
## bottom of the screen (0 when none is open), so the city can keep the
## camera's focus above it.
func get_covered_height() -> float:
	return maxf(_card.get_covered_height(), _panel.get_covered_height())


## Id of the member whose card is open ("" if none).
func get_card_member_id() -> String:
	return _card_member_id if _card.visible else ""


## World point the open member card is about (the member, or where they
## are inside a building), or Vector3.INF when no card is open.
func get_focus_point() -> Vector3:
	var actor: MemberActor = _actors.get(_card_member_id)
	if actor == null or not _card.visible:
		return Vector3.INF
	return actor.get_pick_position()


## Family members in data order.
func get_members() -> Array[FamilyMember]:
	return _members


## The member with [param member_id], or null.
func get_member(member_id: String) -> FamilyMember:
	for member: FamilyMember in _members:
		if member.id == member_id:
			return member
	return null


## Family happiness 0..100 (average of every member's needs).
func get_happiness() -> float:
	var needs_list: Array = []
	for member: FamilyMember in _members:
		needs_list.append(member.needs)
	return _logic.family_happiness(needs_list)


## Spends a care action's cost and gives its boost. Returns false (with a
## toast) if the player can't afford it. Care never grants xp.
func care(member_id: String, action_id: String) -> bool:
	var member: FamilyMember = get_member(member_id)
	var action: Dictionary = _logic.get_care_action(action_id)
	if member == null or action.is_empty() or _build_mode:
		return false
	if not Economy.spend(action.get("cost", {})):
		_toast.show_message(CARE_TOO_DEAR)
		return false
	_logic.restore(member.needs, action.get("restores", {}))
	AudioManager.play("need_restored")
	_toast.show_message(CARE_OK % [member.display_name, String(action.get("name", action_id))])
	_save_members()
	_refresh_ui()
	return true


## Sends [param member_id] to [param building]. Returns "" on success or a
## player-facing reason.
func send_member_to(member_id: String, building: Dictionary) -> String:
	var actor: MemberActor = _actors.get(member_id)
	if actor == null:
		return NO_SUCH_MEMBER
	return actor.send_to(building)


## The character node of [param member_id] (null if none). For tools/tests.
func get_actor(member_id: String) -> MemberActor:
	return _actors.get(member_id)


# --- Members and saving ------------------------------------------------------------

func _load_members() -> void:
	_members.clear()
	_announced.clear()
	for entry: Dictionary in GameState.family:
		_members.append(FamilyMember.from_dict(entry, _logic, _family_table))
	if _members.is_empty():
		# A brand-new city: the starting family moves in.
		_members = FamilyMember.create_starting_family(_logic, _family_table)
		_save_members()


func _save_members() -> void:
	_flush_timer = 0.0
	var saved: Array[Dictionary] = []
	for member: FamilyMember in _members:
		saved.append(member.to_dict())
	GameState.set_family(saved)


func _spawn_actors() -> void:
	for actor: Variant in _actors.values():
		(actor as Node).queue_free()
	_actors.clear()
	for index: int in _members.size():
		var actor: MemberActor = MemberActor.new()
		actor.setup(_members[index], _logic, _city_map, index)
		actor.need_satisfied.connect(_on_need_satisfied)
		actor.visit_changed.connect(_on_visit_changed)
		add_child(actor)
		_actors[_members[index].id] = actor


func _on_game_loaded() -> void:
	# State was replaced wholesale (load / new game): rebuild everyone after
	# the map has rebuilt itself.
	_close_and_reload.call_deferred()


func _close_and_reload() -> void:
	close_cards()
	_set_follow("")
	_load_members()
	_spawn_actors()
	_refresh_ui()


func _announce_need_changes() -> void:
	for member: FamilyMember in _members:
		for need: Variant in member.needs:
			var key: String = member.id + "/" + String(need)
			var whole: int = floori(float(member.needs[need]))
			if int(_announced.get(key, -1)) != whole:
				_announced[key] = whole
				EventBus.need_changed.emit(member.id, String(need), float(member.needs[need]))


# --- Progression -------------------------------------------------------------------

func _on_need_satisfied(actor: MemberActor, need: String) -> void:
	AudioManager.play("need_restored", 1.0, -6.0)
	var member: FamilyMember = actor.member
	var now: float = Time.get_unix_time_from_system()
	var last: float = float(member.bonus_times.get(need, 0.0))
	if not _logic.is_satisfy_bonus_due(true, float(member.needs.get(need, 0.0)), last, now):
		return
	member.bonus_times[need] = now
	var granted: int = _grant_family_xp(_logic.get_satisfy_bonus_xp())
	if granted > 0:
		_toast.show_message(BONUS_TEXT % [member.display_name, granted])
	_save_members()


## Grants family xp within today's allowance. Returns what was granted.
func _grant_family_xp(amount: int) -> int:
	var saved: Dictionary = GameState.get_system_data(SYSTEM_KEY)
	var today: String = Time.get_date_string_from_system()
	var earned_today: int = int(saved.get("xp_today", 0)) if String(saved.get("xp_day", "")) == today else 0
	var granted: int = _logic.cap_to_daily_allowance(amount, earned_today)
	if granted <= 0:
		return 0
	Economy.grant({GameData.XP_KEY: granted})
	saved["xp_day"] = today
	saved["xp_today"] = earned_today + granted
	GameState.set_system_data(SYSTEM_KEY, saved)
	return granted


# --- Taps, following and sending -----------------------------------------------------

## The member drawn nearest to [param screen_position] within tap range, or null.
func _actor_at_screen(screen_position: Vector2) -> MemberActor:
	var camera: Camera3D = _camera_rig.get_camera()
	var best: MemberActor = null
	var best_distance: float = INF
	for actor: Variant in _actors.values():
		var member_actor: MemberActor = actor
		if not member_actor.get_visited_building().is_empty():
			# Inside a building: a tap by the door opens the building's card,
			# which lists who is inside (each name opens their card).
			continue
		var point: Vector3 = member_actor.get_pick_position()
		if camera.is_position_behind(point):
			continue
		var centre: Vector2 = camera.unproject_position(point)
		var half_height: Vector3 = Vector3.UP * member_actor.get_pick_height() * 0.5
		var on_screen_height: float = camera.unproject_position(point - half_height).distance_to(camera.unproject_position(point + half_height))
		var radius: float = maxf(MIN_PICK_RADIUS_PIXELS, on_screen_height * PICK_RADIUS_HEIGHT_RATIO)
		var distance: float = centre.distance_to(screen_position)
		if distance <= radius and distance < best_distance:
			best = member_actor
			best_distance = distance
	return best


func _send_to_tapped_building(screen_position: Vector2) -> void:
	# Pick by the building's box, like the city's own taps, so tapping a
	# roof sends them to that building and not the cell behind it.
	var camera: Camera3D = _camera_rig.get_camera()
	var building: Dictionary = _city_map.pick_building(
		camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))
	var member_id: String = _send_member_id
	var refusal: String = send_member_to(member_id, building)
	if not refusal.is_empty():
		_toast.show_message(refusal)
		return
	var member: FamilyMember = get_member(member_id)
	_toast.show_message(SEND_OK % [member.display_name, String(_city_map.get_definition(building).get("name", ""))])
	_send_member_id = ""
	open_member_card(member_id)


func _cancel_send() -> void:
	_send_member_id = ""


func _set_follow(member_id: String) -> void:
	_follow_member_id = member_id
	_card.set_following(not member_id.is_empty() and member_id == _card_member_id)


func _follow_camera() -> void:
	var actor: MemberActor = _actors.get(_follow_member_id)
	if actor != null:
		_camera_rig.focus_on(actor.global_position)


# --- UI ------------------------------------------------------------------------------

func _create_ui() -> void:
	_card = MemberCard.new()
	_card.name = "MemberCard"
	add_child(_card)
	var need_rows: Array[Dictionary] = []
	for need: String in _logic.get_need_ids():
		need_rows.append({"id": need, "name": _logic.get_need_name(need), "colour": _logic.get_need_colour(need)})
	_card.set_need_rows(need_rows)
	_card.set_care_actions(_logic.get_care_actions())
	_card.follow_pressed.connect(_on_follow_pressed)
	_card.send_pressed.connect(_on_send_pressed)
	_card.care_pressed.connect(func(action_id: String) -> void: care(_card_member_id, action_id))
	_card.send_cancelled.connect(func() -> void: open_member_card(_card_member_id))
	_card.closed.connect(_on_card_closed)
	_panel = FamilyPanel.new()
	_panel.name = "FamilyPanel"
	add_child(_panel)
	_panel.member_chosen.connect(_on_panel_member_chosen)


func _refresh_ui() -> void:
	_happiness_chip.set_happiness(get_happiness())
	if _card.visible and not _card.is_in_send_mode():
		_refresh_card()
	if _panel.visible:
		_show_panel()


func _refresh_card() -> void:
	var member: FamilyMember = get_member(_card_member_id)
	var actor: MemberActor = _actors.get(_card_member_id)
	if member == null or actor == null:
		return
	_card.update_status(_logic.member_mood(member.needs), actor.get_activity_text(), member.needs, _logic.seek_threshold)


func _show_panel() -> void:
	var rows: Array[Dictionary] = []
	for member: FamilyMember in _members:
		var lowest: String = _logic.lowest_need(member.needs)
		rows.append({
			"id": member.id,
			"name": member.display_name,
			"colour": member.colour,
			"mood": _logic.member_mood(member.needs),
			"lowest_need_name": _logic.get_need_name(lowest),
			"lowest_value": float(member.needs.get(lowest, 0.0)),
		})
	var happiness: float = get_happiness()
	_panel.show_family(
		PANEL_TITLE % String(_family_table.get("surname", "")),
		PANEL_SUMMARY % [roundi(happiness), _logic.mood_for_score(happiness)],
		rows)


func _on_happiness_chip_pressed() -> void:
	if _panel.visible:
		_panel.close()
		return
	_card.close()
	_cancel_send()
	_show_panel()
	card_opened.emit()
	EventBus.family_viewed.emit("")


func _on_panel_member_chosen(member_id: String) -> void:
	var actor: MemberActor = _actors.get(member_id)
	if actor != null:
		_camera_rig.focus_on(actor.global_position)
	open_member_card(member_id)


func _on_follow_pressed() -> void:
	if _follow_member_id == _card_member_id:
		_set_follow("")
		return
	_set_follow(_card_member_id)
	var member: FamilyMember = get_member(_card_member_id)
	if member != null:
		_toast.show_message(FOLLOW_HINT % member.display_name)


func _on_send_pressed() -> void:
	var member: FamilyMember = get_member(_card_member_id)
	if member == null or _build_mode:
		return
	_send_member_id = _card_member_id
	_card.show_send_prompt(SEND_PROMPT % member.display_name)


func _on_card_closed() -> void:
	_cancel_send()
	_card_member_id = ""


func _on_visit_changed(_actor: MemberActor) -> void:
	visitors_changed.emit()
	_save_members()
