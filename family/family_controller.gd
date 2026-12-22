## The household system in the city scene: owns the [HouseholdLife] (the
## residents, the named neighbours, their relationships and the family
## history), the walking characters ([MemberActor] for each resident,
## [NeighbourActor] for each neighbour) and the household UI (member and
## neighbour cards, family and People panels, Grow the family, family
## tree, moment cards, the HUD happiness chip).
##
## Added by city.gd with [method setup]; talks to the city only through
## [CityMap], [CameraRig] (taps are routed in by city.gd via
## [method handle_tap]) and the [Hud] / [Toast] public APIs.
##
## Each frame while the city is open it decays every resident's needs
## ([NeedsLogic]), ages them ([LifeStages], unless Settings > Pause aging;
## debug time-lapse via [method DebugCheats.aging_speed]), turns
## happiness into city xp (capped per day) and, a few times a second,
## lets household grown-ups who are inside a social place meet and grow
## closer to the neighbours standing at it. Nothing ages or decays while
## the city scene is not open (the home ages people but never says
## goodbye; mini-games, menus and a closed game stop the clock).
##
## Everything that changes the household goes through [HouseholdLife] and
## comes back as events, which [method _handle_events] turns into moment
## cards, toasts, sounds, characters appearing / fading and EventBus
## signals. Words come from [HouseholdPresenter].
##
## Saving: the household is written to GameState every few seconds, after
## every event and when the scene closes. Positions are NOT saved: when
## the city opens everyone starts at home and neighbours at a social place.
class_name FamilyController
extends Node3D

## A household card or panel opened (the city closes its own cards).
signal card_opened

## Someone went into or came out of a building (refresh "who is inside").
signal visitors_changed

## Saved section key in GameState system data (daily xp tally).
const SYSTEM_KEY: String = "family"

## Seconds between writing the household to GameState (each write autosaves).
const FLUSH_INTERVAL_SECONDS: float = 15.0

## Seconds between UI refreshes (cards, chip, name tags).
const UI_REFRESH_SECONDS: float = 0.25

## Seconds between "who is with whom" checks (shared time, meeting).
const SOCIAL_CHECK_SECONDS: float = 0.5

## Seconds between re-reading the home's comfort and beds.
const CONTEXT_REFRESH_SECONDS: float = 2.0

## Tap targets: smallest radius in pixels (touch friendly), and how much
## of the character's on-screen height counts as the radius.
const MIN_PICK_RADIUS_PIXELS: float = 40.0
const PICK_RADIUS_HEIGHT_RATIO: float = 0.8

## Name-tag colours by how close the household is to a neighbour.
const TAG_ACQUAINTANCE_COLOUR: Color = Color(0.25, 0.4, 0.62)
## Standing neighbours closer than this (world units) stack their name
## tags: about a cell, so people at two places side by side don't print
## their names over each other either.
const TAG_STACK_RADIUS: float = 2.5
const TAG_FRIEND_COLOUR: Color = Color(0.16, 0.52, 0.32)
const TAG_ROMANCE_COLOUR: Color = Color(0.8, 0.27, 0.43)

## Sound ids (data/audio.json) for the household's moments.
const SFX_MET: String = "member_selected"
const SFX_STAGE: String = "star_earned"
const SFX_WEDDING: String = "level_up"
const SFX_CHILD: String = "star_earned"
const SFX_GREW_UP: String = "need_restored"
const SFX_FAREWELL: String = "panel_open"
const SFX_FAREWELL_DB: float = -8.0
const SFX_INTERACTION: String = "need_restored"

## Player-facing texts.
const SEND_PROMPT: String = "Tap a building for %s to visit."
const SEND_OK: String = "%s is off to %s"
const FOLLOW_HINT: String = "Following %s - drag the map to stop"
const CARE_OK: String = "%s enjoyed a %s"
const CARE_TOO_DEAR: String = "Not enough supplies - play a mini-game to earn more"
const BONUS_TEXT: String = "%s feels great! +%d xp"
const NO_SUCH_MEMBER: String = "Nobody by that name lives here"
const HELLO_ON_THE_WAY: String = "{name} is off to say hello to {other_name} at the {place}"
const HELLO_WAVED: String = "{name} waved hello to {other_name}"
const NOT_ENOUGH_FOR: String = "Not enough for that yet - play a mini-game to earn more"
const NEIGHBOUR_LABEL: String = "%s (neighbour)"
const NO_GROWN_UP: String = "Only grown-ups can do that"
const MOVE_OUT_LAST: String = "Someone needs to stay at home with the household"

var _logic: NeedsLogic
var _table: Dictionary = {}
var _life: HouseholdLife
var _presenter: HouseholdPresenter
var _context: LifeContext = LifeContext.new()
var _city_map: CityMap
var _camera_rig: CameraRig
var _toast: Toast
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _happiness_chip: HappinessChip
var _card: MemberCard
var _panel: FamilyPanel
var _person_card: PersonCard
var _people_panel: PeoplePanel
var _child_panel: NewChildPanel
var _tree_panel: FamilyTreePanel
var _moments: MomentCard

## Resident id -> MemberActor / NeighbourActor.
var _actors: Dictionary = {}
var _neighbour_actors: Dictionary = {}

## Resident whose member card is open, neighbour whose card is open ("").
var _card_member_id: String = ""
var _card_person_id: String = ""
## Resident waiting for the player to tap a building ("" if none).
var _send_member_id: String = ""
## Person the camera follows ("" if none).
var _follow_id: String = ""
## The household grown-up doing the socialising in People / neighbour cards.
var _actor_id: String = ""
## Resident id -> neighbour id they are walking over to say hello to.
var _pending_hellos: Dictionary = {}
## Last data shown on the neighbour card / People panel (redrawn only on change).
var _shown_person_data: Dictionary = {}
var _shown_people_data: Dictionary = {}
## Where the current touch started (to tell a deliberate drag from a tap).
var _press_position: Vector2 = Vector2.ZERO
var _build_mode: bool = false

## "member_id/need" -> last whole value announced on EventBus.need_changed.
var _announced: Dictionary = {}
var _flush_timer: float = 0.0
var _ui_timer: float = 0.0
var _social_timer: float = 0.0
var _context_timer: float = 0.0


## Wires the household into the city. Call once; creates the UI and characters.
func setup(city_map: CityMap, camera_rig: CameraRig, hud: Hud, toast: Toast) -> void:
	_city_map = city_map
	_camera_rig = camera_rig
	_toast = toast
	_rng.randomize()
	_logic = NeedsLogic.from_game_data()
	_table = GameData.get_table(Resident.FAMILY_TABLE)
	_happiness_chip = HappinessChip.new()
	_happiness_chip.pressed.connect(_on_happiness_chip_pressed)
	hud.add_status_control(_happiness_chip)
	_create_ui()
	_load_household()
	_city_map.map_changed.connect(_on_map_changed)
	_refresh_ui()


func _ready() -> void:
	EventBus.game_loaded.connect(_on_game_loaded)


func _exit_tree() -> void:
	# The city scene is closing (mini-game, home, menu, quit): keep it exact.
	_save()


func _process(delta: float) -> void:
	for member: Resident in _life.household.members:
		_logic.decay(member.needs, delta, member.decay_multipliers)
	_announce_need_changes()
	var happy_xp: int = _logic.tick_happy_xp(delta, get_happiness())
	if happy_xp > 0:
		_grant_family_xp(happy_xp)
	var aging_rate: float = 0.0 if GameSettings.is_aging_paused() else DebugCheats.aging_speed()
	_handle_events(_life.advance_time(delta, aging_rate))
	_context_timer += delta
	if _context_timer >= CONTEXT_REFRESH_SECONDS:
		_refresh_context()
	_social_timer += delta
	if _social_timer >= SOCIAL_CHECK_SECONDS:
		_check_shared_time(_social_timer)
		_social_timer = 0.0
	_follow_camera()
	_stack_name_tags()
	_flush_timer += delta
	if _flush_timer >= FLUSH_INTERVAL_SECONDS:
		_save()
	_ui_timer += delta
	if _ui_timer >= UI_REFRESH_SECONDS:
		_ui_timer = 0.0
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	# Only watches (never consumes) touches: a real drag stops following.
	if event is InputEventScreenTouch and event.pressed:
		_press_position = event.position
	elif event is InputEventScreenDrag and not _follow_id.is_empty():
		if event.position.distance_to(_press_position) > CameraRig.TAP_MAX_MOVEMENT:
			_set_follow("")


# --- Public API: taps, cards, panels ---------------------------------------------------

## Handles a world tap (city.gd calls this after build mode). Returns true
## if the household used it: choosing a building for "Send to", tapping a
## resident (their card) or a neighbour (their card). Residents inside a
## building are not tap targets: the building's card lists them.
func handle_tap(screen_position: Vector2) -> bool:
	if _build_mode:
		return false
	if not _send_member_id.is_empty():
		_send_to_tapped_building(screen_position)
		return true
	var picked: String = _person_at_screen(screen_position)
	if picked.is_empty():
		return false
	open_member_card(picked)
	return true


## The happiness heart on the HUD (opens the family panel), so a guide can
## point at it. Treat as read-only.
func get_happiness_chip() -> Control:
	return _happiness_chip


## Opens the card for [param resident_id]: a resident's member card, or a
## neighbour's card.
func open_member_card(resident_id: String) -> void:
	if _life.household.get_neighbour(resident_id) != null:
		open_person_card(resident_id)
		return
	var member: Resident = get_member(resident_id)
	if member == null:
		return
	_close_all_except(_card)
	_card_member_id = resident_id
	_card.show_member(_presenter.member_title(member), _presenter.member_trait(member), member.colour)
	_card.set_portrait(member.colour, member.hair_colour, member.gender != "man")
	AudioManager.play("member_selected")
	_card.set_following(_follow_id == resident_id)
	_card.set_actions_enabled(not _build_mode)
	_refresh_card()
	card_opened.emit()
	EventBus.family_viewed.emit(resident_id)


## Opens the relationship card of [param neighbour_id] - a neighbour, or
## a housemate the socialising grown-up has a relationship with (a partner
## who moved in, to propose) - as seen by the socialising grown-up.
func open_person_card(neighbour_id: String) -> void:
	var actor: Resident = _get_actor_resident()
	if _life.household.get_person(neighbour_id) == null or actor == null or actor.id == neighbour_id:
		return
	_close_all_except(_person_card)
	_card_person_id = neighbour_id
	_shown_person_data = {}
	AudioManager.play("member_selected")
	_refresh_person_card()
	card_opened.emit()


## Opens the People panel for [param resident_id] ("" = the socialising grown-up).
func open_people_panel(resident_id: String = "") -> void:
	if not resident_id.is_empty() and _is_grown_up(resident_id):
		_actor_id = resident_id
	if _get_actor_resident() == null:
		_toast.show_message(NO_GROWN_UP)
		return
	_close_all_except(_people_panel)
	_shown_people_data = {}
	_refresh_people_panel()
	card_opened.emit()


## Opens "Grow the family" for [param parent_id] ("" = the socialising grown-up).
func open_child_flow(parent_id: String = "") -> void:
	var parent: Resident = get_member(parent_id) if _is_grown_up(parent_id) else _get_actor_resident()
	if parent == null:
		_toast.show_message(NO_GROWN_UP)
		return
	_close_all_except(null)
	var data: Dictionary = _presenter.child_flow_data(parent, _context)
	data["suggest"] = _life.suggest_name
	_child_panel.set_meta(&"parent_id", parent.id)
	_child_panel.open(data)


## Opens the family tree / history.
func open_family_tree() -> void:
	_close_all_except(null)
	_tree_panel.show_tree(_presenter.tree_title(), _presenter.tree_generations())


## Closes every household card and panel, and any pending "Send to".
func close_cards() -> void:
	_close_all_except(null)


## Build mode on/off: household taps and actions pause, cards close and
## the camera stops following so the player can build freely.
func set_build_mode(active: bool) -> void:
	_build_mode = active
	_happiness_chip.disabled = active
	if active:
		close_cards()
		_set_follow("")


## Names of residents currently inside [param building] (for its info card).
func get_visitor_names(building: Dictionary) -> PackedStringArray:
	var names: PackedStringArray = []
	for visitor: Dictionary in get_visitors(building):
		names.append(String(visitor["name"]))
	return names


## People at [param building]: residents inside, then neighbours standing
## at its door - [code][{"id", "name", "colour"}][/code] (the info card
## makes each a button that opens their card).
func get_visitors(building: Dictionary) -> Array[Dictionary]:
	var visitors: Array[Dictionary] = []
	for member: Resident in _life.household.members:
		var actor: MemberActor = _actors.get(member.id)
		if actor != null and _same_building(actor.get_visited_building(), building):
			visitors.append({"id": member.id, "name": member.first_name, "colour": member.colour})
	for neighbour_id: Variant in _neighbour_actors:
		var neighbour_actor: NeighbourActor = _neighbour_actors[neighbour_id]
		if _same_building(neighbour_actor.get_current_place(), building):
			visitors.append({"id": String(neighbour_id), "name": NEIGHBOUR_LABEL % neighbour_actor.person.first_name, "colour": neighbour_actor.person.colour})
	return visitors


## Ids of residents at the family house right now (at the door or
## inside), in household order - the home interior shows them.
func get_member_ids_at_home() -> PackedStringArray:
	var ids: PackedStringArray = []
	for member: Resident in _life.household.members:
		var actor: MemberActor = _actors.get(member.id)
		if actor != null and actor.is_at_home():
			ids.append(member.id)
	return ids


## Writes the household to GameState now (e.g. before leaving the city).
func save_now() -> void:
	_save()


## Height in pixels the open household card / panel covers at the bottom
## (0 when none), so the city can keep the camera's focus above it.
func get_covered_height() -> float:
	return maxf(maxf(_card.get_covered_height(), _panel.get_covered_height()),
		maxf(_person_card.get_covered_height(), _people_panel.get_covered_height()))


## Id of the person whose card is open ("" if none).
func get_card_member_id() -> String:
	if _card.visible:
		return _card_member_id
	return _card_person_id if _person_card.visible else ""


## World point the open card is about, or Vector3.INF when none.
func get_focus_point() -> Vector3:
	var subject: String = get_card_member_id()
	if _actors.has(subject):
		return (_actors[subject] as MemberActor).get_pick_position()
	if _neighbour_actors.has(subject) and (_neighbour_actors[subject] as NeighbourActor).is_shown():
		return (_neighbour_actors[subject] as NeighbourActor).get_pick_position()
	return Vector3.INF


## Where every resident and visible neighbour stands (cars give way).
func get_people_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for actor: Variant in _actors.values():
		if (actor as MemberActor).get_visited_building().is_empty():
			positions.append((actor as Node3D).global_position)
	for actor: Variant in _neighbour_actors.values():
		if (actor as NeighbourActor).is_shown():
			positions.append((actor as Node3D).global_position)
	return positions


## The household's life (read freely; change it through this controller
## or apply the events you get back with [method apply_events]).
func get_life() -> HouseholdLife:
	return _life


## The current life context (happiness, comfort, places, beds).
func get_context() -> LifeContext:
	_refresh_context()
	return _context


## Residents in household order.
func get_members() -> Array[Resident]:
	return _life.household.members


## The resident with [param resident_id], or null.
func get_member(resident_id: String) -> Resident:
	return _life.household.get_member(resident_id)


## Household happiness 0..100 (average of every resident's needs).
func get_happiness() -> float:
	var needs_list: Array = []
	for member: Resident in _life.household.members:
		needs_list.append(member.needs)
	return _logic.family_happiness(needs_list)


## The household's suggestion for the next-goal chip ("" if none).
func get_next_goal() -> String:
	return _presenter.next_goal(_get_actor_resident(), _context)


## The character of [param resident_id] (null if none). For tools/tests.
func get_actor(resident_id: String) -> MemberActor:
	return _actors.get(resident_id)


## The character of neighbour [param neighbour_id] (null if none).
func get_neighbour_actor(neighbour_id: String) -> NeighbourActor:
	return _neighbour_actors.get(neighbour_id)


## The moment card layer (tools / tests dismiss moments with it).
func get_moments() -> MomentCard:
	return _moments


## The grown-up doing the socialising ("" if nobody can).
func get_actor_id() -> String:
	var actor: Resident = _get_actor_resident()
	return actor.id if actor != null else ""


## Shows the results of a change made through [method get_life] (debug
## tools): moments, characters, saving. Returns nothing.
func apply_events(events: Array) -> void:
	_handle_events(events)
	_sync_actors()
	_save()
	_refresh_ui()


# --- Public API: actions ----------------------------------------------------------------

## Spends a care action's cost and gives its boost. Returns false (with a
## toast) if the player can't afford it. Care never grants xp.
func care(member_id: String, action_id: String) -> bool:
	var member: Resident = get_member(member_id)
	var action: Dictionary = _logic.get_care_action(action_id)
	if member == null or action.is_empty() or _build_mode:
		return false
	if not Economy.spend(action.get("cost", {})):
		_toast.show_message(CARE_TOO_DEAR)
		return false
	_logic.restore(member.needs, action.get("restores", {}))
	AudioManager.play("need_restored")
	_toast.show_message(CARE_OK % [member.first_name, String(action.get("name", action_id))])
	_save()
	_refresh_ui()
	return true


## Sends [param member_id] to [param building]. Returns "" on success or a
## player-facing reason.
func send_member_to(member_id: String, building: Dictionary) -> String:
	var actor: MemberActor = _actors.get(member_id)
	if actor == null:
		return NO_SUCH_MEMBER
	return actor.send_to(building)


## [param member_id] goes to say hello to [param neighbour_id]: walks to
## the place the neighbour is at (who waits for them) and they meet on
## arrival; if there is no way to get there, they simply wave hello now.
func say_hello(member_id: String, neighbour_id: String) -> void:
	var member: Resident = get_member(member_id)
	var neighbour: Resident = _life.household.get_neighbour(neighbour_id)
	if member == null or neighbour == null:
		return
	var neighbour_actor: NeighbourActor = _neighbour_actors.get(neighbour_id)
	var actor: MemberActor = _actors.get(member_id)
	var place: Dictionary = neighbour_actor.get_target_place() if neighbour_actor != null else {}
	if actor != null and not place.is_empty() and actor.send_to(place).is_empty():
		neighbour_actor.hold(float(Dictionary(_table.get("neighbours", {})).get("hello_wait_seconds", 30.0)))
		_pending_hellos[member_id] = neighbour_id
		_toast.show_message(member.fill_text(HELLO_ON_THE_WAY, neighbour, {"place": _building_name(place)}))
		return
	_toast.show_message(member.fill_text(HELLO_WAVED, neighbour))
	_handle_events(_life.meet(member_id, neighbour_id))
	_save()


## [param member_id] does [param interaction_id] (chat, gift, hang out,
## date) with [param other_id]: checks it is possible, spends its cost
## through Economy, then grows the relationship. Returns true if done.
func interact(member_id: String, other_id: String, interaction_id: String) -> bool:
	var refusal: String = _life.get_interaction_refusal(member_id, other_id, interaction_id)
	if not refusal.is_empty():
		_toast.show_message(refusal)
		return false
	var interaction: Dictionary = _life.relationships.get_interaction(interaction_id)
	if not Economy.spend(interaction.get("cost", {})):
		_toast.show_message(NOT_ENOUGH_FOR)
		return false
	var result: Dictionary = _life.apply_interaction(member_id, other_id, interaction_id, _context, DebugCheats.relationship_speed())
	var member: Resident = get_member(member_id)
	var other: Resident = _life.household.get_person(other_id)
	_toast.show_message(member.fill_text(String(interaction.get("done_text", "")), other))
	AudioManager.play(SFX_INTERACTION)
	_handle_events(result["events"])
	_save()
	_refresh_ui()
	return true


## Takes the pair's next milestone (date, partners, moving in, proposing)
## if it is ready; otherwise toasts what is still needed. Returns true if taken.
func take_relationship_step(member_id: String, other_id: String) -> bool:
	_refresh_context()
	var result: Dictionary = _life.take_step(member_id, other_id, _context)
	if not bool(result["ok"]):
		_toast.show_message(String(_life.get_status(member_id, other_id, _context).get("hint", "")))
		return false
	_handle_events(result["events"])
	_save()
	_refresh_ui()
	return true


## Welcomes a child for [param parent_id] by [param route] (adoption for
## anyone, a baby for a couple), paying the care cost through Economy.
## Returns true if the child joined.
func welcome_child(parent_id: String, route: String, child_name: String, gender: String) -> bool:
	_refresh_context()
	var status: Dictionary = _life.get_child_status(parent_id, route, _context)
	if not bool(status["ok"]):
		var missing: Array = status["missing"]
		_toast.show_message(String(missing[0]["step"]) if not missing.is_empty() else NO_GROWN_UP)
		return false
	if not Economy.spend(status.get("cost", {})):
		_toast.show_message(NOT_ENOUGH_FOR)
		return false
	var result: Dictionary = _life.welcome_child(parent_id, route, child_name, gender, _context)
	_handle_events(result["events"])
	_save()
	_refresh_ui()
	return bool(result["ok"])


## [param member_id] (a grown-up, not the only one at home) moves to their
## own place in town and becomes a neighbour. Returns true if they did.
func move_out(member_id: String) -> bool:
	if not _can_move_out(member_id):
		_toast.show_message(MOVE_OUT_LAST)
		return false
	close_cards()
	_handle_events(_life.move_out(member_id))
	_save()
	return true


# --- Household and saving ---------------------------------------------------------------

func _load_household() -> void:
	_life = HouseholdLife.new(Household.from_game_state(_logic), _logic, _table, HomeStore.get_comfort_labels(), _rng)
	_presenter = HouseholdPresenter.new(_life, _logic)
	_announced.clear()
	_pending_hellos.clear()
	_refresh_context()
	for actor: Variant in _actors.values() + _neighbour_actors.values():
		(actor as Node).queue_free()
	_actors.clear()
	_neighbour_actors.clear()
	var events: Array[Dictionary] = _life.ensure_someone_lives_here()
	_life.top_up_neighbours(_context.social_places)
	_refresh_context()
	_sync_actors()
	_save()
	_handle_events(events)


func _save() -> void:
	_flush_timer = 0.0
	if _life != null:
		_life.household.save_to_game_state()


## Characters match the household: new residents and neighbours appear,
## ones who left are removed (a fading farewell is handled separately).
func _sync_actors() -> void:
	var household: Household = _life.household
	for resident_id: Variant in _actors.keys():
		if household.get_member(String(resident_id)) == null:
			(_actors[resident_id] as Node).queue_free()
			_actors.erase(resident_id)
	for member: Resident in household.members:
		if not _actors.has(member.id):
			var actor: MemberActor = MemberActor.new()
			actor.setup(member, _logic, _life.stages, _city_map, _free_slot())
			actor.need_satisfied.connect(_on_need_satisfied)
			actor.visit_changed.connect(_on_visit_changed)
			add_child(actor)
			_actors[member.id] = actor
	for neighbour_id: Variant in _neighbour_actors.keys():
		if household.get_neighbour(String(neighbour_id)) == null:
			(_neighbour_actors[neighbour_id] as Node).queue_free()
			_neighbour_actors.erase(neighbour_id)
	for index: int in household.neighbours.size():
		var neighbour: Resident = household.neighbours[index]
		if not _neighbour_actors.has(neighbour.id):
			var neighbour_actor: NeighbourActor = NeighbourActor.new()
			neighbour_actor.setup(neighbour, _life.stages, _city_map, _table.get("neighbours", {}), index, _rng)
			add_child(neighbour_actor)
			_neighbour_actors[neighbour.id] = neighbour_actor
	if not _is_grown_up(_actor_id):
		_actor_id = ""


## The lowest lane / home-spot slot no current resident uses.
func _free_slot() -> int:
	var used: Array[int] = []
	for actor: Variant in _actors.values():
		used.append((actor as MemberActor).get_slot())
	var slot: int = 0
	while used.has(slot):
		slot += 1
	return slot


func _on_game_loaded() -> void:
	# State was replaced wholesale (load / new game): rebuild everyone after
	# the map has rebuilt itself.
	_close_and_reload.call_deferred()


func _close_and_reload() -> void:
	close_cards()
	_set_follow("")
	_load_household()
	_refresh_ui()


func _on_map_changed() -> void:
	_refresh_context()
	var added: Array[Resident] = _life.top_up_neighbours(_context.social_places)
	if not added.is_empty():
		_sync_actors()
		_save()


## Rebuilds the life context: happiness, home comfort, places, beds.
func _refresh_context() -> void:
	_context_timer = 0.0
	var context: LifeContext = LifeContext.new()
	for person: Resident in _life.household.members + _life.household.neighbours:
		context.happiness[person.id] = _logic.member_score(person.needs)
	context.home_comfort = HomeStore.get_comfort_score()
	context.sleeping_places = _life.rules.count_sleeping_places(HomeStore.get_item_ids())
	var place_ids: Array = Dictionary(_table.get("neighbours", {})).get("social_places", [])
	for building: Dictionary in _city_map.get_buildings():
		if place_ids.has(String(building["id"])) and _city_map.is_connected_to_road(building):
			context.social_places += 1
			if context.meeting_place_name.is_empty():
				context.meeting_place_name = _building_name(building)
	_context = context


# --- Meeting and time together ----------------------------------------------------------

## Grown-ups inside a social place meet / grow closer to the neighbours
## standing at it.
func _check_shared_time(seconds: float) -> void:
	var events: Array[Dictionary] = []
	for member: Resident in _life.household.get_adults(_life.stages):
		var actor: MemberActor = _actors.get(member.id)
		if actor == null:
			continue
		var visited: Dictionary = actor.get_visited_building()
		if visited.is_empty():
			continue
		for neighbour_id: Variant in _neighbour_actors:
			if _same_building((_neighbour_actors[neighbour_id] as NeighbourActor).get_current_place(), visited):
				events.append_array(_life.add_shared_time(member.id, String(neighbour_id), seconds, _context, DebugCheats.relationship_speed()))
	if not events.is_empty():
		_handle_events(events)


# --- Events -----------------------------------------------------------------------------

## Turns household events (Dictionaries, see [HouseholdLife]) into what
## the player sees and hears.
func _handle_events(events: Array) -> void:
	if events.is_empty():
		return
	var household_changed: bool = false
	for event: Dictionary in events:
		var type: String = String(event.get("type", ""))
		match type:
			HouseholdLife.EVENT_MET:
				AudioManager.play(SFX_MET)
				EventBus.resident_met.emit(String(event["resident_id"]), String(event["other_id"]))
			HouseholdLife.EVENT_STAGE:
				AudioManager.play(SFX_STAGE)
				EventBus.relationship_changed.emit(String(event["resident_id"]), String(event["other_id"]), String(event["stage"]))
			HouseholdLife.EVENT_GREW_UP:
				AudioManager.play(SFX_GREW_UP)
				var actor: MemberActor = _actors.get(String(event["resident_id"]))
				if actor != null:
					actor.refresh_look()
			HouseholdLife.EVENT_PASSED:
				_say_goodbye(event)
				household_changed = true
				continue
			HouseholdLife.EVENT_MARRIED:
				AudioManager.play(SFX_WEDDING)
				_show_moment(event, _hold_wedding(event))
				continue
			HouseholdLife.EVENT_CHILD:
				AudioManager.play(SFX_CHILD)
				household_changed = true
			HouseholdLife.EVENT_MOVED_IN, HouseholdLife.EVENT_MOVED_OUT, HouseholdLife.EVENT_NEWCOMER, HouseholdLife.EVENT_FIRST_RESIDENT:
				household_changed = true
		var toast: String = _presenter.toast_for(event)
		if not toast.is_empty():
			_toast.show_message(toast)
		_show_moment(event)
	if household_changed:
		_sync_actors()
		_refresh_context()
		_life.top_up_neighbours(_context.social_places)
		_sync_actors()
		EventBus.household_changed.emit()
		_save()


func _show_moment(event: Dictionary, place: String = "", keepsake: bool = false) -> void:
	var moment: Dictionary = _presenter.moment_for(event, place, keepsake)
	if not moment.is_empty():
		_moments.show_moment(String(moment["kind"]), String(moment["title"]), String(moment["text"]), String(moment["button"]), moment["colours"])


## A gentle farewell: the character fades, a keepsake goes into the home
## (if there's room) and the moment card remembers them.
func _say_goodbye(event: Dictionary) -> void:
	var resident_id: String = String(event["resident_id"])
	var keepsake: bool = HomeStore.give_item(String(_table.get("keepsake_item", "")))
	if keepsake:
		_city_map.refresh_home_serves()
	for actors: Dictionary in [_actors, _neighbour_actors]:
		if actors.has(resident_id):
			var actor: Node3D = actors[resident_id]
			actors.erase(resident_id)
			if actor is MemberActor:
				(actor as MemberActor).fade_away(actor.queue_free)
			else:
				actor.queue_free()
	if _card_member_id == resident_id or _card_person_id == resident_id:
		close_cards()
	if _follow_id == resident_id:
		_set_follow("")
	AudioManager.play(SFX_FAREWELL, 1.0, SFX_FAREWELL_DB)
	EventBus.resident_passed.emit(resident_id, event.get("memorial", {}))
	_show_moment(event, "", keepsake)


## Sends the couple to the wedding venue (the best one standing) and
## returns its name ("" = at home).
func _hold_wedding(event: Dictionary) -> String:
	var venue: Dictionary = {}
	for venue_id: Variant in Dictionary(_table.get("wedding", {})).get("venues", []):
		for building: Dictionary in _city_map.get_buildings():
			if String(building["id"]) == String(venue_id) and _city_map.is_connected_to_road(building):
				venue = building
				break
		if not venue.is_empty():
			break
	if venue.is_empty():
		return ""
	for resident_id: String in [String(event["resident_id"]), String(event["other_id"])]:
		var actor: MemberActor = _actors.get(resident_id)
		if actor != null:
			actor.go_to_event(venue)
	_camera_rig.focus_on(_city_map.get_building_world_centre(venue))
	return _building_name(venue)


# --- Progression ------------------------------------------------------------------------

func _on_need_satisfied(actor: MemberActor, need: String) -> void:
	AudioManager.play("need_restored", 1.0, -6.0)
	var member: Resident = actor.member
	var now: float = Time.get_unix_time_from_system()
	var last: float = float(member.bonus_times.get(need, 0.0))
	if not _logic.is_satisfy_bonus_due(true, float(member.needs.get(need, 0.0)), last, now):
		return
	member.bonus_times[need] = now
	var granted: int = _grant_family_xp(_logic.get_satisfy_bonus_xp())
	if granted > 0:
		_toast.show_message(BONUS_TEXT % [member.first_name, granted])
	_save()


## Grants household xp within today's allowance. Returns what was granted.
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


func _announce_need_changes() -> void:
	for member: Resident in _life.household.members:
		for need: Variant in member.needs:
			var key: String = member.id + "/" + String(need)
			var whole: int = floori(float(member.needs[need]))
			if int(_announced.get(key, -1)) != whole:
				_announced[key] = whole
				EventBus.need_changed.emit(member.id, String(need), float(member.needs[need]))


func _on_visit_changed(actor: MemberActor) -> void:
	visitors_changed.emit()
	var member_id: String = actor.member.id
	if _pending_hellos.has(member_id) and not actor.get_visited_building().is_empty():
		# Arrived to say hello: they meet even if the neighbour wandered off.
		var neighbour_id: String = _pending_hellos[member_id]
		_pending_hellos.erase(member_id)
		_handle_events(_life.meet(member_id, neighbour_id))
	_save()


# --- Taps, following and sending ----------------------------------------------------------

## The id of the resident or neighbour drawn nearest [param screen_position]
## within tap range ("" if none).
func _person_at_screen(screen_position: Vector2) -> String:
	var camera: Camera3D = _camera_rig.get_camera()
	var best: String = ""
	var best_distance: float = INF
	var candidates: Array[Dictionary] = []
	for resident_id: Variant in _actors:
		var actor: MemberActor = _actors[resident_id]
		# Inside a building: a tap by the door opens the building's card.
		if actor.get_visited_building().is_empty():
			candidates.append({"id": String(resident_id), "point": actor.get_pick_position(), "height": actor.get_pick_height()})
	for neighbour_id: Variant in _neighbour_actors:
		var neighbour_actor: NeighbourActor = _neighbour_actors[neighbour_id]
		if neighbour_actor.is_shown():
			candidates.append({"id": String(neighbour_id), "point": neighbour_actor.get_pick_position(), "height": neighbour_actor.get_pick_height()})
	for candidate: Dictionary in candidates:
		var point: Vector3 = candidate["point"]
		if camera.is_position_behind(point):
			continue
		var centre: Vector2 = camera.unproject_position(point)
		var half_height: Vector3 = Vector3.UP * float(candidate["height"]) * 0.5
		var on_screen_height: float = camera.unproject_position(point - half_height).distance_to(camera.unproject_position(point + half_height))
		var radius: float = maxf(MIN_PICK_RADIUS_PIXELS, on_screen_height * PICK_RADIUS_HEIGHT_RATIO)
		var distance: float = centre.distance_to(screen_position)
		if distance <= radius and distance < best_distance:
			best = String(candidate["id"])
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
	var member: Resident = get_member(member_id)
	_toast.show_message(SEND_OK % [member.first_name, _building_name(building)])
	_send_member_id = ""
	open_member_card(member_id)


func _set_follow(person_id: String) -> void:
	_follow_id = person_id
	_card.set_following(not person_id.is_empty() and person_id == _card_member_id)


func _follow_camera() -> void:
	var target: Node3D = _actors.get(_follow_id, _neighbour_actors.get(_follow_id))
	if target != null:
		_camera_rig.focus_on(target.global_position)


# --- UI ---------------------------------------------------------------------------------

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
	_card.people_pressed.connect(func() -> void: open_people_panel(_card_member_id))
	_card.child_pressed.connect(func() -> void: open_child_flow(_card_member_id))
	_card.move_out_pressed.connect(func() -> void: move_out(_card_member_id))
	_panel = FamilyPanel.new()
	_panel.name = "FamilyPanel"
	add_child(_panel)
	_panel.member_chosen.connect(_on_panel_member_chosen)
	_panel.people_pressed.connect(open_people_panel.bind(""))
	_panel.tree_pressed.connect(open_family_tree)
	_panel.child_pressed.connect(open_child_flow.bind(""))
	_person_card = PersonCard.new()
	_person_card.name = "PersonCard"
	add_child(_person_card)
	_person_card.hello_pressed.connect(func() -> void: say_hello(get_actor_id(), _card_person_id))
	_person_card.interaction_pressed.connect(func(interaction_id: String) -> void: interact(get_actor_id(), _card_person_id, interaction_id))
	_person_card.step_pressed.connect(func() -> void: take_relationship_step(get_actor_id(), _card_person_id))
	_person_card.actor_pressed.connect(_cycle_actor)
	_person_card.follow_pressed.connect(_on_person_follow_pressed)
	_person_card.closed.connect(func() -> void: _card_person_id = "")
	_people_panel = PeoplePanel.new()
	_people_panel.name = "PeoplePanel"
	add_child(_people_panel)
	_people_panel.person_chosen.connect(_on_people_person_chosen)
	_people_panel.hello_pressed.connect(func(neighbour_id: String) -> void: say_hello(get_actor_id(), neighbour_id))
	_people_panel.actor_pressed.connect(_cycle_actor)
	_child_panel = NewChildPanel.new()
	_child_panel.name = "NewChildPanel"
	add_child(_child_panel)
	_child_panel.confirmed.connect(func(route: String, child_name: String, gender: String) -> void:
		welcome_child(String(_child_panel.get_meta(&"parent_id", "")), route, child_name, gender))
	_tree_panel = FamilyTreePanel.new()
	_tree_panel.name = "FamilyTreePanel"
	add_child(_tree_panel)
	_moments = MomentCard.new()
	_moments.name = "MomentCard"
	add_child(_moments)


## Closes every household card / panel except [param keep].
func _close_all_except(keep: CanvasLayer) -> void:
	_send_member_id = ""
	for layer: CanvasLayer in [_card, _panel, _person_card, _people_panel]:
		if layer != keep:
			layer.call(&"close")
	if keep == null:
		_child_panel.close()
		_tree_panel.close()


func _refresh_ui() -> void:
	_happiness_chip.set_happiness(get_happiness())
	_refresh_name_tags()
	if _card.visible and not _card.is_in_send_mode():
		_refresh_card()
	if _panel.visible:
		_show_panel()
	if _person_card.visible:
		_refresh_person_card()
	if _people_panel.visible:
		_refresh_people_panel()


func _refresh_card() -> void:
	var member: Resident = get_member(_card_member_id)
	var actor: MemberActor = _actors.get(_card_member_id)
	if member == null or actor == null:
		return
	_card.update_status(_logic.member_mood(member.needs), actor.get_activity_text(), member.needs, _logic.seek_threshold)
	_card.set_life(_presenter.life_line(member), member.stage_progress)
	var grown_up: bool = _life.stages.is_adult_stage(member.stage)
	_card.set_relationships(_presenter.relationship_rows(member))
	_card.set_life_details(_presenter.life_details(member), grown_up, _can_move_out(member.id), grown_up)


func _refresh_person_card() -> void:
	var neighbour: Resident = _life.household.get_person(_card_person_id)
	var actor: Resident = _get_actor_resident()
	if neighbour == null or actor == null or actor == neighbour:
		_person_card.close()
		return
	var data: Dictionary = _presenter.person_card_data(actor, neighbour, _context, _where(neighbour.id),
		_life.household.get_adults(_life.stages).size() > 1, _follow_id == neighbour.id)
	if data != _shown_person_data:
		_shown_person_data = data
		_person_card.show_person(data)


func _refresh_people_panel() -> void:
	var actor: Resident = _get_actor_resident()
	if actor == null:
		_people_panel.close()
		return
	var where_by_id: Dictionary = {}
	for neighbour: Resident in _life.household.neighbours:
		where_by_id[neighbour.id] = _where(neighbour.id)
	var rows: Dictionary = _presenter.people_rows(actor, _context, where_by_id)
	var switchable: bool = _life.household.get_adults(_life.stages).size() > 1
	var data: Dictionary = {"rows": rows, "actor": actor.id, "switchable": switchable}
	if data == _shown_people_data:
		return
	_shown_people_data = data
	_people_panel.show_people(_presenter.people_title(actor), HouseholdPresenter.WITH_TEXT % actor.first_name if switchable else "",
		switchable, rows["known"], rows["new"])


func _show_panel() -> void:
	_panel.show_family(_presenter.household_title(), _presenter.household_summary(get_happiness()), _presenter.panel_rows())


## Name tags show who the household knows (and how well).
func _refresh_name_tags() -> void:
	var adults: Array[Resident] = _life.household.get_adults(_life.stages)
	var friend_index: int = _life.relationships.get_stage_index(_life.relationships.friend_stage)
	var romance_index: int = _life.relationships.get_stage_index(_life.relationships.dating_stage)
	for neighbour_id: Variant in _neighbour_actors:
		var best: int = 0
		for adult: Resident in adults:
			best = maxi(best, _life.relationships.get_stage_index(_life.household.get_stage(adult.id, String(neighbour_id))))
		var colour: Color = TAG_ROMANCE_COLOUR if best >= romance_index else (TAG_FRIEND_COLOUR if best >= friend_index else TAG_ACQUAINTANCE_COLOUR)
		(_neighbour_actors[neighbour_id] as NeighbourActor).set_tag(best > 0, colour)


## Neighbours standing close together (at one place, or at places side
## by side) get stacked name tags - one line each, in a fixed order - so
## three or more never print over each other; everyone else wears theirs
## just above the head.
func _stack_name_tags() -> void:
	var standing: Array[NeighbourActor] = []
	var ids: Array = _neighbour_actors.keys()
	ids.sort()
	for neighbour_id: Variant in ids:
		var actor: NeighbourActor = _neighbour_actors[neighbour_id]
		if actor.get_current_place().is_empty():
			actor.set_tag_stack(0)
		else:
			standing.append(actor)
	for index: int in standing.size():
		var level: int = 0
		for earlier: int in index:
			if standing[earlier].global_position.distance_to(standing[index].global_position) < TAG_STACK_RADIUS:
				level += 1
		standing[index].set_tag_stack(level)


## "at the Corner Café" for a neighbour (or what a housemate is doing).
func _where(neighbour_id: String) -> String:
	if _actors.has(neighbour_id):
		return (_actors[neighbour_id] as MemberActor).get_activity_text().to_lower()
	var actor: NeighbourActor = _neighbour_actors.get(neighbour_id)
	if actor == null:
		return HouseholdPresenter.describe_where("", false)
	var here: Dictionary = actor.get_current_place()
	var target: Dictionary = actor.get_target_place()
	return HouseholdPresenter.describe_where(_building_name(here if not here.is_empty() else target), not here.is_empty())


func _on_happiness_chip_pressed() -> void:
	if _panel.visible:
		_panel.close()
		return
	_close_all_except(_panel)
	_show_panel()
	AudioManager.play("panel_open")
	card_opened.emit()
	EventBus.family_viewed.emit("")


func _on_panel_member_chosen(member_id: String) -> void:
	var actor: MemberActor = _actors.get(member_id)
	if actor != null:
		_camera_rig.focus_on(actor.global_position)
	open_member_card(member_id)


func _on_people_person_chosen(neighbour_id: String) -> void:
	var actor: NeighbourActor = _neighbour_actors.get(neighbour_id)
	if actor != null and actor.is_shown():
		_camera_rig.focus_on(actor.global_position)
	open_person_card(neighbour_id)


func _on_follow_pressed() -> void:
	if _follow_id == _card_member_id:
		_set_follow("")
		return
	_set_follow(_card_member_id)
	var member: Resident = get_member(_card_member_id)
	if member != null:
		_toast.show_message(FOLLOW_HINT % member.first_name)


func _on_person_follow_pressed() -> void:
	_set_follow("" if _follow_id == _card_person_id else _card_person_id)
	_shown_person_data = {}
	_refresh_person_card()


func _on_send_pressed() -> void:
	var member: Resident = get_member(_card_member_id)
	if member == null or _build_mode:
		return
	_send_member_id = _card_member_id
	_card.show_send_prompt(SEND_PROMPT % member.first_name)


func _on_card_closed() -> void:
	_send_member_id = ""
	_card_member_id = ""


## The next grown-up in the household does the socialising.
func _cycle_actor() -> void:
	var adults: Array[Resident] = _life.household.get_adults(_life.stages)
	if adults.size() < 2:
		return
	var index: int = adults.find(_get_actor_resident())
	_actor_id = adults[(index + 1) % adults.size()].id
	_shown_person_data = {}
	_shown_people_data = {}
	_refresh_ui()


func _get_actor_resident() -> Resident:
	if _is_grown_up(_actor_id):
		return get_member(_actor_id)
	var adults: Array[Resident] = _life.household.get_adults(_life.stages)
	return adults[0] if not adults.is_empty() else null


func _is_grown_up(resident_id: String) -> bool:
	var member: Resident = get_member(resident_id)
	return member != null and _life.stages.is_adult_stage(member.stage)


## A grown-up may move out while another grown-up stays at home.
func _can_move_out(member_id: String) -> bool:
	return _is_grown_up(member_id) and _life.household.get_adults(_life.stages).size() > 1


func _same_building(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.get("id") == b.get("id") and a.get("cell") == b.get("cell")


func _building_name(building: Dictionary) -> String:
	return String(_city_map.get_definition(building).get("name", building.get("id", ""))) if not building.is_empty() else ""
