## A named neighbour out and about in the city: the visible character of
## a [Resident] who lives elsewhere in town.
##
## Created by [FamilyController], one per neighbour. Unlike the cosmetic
## townsfolk ([PedestrianCrowd]) they are persistent people you can meet:
## they wear a small name tag, can be tapped, and spend their time at the
## town's social places (data/family.json "neighbours.social_places") -
## walking the pavement from one to the next (reachable by road,
## [method CityMap.find_path]; the walk is a [WalkRoute] from
## [method CityMap.get_walkways], crossing at zebras) and lingering on the
## pavement by the door a while ([code]stay_seconds[/code]). That is where
## household members meet them (the controller checks who is where).
##
## [method hold] keeps them where they are a little longer, so someone
## sent to say hello finds them there. Without roads or places they wait
## quietly out of sight (not tappable). Positions are not saved: every
## time the city opens they start at a place (or on a road).
class_name NeighbourActor
extends Node3D

## What the neighbour is doing.
enum State { HIDDEN, WALKING, AT_PLACE }

## Same enlargement as household members so both read at city zoom.
const CHARACTER_SCALE: float = 1.35

## Seconds between attempts to find something to do while hidden.
const RETRY_SECONDS: float = 3.0

## Where they stand at a place: this share of a cell in front of the
## door (on the pavement strip, the outer 0.2 cells of the road cell), plus
## a sideways offset per neighbour so a crowd doesn't overlap.
const STAND_DEPTH: float = 0.08
const STAND_SPREAD: float = 0.2
const STAND_SLOTS: int = 4

## Each neighbour walks a little further out on the pavement by slot.
const LATERAL_STEP: float = 0.02
const LATERAL_SLOTS: int = 3

## Walking bob and turning.
const BOB_HEIGHT: float = 0.05
const BOB_STEPS_PER_SECOND: float = 3.6
const TURN_SPEED: float = 9.0

## Name tag: lift above the head, look.
const TAG_LIFT: float = 0.25
## Tags of neighbours standing together at a place are stacked (see
## [method set_tag_stack]): each step lifts the tag this many tag pixels
## (a line and a bit; tags keep their on-screen size, so this does too).
const TAG_STACK_PIXELS: float = 26.0
const TAG_FONT_SIZE: int = 22
const TAG_OUTLINE_SIZE: int = 10
const TAG_PIXEL_SIZE: float = 0.0013
const TAG_OUTLINE_COLOUR: Color = Color(1, 1, 1, 0.92)
const TAG_RENDER_PRIORITY: int = 9
## Tag for someone the household hasn't met yet.
const UNMET_TAG: String = "?"
const UNMET_TAG_COLOUR: Color = Color(0.35, 0.37, 0.45)

## Fallbacks when the data lacks a value.
const DEFAULT_STAY_SECONDS: Array = [30.0, 70.0]
const DEFAULT_WALK_SPEED: float = 1.3

## The neighbour this character shows.
var person: Resident

var _map: CityMap
var _stages: LifeStages
var _settings: Dictionary = {}
var _slot: int = 0
var _rng: RandomNumberGenerator
var _figure: Node3D
var _tag: Label3D
var _state: State = State.HIDDEN
var _timer: float = 0.0
var _route: WalkRoute
## The social place they are at or heading to ({} if none).
var _place: Dictionary = {}
var _clock: float = 0.0
var _heading: float = 0.0
## Seconds [method hold] asked them to stay once they reach their place.
var _hold_after_arrival: float = 0.0


## Wires the character up; call before adding to the tree. [param settings]
## is data/family.json "neighbours".
func setup(resident: Resident, stages: LifeStages, city_map: CityMap, settings: Dictionary, slot: int, rng: RandomNumberGenerator) -> void:
	person = resident
	_stages = stages
	_map = city_map
	_settings = settings
	_slot = slot
	_rng = rng
	name = "Neighbour_" + person.id


func _ready() -> void:
	_figure = PlaceholderArt.create_person(person.colour, _stages.get_display_hair(person))
	_figure.scale = Vector3.ONE * CHARACTER_SCALE * _stages.get_scale(person.stage)
	add_child(_figure)
	_tag = _create_tag()
	add_child(_tag)
	_map.map_changed.connect(_on_map_changed)
	_start_somewhere()


func _process(delta: float) -> void:
	_clock += delta
	match _state:
		State.HIDDEN:
			_timer -= delta
			if _timer <= 0.0:
				_start_somewhere()
		State.WALKING:
			_walk(delta)
		State.AT_PLACE:
			_timer -= delta
			if _timer <= 0.0:
				_go_somewhere_else()


# --- Public API ----------------------------------------------------------------------

## True while they can be seen (and tapped).
func is_shown() -> bool:
	return _state != State.HIDDEN


## The social place they are standing at ({} while walking or hidden).
func get_current_place() -> Dictionary:
	return _place if _state == State.AT_PLACE else {}


## Where they are at or heading to ({} if hidden).
func get_target_place() -> Dictionary:
	return _place if _state != State.HIDDEN else {}


## World point a tap aims at (their middle).
func get_pick_position() -> Vector3:
	return global_position + Vector3.UP * get_pick_height() * 0.5


## Height in world units of the figure (tap target size).
func get_pick_height() -> float:
	return PlaceholderArt.PERSON_TOTAL_HEIGHT * CHARACTER_SCALE * _stages.get_scale(person.stage)


## Stays where they are (or at the place they are walking to) for at
## least [param seconds] more - someone is on their way to say hello.
func hold(seconds: float) -> void:
	if _state == State.AT_PLACE:
		_timer = maxf(_timer, seconds)
	else:
		_hold_after_arrival = seconds


## Updates the name tag: their name once met, "New face" before;
## [param colour] tints it (the relationship's colour).
func set_tag(known: bool, colour: Color) -> void:
	_tag.text = person.first_name if known else UNMET_TAG
	_tag.modulate = colour if known else UNMET_TAG_COLOUR
	if UiStyle.is_lantern():
		_tag.modulate = UiStyle.colour("ink") if known else UiStyle.colour("muted")


## Lifts the name tag [param level] lines up, so the tags of several
## neighbours at one place stack instead of printing over each other (the
## controller hands out levels per place; 0 = just above the head).
func set_tag_stack(level: int) -> void:
	_tag.offset = Vector2(0.0, TAG_STACK_PIXELS * level)


# --- Behaviour -----------------------------------------------------------------------

## The town's social places they can reach (road-connected).
func _social_places() -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	var ids: Array = _settings.get("social_places", [])
	for building: Dictionary in _map.get_buildings():
		if ids.has(String(building["id"])) and _map.get_building_entrance_cell(building) != CityGrid.NO_CELL:
			places.append(building)
	return places


## On opening the city: already standing at a random place.
func _start_somewhere() -> void:
	var places: Array[Dictionary] = _social_places()
	if places.is_empty():
		_hide_for_now()
		return
	_place = places[_rng.randi_range(0, places.size() - 1)]
	_arrive_at_place(true)


## Off to another place (or the same one again if it is the only one).
func _go_somewhere_else() -> void:
	var places: Array[Dictionary] = _social_places()
	if places.is_empty():
		_hide_for_now()
		return
	var start: Vector2i = _map.get_building_entrance_cell(_place) if not _place.is_empty() else CityGrid.NO_CELL
	for _attempt: int in places.size():
		var next: Dictionary = places[_rng.randi_range(0, places.size() - 1)]
		if next == _place and places.size() > 1:
			continue
		var route: Array[Vector2i] = []
		if start != CityGrid.NO_CELL:
			route = _map.find_path(start, _map.get_building_entrance_cell(next))
		if route.is_empty():
			continue
		if not _set_route(next):
			continue
		_place = next
		_state = State.WALKING
		return
	# Nowhere else reachable: linger a while longer.
	_arrive_at_place(false)


## Plans the pavement walk from here to [param place]'s door. False if
## the pavement has no way there.
func _set_route(place: Dictionary) -> bool:
	var lateral: float = LATERAL_STEP * (_slot % LATERAL_SLOTS)
	var route: WalkRoute = _map.get_walkways().route_to_point(global_position, _stand_point(place), lateral)
	if not route.is_valid():
		Walkways.stats["fallback_routes"] = int(Walkways.stats["fallback_routes"]) + 1
		return false
	_route = route
	return true


func _walk(delta: float) -> void:
	if _route == null or _route.is_finished():
		_arrive_at_place(false)
		return
	var speed: float = float(_settings.get("walk_speed", DEFAULT_WALK_SPEED)) * _stages.get_walk_speed(person.stage)
	var before: Vector3 = global_position
	global_position = _route.advance(global_position, speed * delta, delta, _map.get_walkways(), Engine.get_process_frames())
	var moved: Vector3 = global_position - before
	var facing: Vector3 = moved if moved.length() > 0.0001 else _route.get_target() - global_position
	if facing.length() > 0.01:
		_heading = lerp_angle(_heading, atan2(facing.x, facing.z), 1.0 - exp(-TURN_SPEED * delta))
		_figure.rotation.y = _heading
	_figure.position.y = absf(sin(_clock * BOB_STEPS_PER_SECOND * PI)) * BOB_HEIGHT if moved.length() > 0.0001 else 0.0


func _arrive_at_place(snap: bool) -> void:
	_state = State.AT_PLACE
	visible = true
	_figure.position.y = 0.0
	if snap:
		global_position = _stand_point(_place)
	var stay: Array = _settings.get("stay_seconds", DEFAULT_STAY_SECONDS)
	_timer = maxf(_rng.randf_range(float(stay[0]), float(stay[1])), _hold_after_arrival)
	_hold_after_arrival = 0.0
	var towards: Vector3 = _map.get_building_world_centre(_place) - global_position
	if towards.length() > 0.01:
		# Half-turned to the door, half to the street: chatting by the entrance.
		_heading = atan2(-towards.x, -towards.z) + PI * 0.6
		_figure.rotation.y = _heading


func _hide_for_now() -> void:
	_state = State.HIDDEN
	_place = {}
	_route = null
	visible = false
	_timer = RETRY_SECONDS


## A spot just outside [param building]'s door, spread out by slot.
func _stand_point(building: Dictionary) -> Vector3:
	var front: Vector2 = Vector2(_map.get_grid().get_front_direction(building["rotation"]))
	var side: Vector2 = Vector2(-front.y, front.x)
	var spread: float = (float(_slot % STAND_SLOTS) - (STAND_SLOTS - 1) / 2.0) * STAND_SPREAD
	var offset: Vector2 = (front * STAND_DEPTH + side * spread) * PlaceholderArt.CELL_SIZE
	return _map.get_building_door_world(building) + Vector3(offset.x, 0.0, offset.y)


func _on_map_changed() -> void:
	if _state == State.HIDDEN:
		return
	if _place.is_empty() or _map.get_building_at(_place["cell"]) != _place:
		# Their place was moved or removed: start again somewhere else.
		_start_somewhere()
	elif _state == State.WALKING:
		# Re-plan on the new pavements (crossings may have moved).
		var start: Vector2i = _nearest_road(global_position)
		var reachable: bool = start != CityGrid.NO_CELL \
			and not _map.find_path(start, _map.get_building_entrance_cell(_place)).is_empty()
		if not reachable or not _set_route(_place):
			_start_somewhere()


## The road cell under [param world_position] or next to it (NO_CELL if none).
func _nearest_road(world_position: Vector3) -> Vector2i:
	var cell: Vector2i = _map.world_to_cell(world_position)
	if _map.is_road(cell):
		return cell
	for offset: Vector2i in CityGrid.NEIGHBOUR_OFFSETS:
		if _map.is_road(cell + offset):
			return cell + offset
	return CityGrid.NO_CELL


func _create_tag() -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = "NameTag"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = TAG_PIXEL_SIZE
	label.font_size = TAG_FONT_SIZE
	label.outline_size = TAG_OUTLINE_SIZE
	label.font = UiStyle.font("strong")
	label.outline_modulate = TAG_OUTLINE_COLOUR if not UiStyle.is_lantern() else Color("#152d28")
	label.render_priority = TAG_RENDER_PRIORITY
	label.outline_render_priority = TAG_RENDER_PRIORITY - 1
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.position = Vector3.UP * (get_pick_height() + TAG_LIFT)
	label.text = UNMET_TAG
	label.modulate = UNMET_TAG_COLOUR
	return label
