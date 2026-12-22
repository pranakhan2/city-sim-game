## One family member walking around the city: the visible character plus
## its everyday autonomy ("what shall I do next?").
##
## Created by [FamilyController], one per household [Resident]. Uses only the
## [CityMap] API. Life loop:
## 1. Think: take the most urgent need below the seek threshold
##    ([method NeedsLogic.needs_to_seek]) and pick the best working
##    building that serves it and can be reached by road (biggest restore
##    first, shorter walk on ties). Nothing in town serves it -> a thought
##    bubble with that need's word ("Food?") so the player learns what to
##    build. Nothing needed -> potter at home or take a stroll.
## 2. Walk: the destination is chosen on the road network
##    ([method CityMap.find_path]: reachable, shortest); the walk itself
##    follows the pavement from the door they are at to the target's door
##    ([method CityMap.get_walkways], a [WalkRoute]), crossing only at
##    zebras and waiting at the kerb while a car comes.
## 3. Visit: "go inside" (the figure hides; a small bubble over the door
##    names who is in), restoring needs at the building's
##    [code]serves[/code] rate ([method CityMap.get_serves]; the family
##    house's depends on its furniture) until [method NeedsLogic.is_visit_over].
## 4. Think again: next need, stroll, or walk home.
## Robustness: on [signal CityMap.map_changed] walks are re-routed from the
## nearest road; if the target vanished the member re-thinks, and if they
## are stranded off the road network they hop home (a quick shrink/grow).
## A house without a road just keeps everyone at home.
##
## Positions are not saved: members always start the city scene at home
## (needs are saved by the controller). Need decay and ageing are done by
## the controller; visits restore needs here. The look follows the life
## stage (children and teens are smaller, elders walk slower and go grey):
## the controller calls [method refresh_look] when someone grows up.
class_name MemberActor
extends Node3D

## The member raised [param need] from below the seek threshold to
## "satisfied" during a building visit (the controller decides on xp).
signal need_satisfied(actor: MemberActor, need: String)

## The member went into or came out of a building (info cards list visitors).
signal visit_changed(actor: MemberActor)

## What the member is doing (drives behaviour and the activity text).
enum State { AT_HOME, WALKING, VISITING, STROLL_PAUSE, HOPPING }

## Why the member is walking.
enum Purpose { NONE, VISIT, HOME, STROLL }

## Defaults when needs.json "behaviour" lacks a value.
const DEFAULT_WALK_SPEED: float = 1.8
const DEFAULT_TURN_SPEED: float = 10.0
const DEFAULT_THINK_SECONDS: float = 1.5
const DEFAULT_IDLE_SECONDS: Array = [4.0, 9.0]
const DEFAULT_STROLL_PAUSE_SECONDS: Array = [2.0, 4.0]
const DEFAULT_STROLL_CHANCE: float = 0.5
const DEFAULT_STROLL_STEPS: int = 8
const DEFAULT_BUBBLE_SECONDS: float = 4.0
const DEFAULT_UNSERVED_RETRY_SECONDS: float = 12.0

## Characters are drawn a bit larger than life so they read at city zoom
## (multiplied by the member's own scale).
const CHARACTER_SCALE: float = 1.35

## Walking bob: height and steps per second.
const BOB_HEIGHT: float = 0.06
const BOB_STEPS_PER_SECOND: float = 4.0

## Each member walks a little further out on the pavement by slot (world
## units, cycling), so housemates walking together don't merge into one.
const LATERAL_STEP: float = 0.025
const LATERAL_SLOTS: int = 3

## Where members stand at home: spread along the pavement in front of the
## door (in cells, relative to the door, before the house's rotation), in
## two rows so a big household fits on the pavement strip (a road cell's
## pavement is the outer 0.2 cells).
const HOME_SPOT_SPACING: float = 0.15
## Slot whose home spot is right in front of the door (others spread out).
const HOME_SPOT_CENTRE_SLOT: float = 2.5
const HOME_SPOT_DEPTHS: Array[float] = [0.06, 0.14]

## Bubbles: lift above the head, extra lift per visitor slot (so several
## people in one building stack), font and outline sizes.
const BUBBLE_LIFT: float = 0.35
const VISIT_BUBBLE_SLOT_LIFT: float = 0.42
const VISIT_BUBBLE_BASE_LIFT: float = 1.2
const BUBBLE_FONT_SIZE: int = 44
## 3D size of one texture pixel of the need icon bubble.
const BUBBLE_ICON_PIXEL_SIZE: float = 0.00032
const BUBBLE_OUTLINE_SIZE: int = 18
## With fixed_size the bubble keeps one on-screen size at every zoom.
const BUBBLE_PIXEL_SIZE: float = 0.0015
const BUBBLE_OUTLINE_COLOUR: Color = Color(1, 1, 1, 0.95)
## Bubbles draw above the world but should not cover UI-sized areas.
const BUBBLE_RENDER_PRIORITY: int = 10

## Tap-target height (world units) of the bubble of a member inside a building.
const VISIT_PICK_HEIGHT: float = 0.3

## Hop home: seconds to shrink and to grow back.
const HOP_SECONDS: float = 0.3

## Activity texts (card).
const TEXT_AT_HOME: String = "Hanging out at home"
const TEXT_HOME_NO_ROAD: String = "Stuck at home - the house needs a road"
const TEXT_HEADING_FOR: String = "Heading to %s for %s"
const TEXT_HEADING_TO: String = "Heading to %s"
const TEXT_WALKING_HOME: String = "Walking home"
const TEXT_STROLL: String = "Out for a stroll"
const TEXT_VISITING: String = "At %s"
const TEXT_HOPPING: String = "Hurrying home"
const TEXT_WANTS_UNSERVED: String = "Wants %s - nothing in town offers it yet"
const TEXT_WANTS_UNREACHABLE: String = "Wants %s - can't get there by road"
const BUBBLE_WANT_SUFFIX: String = "?"
const VISIT_BUBBLE_FORMAT: String = "%s: %s"
const VISIT_BUBBLE_NO_NEED: String = "..."

## Refusals for [method send_to].
const REFUSE_NOT_A_PLACE: String = "Tap a building, not a road"
const REFUSE_NO_ROAD: String = "%s isn't connected to a road"
const REFUSE_NO_ROUTE: String = "%s can't get to %s by road"
const REFUSE_BUSY: String = "%s is busy - try again in a moment"

## Seconds a "goodbye" shrink takes when someone leaves the household.
const FAREWELL_SECONDS: float = 1.2

## The resident this character shows (needs are changed in place).
var member: Resident

var _logic: NeedsLogic
var _stages: LifeStages
var _map: CityMap
var _slot: int = 0

var _figure: Node3D
var _bubble: Label3D
## The need icon shown by the bubble (the label itself only marks the spot).
var _bubble_icon: Sprite3D

var _state: State = State.AT_HOME
var _purpose: Purpose = Purpose.NONE
## Seconds until the next think (AT_HOME / STROLL_PAUSE).
var _wait_timer: float = 0.0
## The walk under way (null when not walking).
var _route: WalkRoute
## Building being walked to or visited ({} if none).
var _destination: Dictionary = {}
## Road cell a stroll ends at.
var _stroll_cell: Vector2i = CityGrid.NO_CELL
## Need the current trip is for ("" for player-directed or idle trips).
var _target_need: String = ""
## The target need was below the seek threshold when the trip began.
var _target_need_was_low: bool = false
## The satisfy event already fired for this visit.
var _satisfied_reported: bool = false
var _visit_elapsed: float = 0.0
## Building the member is standing at the door of ({} if out on the road).
var _at_building: Dictionary = {}
## Need id -> clock time until which it is not retried (nothing served it).
var _unserved_until: Dictionary = {}
## Bubble shown for a need nobody serves: text, and seconds left.
var _want_seconds: float = 0.0
var _want_reachable_problem: bool = false
var _want_need: String = ""
## Seconds since this character appeared (drives timers and the bob).
var _clock: float = 0.0
var _heading: float = 0.0


## Wires the character up. [param slot] is the member's index in the
## family (lane offset, bubble stacking, staggered first think).
## Call before adding to the tree.
func setup(resident: Resident, logic: NeedsLogic, stages: LifeStages, city_map: CityMap, slot: int) -> void:
	member = resident
	_logic = logic
	_stages = stages
	_map = city_map
	_slot = slot
	name = "Member_" + member.id


func _ready() -> void:
	_build_figure()
	_bubble = _create_bubble()
	add_child(_bubble)
	_map.map_changed.connect(_on_map_changed)
	_wait_timer = float(_logic.behaviour.get("first_think_delay_seconds", DEFAULT_THINK_SECONDS)) \
		+ float(_logic.behaviour.get("first_think_stagger_seconds", 0.0)) * _slot
	_place_at_home()


func _process(delta: float) -> void:
	_clock += delta
	match _state:
		State.AT_HOME, State.STROLL_PAUSE:
			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_think()
		State.WALKING:
			_walk(delta)
		State.VISITING:
			_visit(delta)
	_update_want_bubble(delta)


# --- Public API (used by FamilyController) -------------------------------------------

## A sentence for the member card ("Heading to Corner Café for some Hunger").
func get_activity_text() -> String:
	if _want_seconds > 0.0 and _state != State.VISITING:
		var wanted: String = _logic.get_need_want_text(_want_need)
		return (TEXT_WANTS_UNREACHABLE if _want_reachable_problem else TEXT_WANTS_UNSERVED) % wanted
	match _state:
		State.AT_HOME:
			var home: Dictionary = _map.get_family_home()
			if not home.is_empty() and _map.get_building_entrance_cell(home) == CityGrid.NO_CELL:
				return TEXT_HOME_NO_ROAD
			return TEXT_AT_HOME
		State.WALKING:
			match _purpose:
				Purpose.VISIT:
					var place: String = _building_name(_destination)
					if _target_need.is_empty():
						return TEXT_HEADING_TO % place
					return TEXT_HEADING_FOR % [place, _logic.get_need_want_text(_target_need)]
				Purpose.HOME:
					return TEXT_WALKING_HOME
			return TEXT_STROLL
		State.VISITING:
			return TEXT_VISITING % _building_name(_destination)
		State.HOPPING:
			return TEXT_HOPPING
	return TEXT_STROLL


## World point a tap should hit to select this member: the visible figure,
## or the bubble over the door while they are inside a building.
func get_pick_position() -> Vector3:
	if _state == State.VISITING:
		# The bubble's anchor is its bottom edge; aim at the text.
		return _bubble.global_position + Vector3.UP * VISIT_PICK_HEIGHT
	return global_position + Vector3.UP * get_pick_height() * 0.5


## Height in world units used to size the tap target (small while inside
## a building, so taps on the building itself still open its info card).
func get_pick_height() -> float:
	if _state == State.VISITING:
		return VISIT_PICK_HEIGHT
	return PlaceholderArt.PERSON_TOTAL_HEIGHT * _figure_scale()


## The building the member is inside ({} if not visiting).
func get_visited_building() -> Dictionary:
	return _destination if _state == State.VISITING else {}


## True while the member is at the family house: standing at its door or
## inside it (the home interior shows these members).
func is_at_home() -> bool:
	if _state == State.AT_HOME:
		return true
	return _state == State.VISITING and _same_building(_destination, _map.get_family_home())


## Player direction: walk to [param building] and visit it. Returns "" on
## success, otherwise a player-facing reason it can't be done.
func send_to(building: Dictionary) -> String:
	if building.is_empty() or _map.get_grid().is_road_building(String(building.get("id", ""))):
		return REFUSE_NOT_A_PLACE
	if _state == State.HOPPING:
		return REFUSE_BUSY % member.display_name
	var place: String = _building_name(building)
	if _map.get_building_entrance_cell(building) == CityGrid.NO_CELL:
		return REFUSE_NO_ROAD % place
	if _state == State.VISITING:
		if _same_building(building, _destination):
			return ""
		_leave_building()
	var route: Array[Vector2i] = _route_to(building)
	if route.is_empty():
		return REFUSE_NO_ROUTE % [member.display_name, place]
	# If the place fixes one of their low needs, count the trip as being
	# for it, so a well-chosen direction can still earn the satisfy bonus.
	var need: String = _lowest_low_need_served_by(building)
	_start_trip(Purpose.VISIT, building, route, need, not need.is_empty())
	return ""


## Rebuilds the character for the member's life stage (size, grey hair),
## e.g. after they grew up.
func refresh_look() -> void:
	var was_visible: bool = _figure.visible if _figure != null else true
	var heading: float = _figure.rotation.y if _figure != null else 0.0
	if _figure != null:
		_figure.queue_free()
	_build_figure()
	_figure.visible = was_visible
	_figure.rotation.y = heading


## Walks [param building]'s way for a date or a wedding, like [method send_to]
## but never refused for being busy (used for both partners at once).
func go_to_event(building: Dictionary) -> void:
	if _state == State.HOPPING or building.is_empty():
		return
	send_to(building)


## A gentle goodbye: the figure shrinks away, then [param on_done] runs.
func fade_away(on_done: Callable) -> void:
	set_process(false)
	_bubble.visible = false
	var tween: Tween = create_tween()
	tween.tween_property(_figure, "scale", Vector3.ONE * 0.01, FAREWELL_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(on_done)


## True while the member is walking somewhere or strolling (for the
## "who is out with whom" checks the controller makes).
func is_out_and_about() -> bool:
	return _state == State.WALKING or _state == State.STROLL_PAUSE


## The member's slot (lane offset and spot at the door).
func get_slot() -> int:
	return _slot


## Puts the member back at home immediately (used after a reload).
func reset_to_home() -> void:
	if _state == State.VISITING:
		_leave_building()
	_place_at_home()


# --- Thinking ------------------------------------------------------------------------

func _think() -> void:
	var start: Vector2i = _route_start_cell()
	var first_problem_need: String = ""
	var first_problem_reachable: bool = false
	for need: String in _logic.needs_to_seek(member.needs):
		if _clock < float(_unserved_until.get(need, 0.0)):
			continue
		var candidates: Array = _map.get_buildings_serving(need)
		var choice: Dictionary = _choose_building(candidates, need, start)
		if not choice.is_empty():
			_start_trip(Purpose.VISIT, choice["building"], choice["route"], need, true)
			return
		_unserved_until[need] = _clock + _behaviour_float("unserved_retry_seconds", DEFAULT_UNSERVED_RETRY_SECONDS)
		if first_problem_need.is_empty():
			first_problem_need = need
			first_problem_reachable = not candidates.is_empty()
	if not first_problem_need.is_empty():
		_show_want(first_problem_need, first_problem_reachable)
	_idle(start)


## The best reachable building from [param candidates] for [param need]:
## {"building", "route"}, or {} if none can be reached from [param start].
func _choose_building(candidates: Array, need: String, start: Vector2i) -> Dictionary:
	if start == CityGrid.NO_CELL:
		return {}
	var best: Dictionary = {}
	var best_amount: int = -1
	for candidate: Variant in candidates:
		var building: Dictionary = candidate
		var amount: int = int(_map.get_serves(building).get(need, 0))
		if amount < best_amount:
			# Candidates come biggest restore first; the rest are worse.
			break
		var route: Array[Vector2i] = _map.find_path(start, _map.get_building_entrance_cell(building))
		if route.is_empty():
			continue
		if best.is_empty() or amount > best_amount or route.size() < (best["route"] as Array).size():
			best = {"building": building, "route": route}
			best_amount = amount
	return best


## Nothing urgent. At home: potter about or go for a stroll. Out and
## about: walk home, else keep strolling, else wait (or hop home if
## stranded off the roads).
func _idle(start: Vector2i) -> void:
	if _state == State.AT_HOME:
		if randf() < _behaviour_float("stroll_chance", DEFAULT_STROLL_CHANCE) and _try_stroll(start):
			return
		_wait_timer = _random_seconds("idle_at_home_seconds", DEFAULT_IDLE_SECONDS)
		return
	if _try_go_home() or _try_stroll(start):
		return
	if start == CityGrid.NO_CELL:
		_hop_home()
		return
	_think_soon(State.STROLL_PAUSE, _random_seconds("stroll_pause_seconds", DEFAULT_STROLL_PAUSE_SECONDS))


## Starts walking home. False if there is no road route.
func _try_go_home() -> bool:
	var home: Dictionary = _map.get_family_home()
	if home.is_empty():
		return false
	var route: Array[Vector2i] = _route_to(home)
	if route.is_empty():
		return false
	_start_trip(Purpose.HOME, home, route, "", false)
	return true


## Starts a short random walk along the roads. False if there is nowhere to go.
func _try_stroll(start: Vector2i) -> bool:
	if start == CityGrid.NO_CELL:
		return false
	var end: Vector2i = _random_road_walk(start, int(_logic.behaviour.get("stroll_max_steps", DEFAULT_STROLL_STEPS)))
	if end == start:
		return false
	var route: Array[Vector2i] = _map.find_path(start, end)
	if route.is_empty():
		return false
	_stroll_cell = end
	_start_trip(Purpose.STROLL, {}, route, "", false)
	return true


## Ends [param steps] random road steps away from [param start] (no backtracking when avoidable).
func _random_road_walk(start: Vector2i, steps: int) -> Vector2i:
	var cell: Vector2i = start
	var previous: Vector2i = CityGrid.NO_CELL
	for _step: int in steps:
		var options: Array[Vector2i] = []
		for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + direction
			if _map.is_road(next) and next != previous:
				options.append(next)
		if options.is_empty():
			break
		previous = cell
		cell = options[randi() % options.size()]
	return cell


# --- Walking -------------------------------------------------------------------------

func _start_trip(purpose: Purpose, destination: Dictionary, route: Array[Vector2i], need: String, need_was_low: bool) -> void:
	_purpose = purpose
	_destination = destination
	_target_need = need
	_target_need_was_low = need_was_low
	_at_building = {}
	_state = State.WALKING
	_plan_walk(route)


## The pavement walk from here to the destination's door (or home spot,
## or the end of a stroll). [param route] is the road route the trip was
## chosen by; if the pavement has no way (should not happen) the member
## walks that road route instead, as before pavements existed.
func _plan_walk(route: Array[Vector2i]) -> void:
	var walkways: Walkways = _map.get_walkways()
	var lateral: float = LATERAL_STEP * (_slot % LATERAL_SLOTS)
	var target: Vector3 = Vector3.INF
	match _purpose:
		Purpose.VISIT:
			target = _map.get_building_door_world(_destination)
		Purpose.HOME:
			target = _home_spot(_destination)
	if target != Vector3.INF:
		_route = walkways.route_to_point(global_position, target, lateral)
	else:
		_route = walkways.route_to_cell(global_position, route[route.size() - 1], lateral)
	if _route.is_valid():
		return
	Walkways.stats["fallback_routes"] = int(Walkways.stats["fallback_routes"]) + 1
	_route = WalkRoute.new()
	for cell: Vector2i in route:
		var centre: Vector3 = _map.cell_to_world(cell)
		_route.add_point(Vector2(centre.x, centre.z), -1, cell)
	if target != Vector3.INF:
		_route.add_point(Vector2(target.x, target.z), -1, CityGrid.NO_CELL)


func _walk(delta: float) -> void:
	if _route == null or _route.is_finished():
		_arrive()
		return
	var step: float = _behaviour_float("walk_speed", DEFAULT_WALK_SPEED) * _stages.get_walk_speed(member.stage) * delta
	var before: Vector3 = global_position
	global_position = _route.advance(global_position, step, delta, _map.get_walkways(), Engine.get_process_frames())
	var moved: Vector3 = global_position - before
	if moved.length() > 0.0001:
		_face(moved, delta)
		_figure.position.y = absf(sin(_clock * BOB_STEPS_PER_SECOND * PI)) * BOB_HEIGHT
	else:
		# Waiting at the kerb: stand still, looking across the road.
		_figure.position.y = 0.0
		if _route.waiting:
			_face(_route.get_target() - global_position, delta)


## Turns smoothly towards [param direction] (the figure's front is +z).
func _face(direction: Vector3, delta: float) -> void:
	var wanted: float = atan2(direction.x, direction.z)
	var weight: float = 1.0 - exp(-_behaviour_float("turn_speed", DEFAULT_TURN_SPEED) * delta)
	_heading = lerp_angle(_heading, wanted, weight)
	_figure.rotation.y = _heading


func _arrive() -> void:
	_figure.position.y = 0.0
	match _purpose:
		Purpose.VISIT:
			if _same_building(_destination, _map.get_building_at(_destination["cell"])):
				_enter_building()
			else:
				_think_soon(State.STROLL_PAUSE)
		Purpose.HOME:
			_state = State.AT_HOME
			_at_building = _map.get_family_home()
			_face_instantly(_home_facing())
			_wait_timer = _random_seconds("idle_at_home_seconds", DEFAULT_IDLE_SECONDS)
		_:
			_think_soon(State.STROLL_PAUSE, _random_seconds("stroll_pause_seconds", DEFAULT_STROLL_PAUSE_SECONDS))


# --- Visiting ------------------------------------------------------------------------

func _enter_building() -> void:
	_state = State.VISITING
	_visit_elapsed = 0.0
	_satisfied_reported = false
	_at_building = _destination
	_figure.visible = false
	_want_seconds = 0.0
	_show_visit_bubble()
	visit_changed.emit(self)


func _visit(delta: float) -> void:
	_visit_elapsed += delta
	var serves: Dictionary = _map.get_serves(_destination)
	_logic.restore(member.needs, _logic.visit_restore(serves, delta))
	if not _target_need.is_empty() and not _satisfied_reported \
			and float(member.needs.get(_target_need, 0.0)) >= _logic.satisfied_value:
		_satisfied_reported = true
		if _target_need_was_low:
			need_satisfied.emit(self, _target_need)
	if _logic.is_visit_over(_visit_elapsed, member.needs, _target_need):
		_leave_building()
		_think()


## Comes back out of the door (at the current spot, which is the door;
## leaving the house puts them at their usual spot in front of it).
func _leave_building() -> void:
	var left: Dictionary = _destination
	_figure.visible = true
	_bubble.visible = false
	_destination = {}
	_target_need = ""
	if _same_building(left, _map.get_family_home()):
		_place_at_home()
	else:
		_think_soon(State.STROLL_PAUSE)
		_face_instantly(_door_facing(left))
	visit_changed.emit(self)


# --- Map changes ---------------------------------------------------------------------

func _on_map_changed() -> void:
	# A new or reconnected building may now serve a need nobody served.
	_unserved_until.clear()
	match _state:
		State.WALKING:
			_reroute()
		State.VISITING:
			if not _same_building(_destination, _map.get_building_at(_destination["cell"])):
				_leave_building()
				_at_building = {}
				_recover_position()
		State.AT_HOME:
			# The house may have been moved: stand at its new door.
			_place_at_home(false)
		State.STROLL_PAUSE:
			if not _at_building.is_empty() and not _same_building(_at_building, _map.get_building_at(_at_building["cell"])):
				_at_building = {}
			_recover_position()


## Plans the current walk again from the nearest road; re-thinks if the
## target is gone or unreachable; hops home if stranded.
func _reroute() -> void:
	var start: Vector2i = _nearest_road_cell(global_position)
	if start == CityGrid.NO_CELL:
		_hop_home()
		return
	var goal: Vector2i = CityGrid.NO_CELL
	match _purpose:
		Purpose.VISIT, Purpose.HOME:
			var current: Dictionary = _map.get_building_at(_destination["cell"])
			if _same_building(_destination, current):
				goal = _map.get_building_entrance_cell(current)
		Purpose.STROLL:
			goal = _stroll_cell if _map.is_road(_stroll_cell) else start
	var route: Array[Vector2i] = []
	if goal != CityGrid.NO_CELL:
		route = _map.find_path(start, goal)
	if route.is_empty():
		_at_building = {}
		_think_soon(State.STROLL_PAUSE, 0.0)
		return
	_plan_walk(route)


## After the ground changed under an idle member: fine if near a road (or
## at a building door), otherwise hop home.
func _recover_position() -> void:
	if _at_building.is_empty() and _nearest_road_cell(global_position) == CityGrid.NO_CELL:
		_hop_home()


## A quick shrink-and-grow back at home, for members stranded off the roads.
func _hop_home() -> void:
	_state = State.HOPPING
	_purpose = Purpose.NONE
	_route = null
	var tween: Tween = create_tween()
	tween.tween_property(_figure, "scale", Vector3.ONE * 0.01, HOP_SECONDS)
	tween.tween_callback(_place_at_home)
	tween.tween_property(_figure, "scale", Vector3.ONE * _figure_scale(), HOP_SECONDS)


# --- Positions and routes -------------------------------------------------------------

## Stands the member at their spot in front of the house.
func _place_at_home(reset_timer: bool = true) -> void:
	_state = State.AT_HOME
	_purpose = Purpose.NONE
	_route = null
	_destination = {}
	_figure.visible = true
	_bubble.visible = false
	_want_seconds = 0.0
	_figure.position.y = 0.0
	var home: Dictionary = _map.get_family_home()
	_at_building = home
	if home.is_empty():
		global_position = _map.cell_to_world(_map.get_district_size() / 2)
	else:
		global_position = _home_spot(home)
		_face_instantly(_home_facing())
	if reset_timer and _wait_timer <= 0.0:
		_wait_timer = _behaviour_float("think_seconds", DEFAULT_THINK_SECONDS)


## This member's standing spot on the pavement just outside the house door.
func _home_spot(home: Dictionary) -> Vector3:
	var front: Vector2 = Vector2(_map.get_grid().get_front_direction(home["rotation"]))
	var side: Vector2 = Vector2(-front.y, front.x)
	var offset_cells: float = (float(_slot) - HOME_SPOT_CENTRE_SLOT) * HOME_SPOT_SPACING
	var depth: float = HOME_SPOT_DEPTHS[_slot % HOME_SPOT_DEPTHS.size()]
	var spot: Vector2 = side * offset_cells + front * depth
	return _map.get_building_door_world(home) + Vector3(spot.x, 0.0, spot.y) * PlaceholderArt.CELL_SIZE


## The direction someone at home faces (out of the door).
func _home_facing() -> Vector3:
	return _door_facing(_map.get_family_home())


func _door_facing(building: Dictionary) -> Vector3:
	if building.is_empty():
		return Vector3.BACK
	var front: Vector2i = _map.get_grid().get_front_direction(building["rotation"])
	return Vector3(front.x, 0.0, front.y)


func _face_instantly(direction: Vector3) -> void:
	_heading = atan2(direction.x, direction.z)
	_figure.rotation.y = _heading


## Road route from where the member is now to [param building]'s entrance.
func _route_to(building: Dictionary) -> Array[Vector2i]:
	var start: Vector2i = _route_start_cell()
	var entrance: Vector2i = _map.get_building_entrance_cell(building)
	if start == CityGrid.NO_CELL or entrance == CityGrid.NO_CELL:
		return []
	return _map.find_path(start, entrance)


## The road cell a trip starts from: the entrance of the building they are
## at, otherwise the road nearest to where they stand.
func _route_start_cell() -> Vector2i:
	if not _at_building.is_empty():
		return _map.get_building_entrance_cell(_at_building)
	return _nearest_road_cell(global_position)


## The road cell under [param world_position], or a road next to it, or NO_CELL.
func _nearest_road_cell(world_position: Vector3) -> Vector2i:
	var cell: Vector2i = _map.world_to_cell(world_position)
	if _map.is_road(cell):
		return cell
	var best: Vector2i = CityGrid.NO_CELL
	var best_distance: float = INF
	for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var next: Vector2i = cell + direction
		if not _map.is_road(next):
			continue
		var distance: float = _map.cell_to_world(next).distance_to(world_position)
		if distance < best_distance:
			best_distance = distance
			best = next
	return best


# --- Bubbles -------------------------------------------------------------------------

func _create_bubble() -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = "Bubble"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = BUBBLE_PIXEL_SIZE
	label.font_size = BUBBLE_FONT_SIZE
	label.outline_size = BUBBLE_OUTLINE_SIZE
	label.outline_modulate = BUBBLE_OUTLINE_COLOUR
	label.render_priority = BUBBLE_RENDER_PRIORITY
	label.outline_render_priority = BUBBLE_RENDER_PRIORITY - 1
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.visible = false
	_bubble_icon = Sprite3D.new()
	_bubble_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_icon.no_depth_test = true
	_bubble_icon.fixed_size = true
	_bubble_icon.pixel_size = BUBBLE_ICON_PIXEL_SIZE
	_bubble_icon.offset = Vector2(0, 84)
	_bubble_icon.render_priority = BUBBLE_RENDER_PRIORITY
	label.add_child(_bubble_icon)
	return label


## "Food?" over the head: the member wants [param need] and nothing serves
## it ([param reachable_problem] false) or nothing reachable does (true).
func _show_want(need: String, reachable_problem: bool) -> void:
	_want_need = need
	_want_reachable_problem = reachable_problem
	_want_seconds = _behaviour_float("bubble_seconds", DEFAULT_BUBBLE_SECONDS)
	_bubble.text = ""
	_bubble_icon.texture = UiIcons.get_need_bubble(need)
	_bubble.modulate = _logic.get_need_colour(need).darkened(0.2)
	_bubble.position = Vector3.UP * (get_pick_height() + BUBBLE_LIFT)
	_bubble.visible = true


func _update_want_bubble(delta: float) -> void:
	if _want_seconds <= 0.0 or _state == State.VISITING:
		return
	_want_seconds -= delta
	if _want_seconds <= 0.0:
		_bubble.visible = false


## "Ada: Food" over the door of the building they are in, stacked by slot.
func _show_visit_bubble() -> void:
	_bubble.text = ""
	_bubble_icon.texture = UiIcons.get_need_bubble(_target_need if not _target_need.is_empty() else "home")
	_bubble.modulate = member.colour.darkened(0.25)
	_bubble.position = Vector3.UP * (VISIT_BUBBLE_BASE_LIFT + VISIT_BUBBLE_SLOT_LIFT * _slot)
	_bubble.visible = true


# --- Small helpers -------------------------------------------------------------------

func _think_soon(state: State, seconds: float = -1.0) -> void:
	_state = state
	_purpose = Purpose.NONE
	_route = null
	_wait_timer = seconds if seconds >= 0.0 else _behaviour_float("think_seconds", DEFAULT_THINK_SECONDS)


func _same_building(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a["id"] == b["id"] \
		and a["cell"] == b["cell"] and a["rotation"] == b["rotation"]


func _building_name(building: Dictionary) -> String:
	return String(_map.get_definition(building).get("name", building.get("id", "")))


## The member's lowest need below the seek threshold that [param building] serves, or "".
func _lowest_low_need_served_by(building: Dictionary) -> String:
	var serves: Dictionary = _map.get_serves(building)
	for need: String in _logic.needs_to_seek(member.needs):
		if int(serves.get(need, 0)) > 0:
			return need
	return ""


func _figure_scale() -> float:
	return CHARACTER_SCALE * _stages.get_scale(member.stage)


func _build_figure() -> void:
	_figure = PlaceholderArt.create_person(member.colour, _stages.get_display_hair(member))
	_figure.scale = Vector3.ONE * _figure_scale()
	add_child(_figure)


func _behaviour_float(key: String, fallback: float) -> float:
	return float(_logic.behaviour.get(key, fallback))


## A random duration from a [min, max] pair in needs.json "behaviour".
func _random_seconds(key: String, fallback: Array) -> float:
	var range_pair: Variant = _logic.behaviour.get(key, fallback)
	if range_pair is Array and (range_pair as Array).size() >= 2:
		return randf_range(float(range_pair[0]), float(range_pair[1]))
	return float(fallback[0])
