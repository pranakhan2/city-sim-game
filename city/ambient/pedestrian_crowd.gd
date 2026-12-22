## Cosmetic townsfolk strolling round the city (part of [AmbientLife]).
##
## A townsperson steps out of a building (or is already out and about
## when the city opens), walks along the pavement ([Walkways], crossing
## only at zebras and waiting at the kerb for cars) to somewhere nice -
## lingering by a bench, park, fountain or flower bed, or window-shopping
## at a door - a few times, then walks in through the door of a shop or
## home and is gone.
##
## Nobody ever appears, vanishes or changes size in view: people come out
## from behind a front door and go in through one ([member Walker.inside]);
## anywhere else they are only added or taken away where the player can't
## see. The one exception is someone left standing off the roads after the
## player bulldozed them: they fade out ([ActorFade]).
##
## They are deliberately not the family: smaller, muted clothes, hair
## colours the family doesn't use (data/ambient.json), no bubbles, and not
## tappable - nothing in the city picks them. Each is one merged mesh and
## all of them move in one loop ([method step]); no physics, no scripts
## per person. Where to go is decided on the road network
## ([method CityMap.find_path]); the walk itself is a [WalkRoute] from
## [method CityMap.get_walkways], once per leg. On a map change everyone
## out walking re-plans from where they stand (their place vanished: a new
## one; stranded off the roads: they fade out).
class_name PedestrianCrowd
extends Node3D

## What a walk ends in.
enum Goal { ENTER, WINDOW_SHOP, LINGER, WANDER }

## What a person is doing.
enum Activity { COMING_OUT, WALKING, PAUSED, GOING_IN, FADING }

## How far behind a building's front wall someone is completely hidden, and
## how low a building may be to hide them.
const HIDDEN_DEPTH: float = 0.28
const MIN_HIDING_HEIGHT: float = 1.15

## A waypoint counts as reached within this distance.
const ARRIVE_DISTANCE: float = 0.05

## Building looks (data "style") people linger by rather than enter.
const LINGER_STYLES: Array[String] = ["bench", "park", "plaza", "fountain", "flowers"]

## Building categories people go into (homes, shops, fun).
const ENTER_CATEGORIES: Array[String] = ["home", "shop", "fun"]

## Where someone stands by a place: this share of half a cell from the
## entrance road cell's centre towards the building.
const STAND_REACH: float = 0.8

## Random destinations tried before giving up and wandering.
const ROUTE_ATTEMPTS: int = 4

## Cells walked when there is nowhere to go.
const WANDER_CELLS: Vector2i = Vector2i(4, 9)

## Walking speed varies a little per person (+- this share).
const SPEED_VARIATION: float = 0.15

## Walking bob height and steps per second; turning smoothness.
const BOB_HEIGHT: float = 0.035
const BOB_STEPS_PER_SECOND: float = 3.5
const TURN_SMOOTHING: float = 10.0

## People within this distance (world units) of the view count as visible.
const VIEW_MARGIN: float = 1.2

## Fallbacks when data/ambient.json "pedestrians" lacks a value.
const DEFAULTS: Dictionary = {"walk_speed": 1.1, "sidewalk_jitter": 0.05, "scale": 1.0}
const DEFAULT_PAUSE_SECONDS: Array = [3.0, 7.0]
const DEFAULT_WINDOW_SECONDS: Array = [1.0, 2.5]
const DEFAULT_STOPS: Array = [1, 3]

## One townsperson.
class Walker:
	extends RefCounted
	## The visible person.
	var node: MeshInstance3D
	## The walk under way (null while not walking).
	var route: WalkRoute
	## Road cell a wander ends at (CityGrid.NO_CELL otherwise).
	var wander_cell: Vector2i = CityGrid.NO_CELL
	## Where this walk ends and what happens there.
	var destination: Dictionary = {}
	var goal: Goal = Goal.WANDER
	## Direction to face while paused there.
	var facing: Vector3 = Vector3.BACK
	var activity: Activity = Activity.WALKING
	## Where they are hidden behind the door they come out of / go in at.
	var inside: Vector3
	## Seconds left paused / fading.
	var timer: float = 0.0
	## Places still to visit before going in somewhere.
	var stops_left: int = 0
	## How much further out from the road than the walk line this person
	## keeps (so a crowd doesn't walk in single file).
	var lateral: float = 0.0
	var speed: float = 1.0
	var position: Vector3
	var yaw: float = 0.0
	var clock: float = 0.0

var _city_map: CityMap
var _settings: Dictionary = {}
var _rng: RandomNumberGenerator
var _cast_shadows: bool = false
## func(point: Vector3, radius: float) -> bool: can the player see it?
var _can_see: Callable
var _lanes: RoadLanes
var _walkways: Walkways
var _walkers: Array[Walker] = []
var _body_colours: Array[Color] = []
var _hair_colours: Array[Color] = []

## Places by kind: building records with an entrance road cell.
var _enter_places: Array[Dictionary] = []
var _linger_places: Array[Dictionary] = []


## Wires the crowd up. [param settings] is data/ambient.json
## "pedestrians"; [param can_see] as in [method CarTraffic.setup].
func setup(city_map: CityMap, settings: Dictionary, rng: RandomNumberGenerator, cast_shadows: bool, can_see: Callable = Callable()) -> void:
	_city_map = city_map
	_settings = settings
	_rng = rng
	_cast_shadows = cast_shadows
	_can_see = can_see
	for hex: Variant in settings.get("body_colours", ["#8c9aa8"]):
		_body_colours.append(Color.from_string(String(hex), Color.GRAY))
	for hex: Variant in settings.get("hair_colours", ["#6e6a66"]):
		_hair_colours.append(Color.from_string(String(hex), Color(0, 0, 0, 0)))


## Takes the current road network and pavements (after any map change):
## everyone out walking re-plans from where they stand (crossings may have
## moved), a new place if theirs is gone.
func set_lanes(lanes: RoadLanes, walkways: Walkways) -> void:
	_lanes = lanes
	_walkways = walkways
	_rebuild_places()
	for walker: Walker in _walkers:
		if walker.activity == Activity.FADING:
			continue
		if walker.activity == Activity.PAUSED or walker.activity == Activity.GOING_IN:
			if not _is_destination_standing(walker):
				_replan_from_here(walker)
			continue
		if not _is_destination_standing(walker) or not _replan_same_goal(walker):
			_replan_from_here(walker)


## Number of townsfolk (including ones appearing or leaving).
func get_count() -> int:
	return _walkers.size()


## Everyone's feet positions (cars brake for them).
func get_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for walker: Walker in _walkers:
		positions.append(walker.position)
	return positions


## Adds a townsperson. With [param mid_walk] they are already out walking
## somewhere (filling the town before anyone sees it); otherwise they step
## out of a front door - or, in a town without one, start somewhere out of
## view. Returns false if there is nowhere for them.
func spawn(mid_walk: bool) -> bool:
	if _lanes == null or _lanes.get_cell_count() == 0:
		return false
	var walker: Walker = _new_walker()
	var placed: bool = _place_on_road(walker, mid_walk) if mid_walk or _enter_places.is_empty() else _place_at_door(walker)
	if not placed:
		return false
	walker.node = _create_node()
	add_child(walker.node)
	_update_transform(walker, 0.0, true)
	_walkers.append(walker)
	return true


## Removes everyone at once.
func clear() -> void:
	for walker: Walker in _walkers:
		walker.node.queue_free()
	_walkers.clear()


## Moves everyone by [param delta] seconds.
func step(delta: float) -> void:
	for index: int in range(_walkers.size() - 1, -1, -1):
		var walker: Walker = _walkers[index]
		walker.clock += delta
		match walker.activity:
			Activity.COMING_OUT:
				if _walk_straight(walker, _door_step(walker), delta):
					walker.activity = Activity.WALKING
			Activity.WALKING:
				_walk(walker, delta)
			Activity.PAUSED:
				walker.timer -= delta
				if walker.timer <= 0.0:
					_continue_outing(walker)
			Activity.GOING_IN:
				if _walk_straight(walker, walker.inside, delta):
					_remove_at(index)
					continue
			Activity.FADING:
				walker.timer -= delta
				ActorFade.apply(walker.node, walker.timer / ActorFade.SECONDS)
				if walker.timer <= 0.0:
					_remove_at(index)
					continue
		if walker.goal == Goal.WANDER and walker.activity == Activity.WALKING and walker.route.is_finished() and not _is_seen(walker.position):
			_remove_at(index)
			continue
		_update_transform(walker, delta, false)


func _remove_at(index: int) -> void:
	_walkers[index].node.queue_free()
	_walkers.remove_at(index)


func _is_seen(point: Vector3) -> bool:
	return _can_see.is_valid() and bool(_can_see.call(point, VIEW_MARGIN))


# --- Walking -------------------------------------------------------------------------

## Walks in a straight line (through a door); true on arrival.
func _walk_straight(walker: Walker, target: Vector3, delta: float) -> bool:
	var offset: Vector3 = target - walker.position
	offset.y = 0.0
	if offset.length() > 0.01:
		walker.facing = offset.normalized()
	walker.position = walker.position.move_toward(target, walker.speed * delta)
	return walker.position.distance_to(target) < 0.01


## Where the walk along the pavement begins for someone coming out.
func _door_step(walker: Walker) -> Vector3:
	return walker.route.points[0] if walker.route != null and walker.route.is_valid() else walker.position


func _walk(walker: Walker, delta: float) -> void:
	if walker.route == null or walker.route.is_finished():
		_arrive(walker)
		return
	var before: Vector3 = walker.position
	walker.position = walker.route.advance(walker.position, walker.speed * delta, delta, _walkways, Engine.get_process_frames())
	var moved: Vector3 = walker.position - before
	if moved.length() > 0.0001:
		walker.facing = moved.normalized()
	elif walker.route.waiting:
		# Waiting at the kerb: look across the road.
		var across: Vector3 = walker.route.get_target() - walker.position
		if across.length() > 0.01:
			walker.facing = across.normalized()


func _arrive(walker: Walker) -> void:
	match walker.goal:
		Goal.ENTER:
			walker.activity = Activity.GOING_IN
			walker.inside = _inside_point(walker.destination)
		Goal.WANDER:
			# Strolls on until nobody is looking (see step).
			_plan_wander(walker, _nearest_road(walker.position))
		Goal.WINDOW_SHOP:
			_pause(walker, _settings.get("window_shop_seconds", DEFAULT_WINDOW_SECONDS))
		Goal.LINGER:
			_pause(walker, _settings.get("pause_seconds", DEFAULT_PAUSE_SECONDS))


func _pause(walker: Walker, seconds_range: Array) -> void:
	walker.activity = Activity.PAUSED
	walker.timer = _rng.randf_range(float(seconds_range[0]), float(seconds_range[1]))
	var towards: Vector3 = _city_map.get_building_world_centre(walker.destination) - walker.position
	towards.y = 0.0
	if towards.length() > 0.01:
		walker.facing = towards.normalized()


## After a pause: on to the next place, or home/into a shop if it was the last.
func _continue_outing(walker: Walker) -> void:
	walker.stops_left -= 1
	walker.activity = Activity.WALKING
	var start: Vector2i = _city_map.get_building_entrance_cell(walker.destination)
	if start == CityGrid.NO_CELL or not _lanes.is_road(start) or not _plan_leg(walker, start):
		_replan_from_here(walker)


func _fade_out(walker: Walker) -> void:
	walker.activity = Activity.FADING
	walker.timer = ActorFade.SECONDS
	ActorFade.begin(walker.node)


# --- Planning ------------------------------------------------------------------------

## Picks the next place to walk to from road [param start] (reachable by
## road) and plans the pavement walk there from where the walker stands. The last leg (no stops left) always goes into a building.
func _plan_leg(walker: Walker, start: Vector2i) -> bool:
	var final_leg: bool = walker.stops_left <= 0
	var candidates: Array[Dictionary] = []
	candidates.append_array(_enter_places)
	if not final_leg:
		candidates.append_array(_linger_places)
	for _attempt: int in ROUTE_ATTEMPTS:
		if candidates.is_empty():
			break
		var place: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
		if place == walker.destination:
			continue
		var entrance: Vector2i = _city_map.get_building_entrance_cell(place)
		if _city_map.find_path(start, entrance).is_empty():
			continue
		var goal: Goal = _goal_for(place, final_leg)
		var route: WalkRoute = _walkways.route_to_point(walker.position, _stand_point(place, entrance, goal), walker.lateral)
		if not route.is_valid():
			_count_fallback()
			continue
		walker.destination = place
		walker.goal = goal
		walker.wander_cell = CityGrid.NO_CELL
		walker.route = route
		return true
	return _plan_wander(walker, start)


## Nowhere to go in particular: a short random stroll.
func _plan_wander(walker: Walker, start: Vector2i) -> bool:
	if start == CityGrid.NO_CELL:
		return false
	var route: Array[Vector2i] = [start]
	var cell: Vector2i = start
	for _step: int in _rng.randi_range(WANDER_CELLS.x, WANDER_CELLS.y):
		var options: Array[Vector2i] = []
		for offset: Vector2i in CityGrid.NEIGHBOUR_OFFSETS:
			if _lanes.is_road(cell + offset) and (route.size() < 2 or cell + offset != route[route.size() - 2]):
				options.append(cell + offset)
		if options.is_empty():
			break
		cell = options[_rng.randi_range(0, options.size() - 1)]
		route.append(cell)
	var walk: WalkRoute = _walkways.route_to_cell(walker.position, cell, walker.lateral)
	if not walk.is_valid():
		_count_fallback()
		return false
	walker.destination = {}
	walker.goal = Goal.WANDER
	walker.wander_cell = cell
	walker.route = walk
	return true


func _goal_for(place: Dictionary, final_leg: bool) -> Goal:
	if _linger_places.has(place):
		return Goal.LINGER
	return Goal.ENTER if final_leg else Goal.WINDOW_SHOP


## Where the walk to [param place] ends: its door to go in, or the
## pavement in front of it to linger / look in the window.
func _stand_point(place: Dictionary, entrance: Vector2i, goal: Goal) -> Vector3:
	var towards: Vector3 = Vector3.ZERO
	for offset: Vector2i in CityGrid.NEIGHBOUR_OFFSETS:
		if _city_map.get_building_at(entrance + offset) == place:
			towards = Vector3(offset.x, 0.0, offset.y)
			break
	var stand: Vector3 = _city_map.cell_to_world(entrance) + towards * PlaceholderArt.CELL_SIZE / 2.0 * STAND_REACH
	if goal == Goal.ENTER:
		return _city_map.get_building_door_world(place)
	return _city_map.get_walkways().keep_off_bays(stand)


## A point behind the front door of [param place], out of sight.
func _inside_point(place: Dictionary) -> Vector3:
	var door: Vector3 = _city_map.get_building_door_world(place)
	var inwards: Vector2i = -CityGrid.get_front_direction(int(place["rotation"]))
	var footprint: Array = _city_map.get_definition(place).get("footprint", [1, 1])
	var to_wall: float = float(footprint[1]) * PlaceholderArt.CELL_SIZE * (1.0 - PlaceholderArt.BUILDING_FOOTPRINT_FILL) / 2.0
	return door + Vector3(inwards.x, 0.0, inwards.y) * (to_wall + HIDDEN_DEPTH)


## True if people can walk in and out of [param place] through its front
## door: the door is by the road and the building is big enough to hide them.
func _has_usable_door(place: Dictionary, entrance: Vector2i) -> bool:
	if float(_city_map.get_definition(place).get("height", 0.0)) < MIN_HIDING_HEIGHT:
		return false
	return _city_map.get_building_door_world(place).distance_to(_city_map.cell_to_world(entrance)) <= PlaceholderArt.CELL_SIZE * 0.75


## True if the walker's place (if any) is still where it was.
func _is_destination_standing(walker: Walker) -> bool:
	if walker.destination.is_empty():
		return walker.wander_cell == CityGrid.NO_CELL or _lanes.is_road(walker.wander_cell)
	return _city_map.get_building_at(walker.destination["cell"]) == walker.destination


## After a map change: the same place, on the new pavements. False if
## there is no way there any more.
func _replan_same_goal(walker: Walker) -> bool:
	var route: WalkRoute
	if walker.destination.is_empty():
		if walker.wander_cell == CityGrid.NO_CELL:
			return false
		route = _walkways.route_to_cell(walker.position, walker.wander_cell, walker.lateral)
	else:
		var entrance: Vector2i = _city_map.get_building_entrance_cell(walker.destination)
		var here: Vector2i = _nearest_road(walker.position)
		if entrance == CityGrid.NO_CELL or here == CityGrid.NO_CELL or _city_map.find_path(here, entrance).is_empty():
			return false
		route = _walkways.route_to_point(walker.position, _stand_point(walker.destination, entrance, walker.goal), walker.lateral)
	if not route.is_valid():
		return false
	walker.route = route
	return true


func _count_fallback() -> void:
	Walkways.stats["fallback_routes"] = int(Walkways.stats["fallback_routes"]) + 1


## After a map change broke the plan: walk on from the nearest road, or
## fade out when stranded off the roads.
func _replan_from_here(walker: Walker) -> void:
	var here: Vector2i = _nearest_road(walker.position)
	walker.activity = Activity.WALKING
	if here == CityGrid.NO_CELL or not _plan_leg(walker, here):
		_fade_out(walker)


func _nearest_road(world_position: Vector3) -> Vector2i:
	var cell: Vector2i = _city_map.world_to_cell(world_position)
	if _lanes.is_road(cell):
		return cell
	for offset: Vector2i in CityGrid.NEIGHBOUR_OFFSETS:
		if _lanes.is_road(cell + offset):
			return cell + offset
	return CityGrid.NO_CELL


func _rebuild_places() -> void:
	_enter_places.clear()
	_linger_places.clear()
	for building: Dictionary in _city_map.get_buildings():
		var definition: Dictionary = _city_map.get_definition(building)
		var entrance: Vector2i = _city_map.get_building_entrance_cell(building)
		if entrance == CityGrid.NO_CELL or not _lanes.is_road(entrance):
			continue
		if LINGER_STYLES.has(String(definition.get("style", ""))):
			_linger_places.append(building)
		elif ENTER_CATEGORIES.has(String(definition.get("category", ""))) and _has_usable_door(building, entrance):
			_enter_places.append(building)


# --- Appearing ---------------------------------------------------------------------

func _new_walker() -> Walker:
	var walker: Walker = Walker.new()
	var stops: Array = _settings.get("stops_per_outing", DEFAULT_STOPS)
	walker.stops_left = _rng.randi_range(int(stops[0]), int(stops[1]))
	walker.lateral = _rng.randf_range(0.0, _value("sidewalk_jitter"))
	walker.speed = _value("walk_speed") * (1.0 + _rng.randf_range(-SPEED_VARIATION, SPEED_VARIATION))
	walker.clock = _rng.randf() * 10.0
	return walker


## Steps out of a random building's door, from inside.
func _place_at_door(walker: Walker) -> bool:
	var home: Dictionary = _enter_places[_rng.randi_range(0, _enter_places.size() - 1)]
	var entrance: Vector2i = _city_map.get_building_entrance_cell(home)
	walker.destination = home
	walker.position = _stand_point(home, entrance, Goal.ENTER)
	if not _plan_leg(walker, entrance):
		return false
	walker.position = _inside_point(home)
	walker.facing = (_stand_point(home, entrance, Goal.ENTER) - walker.position).normalized()
	walker.activity = Activity.COMING_OUT
	return true


## Already walking, somewhere random on the roads - unless
## [param may_be_seen], only where the player can't see it.
func _place_on_road(walker: Walker, may_be_seen: bool) -> bool:
	var cells: Array[Vector2i] = _lanes.get_cells()
	var start: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
	walker.position = _walkways.get_corner_point(start, _rng.randi_range(0, RoadLanes.DIRECTION_COUNT - 1))
	if not may_be_seen and _is_seen(walker.position):
		return false
	return _plan_leg(walker, start)


func _create_node() -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Townsperson"
	node.mesh = PlaceholderArt.create_townsperson_mesh(
		_body_colours[_rng.randi_range(0, _body_colours.size() - 1)],
		_hair_colours[_rng.randi_range(0, _hair_colours.size() - 1)])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _update_transform(walker: Walker, delta: float, snap: bool) -> void:
	var wanted_yaw: float = atan2(walker.facing.x, walker.facing.z)
	walker.yaw = wanted_yaw if snap else lerp_angle(walker.yaw, wanted_yaw, 1.0 - exp(-TURN_SMOOTHING * delta))
	var bob: float = 0.0
	if walker.activity != Activity.PAUSED and walker.activity != Activity.FADING:
		bob = absf(sin(walker.clock * BOB_STEPS_PER_SECOND * PI)) * BOB_HEIGHT
	walker.node.transform = Transform3D(Basis(Vector3.UP, walker.yaw).scaled(Vector3.ONE * _value("scale")), walker.position + Vector3.UP * bob)


func _value(key: String) -> float:
	return float(_settings.get(key, DEFAULTS[key]))
