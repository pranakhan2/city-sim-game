## Ambient life for the city: cosmetic cars ([CarTraffic]) and townsfolk
## ([PedestrianCrowd]) that make a growing town feel lived in.
##
## Created by city.gd. How many there are follows the city's size
## ([AmbientPopulation], tuning in data/ambient.json): a new town with one
## house and a short road has a parked car and the odd drive; a grown one
## bustles. When the city opens the town is filled straight away (cars
## parked and on their way, people out and about); after that cars come and
## go between parking bays and the roads out of town, people between front
## doors. Nobody ever appears, vanishes or changes size in view: see
## [CarTraffic] and [PedestrianCrowd].
##
## Purely decoration: nothing is saved (every visit repopulates), nothing
## is pickable or collides, and build mode carries on around it. On
## [signal CityMap.map_changed] the road network is re-read and everyone
## finds a new way (someone whose very road is gone fades out).
## All movement happens in [method _process] here, one loop per kind.
class_name AmbientLife
extends Node3D

## data/ambient.json table.
const AMBIENT_TABLE: String = "ambient"

## Fallbacks when the data lacks a value.
const DEFAULT_SPAWN_INTERVAL: float = 1.2
const DEFAULT_VISITOR_PERIOD: float = 40.0

## Most extra arrivals added per spawn check (keeps a big jump in target -
## e.g. after placing a long road - from popping in all at once).
const MAX_SPAWNS_PER_CHECK: int = 2

var _city_map: CityMap
var _people_source: Callable
var _settings: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _traffic: CarTraffic
var _crowd: PedestrianCrowd
var _enabled: bool = true
var _spawn_timer: float = 0.0
var _car_target: float = 0.0
var _parked_target: int = 0
var _pedestrian_target: float = 0.0
var _refresh_queued: bool = false


## Starts the ambient life over [param city_map]. [param people_source]
## returns the household's and neighbours' world positions
## (Array[Vector3]) for [method get_people_positions] (tools); it may be an
## empty Callable. Cars don't need it: everyone on foot keeps to the
## pavement and claims zebra crossings through [method CityMap.get_walkways].
func setup(city_map: CityMap, people_source: Callable = Callable()) -> void:
	_city_map = city_map
	add_to_group(&"ambient_life")  # AudioManager's ambience finds the cars here (AmbiencePlayer).
	_people_source = people_source
	_settings = GameData.get_table(AMBIENT_TABLE)
	_enabled = bool(_settings.get("enabled", true))
	_rng.randomize()
	var cast_shadows: bool = bool(_settings.get("cast_shadows", false))
	_traffic = CarTraffic.new()
	_traffic.name = "Cars"
	add_child(_traffic)
	_traffic.setup(_settings.get("cars", {}), _rng, cast_shadows, _can_see)
	_crowd = PedestrianCrowd.new()
	_crowd.name = "Townsfolk"
	add_child(_crowd)
	_crowd.setup(city_map, _settings.get("pedestrians", {}), _rng, cast_shadows, _can_see)
	_city_map.map_changed.connect(_queue_refresh)
	EventBus.city_level_changed.connect(_queue_refresh.unbind(1))
	_refresh()
	_fill_town()


## Turns ambient life on or off (off clears the streets at once).
func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_traffic.clear()
		_crowd.clear()
	else:
		_fill_town()


## Current number of cars (parked ones included).
func get_car_count() -> int:
	return _traffic.get_count()


## Current number of cars out on the road.
func get_driving_car_count() -> int:
	return _traffic.get_driving_count()


## Current number of townsfolk.
func get_pedestrian_count() -> int:
	return _crowd.get_count()


## Population targets right now ({"cars": float (on the road),
## "parked_cars": int, "pedestrians": float}).
func get_targets() -> Dictionary:
	return {"cars": _car_target, "parked_cars": _parked_target, "pedestrians": _pedestrian_target}


## World positions of every car out on the road (the pass-by sound; tools).
func get_car_positions() -> Array[Vector3]:
	return _traffic.get_positions()


## World positions of every townsperson (tools / tests).
func get_pedestrian_positions() -> Array[Vector3]:
	return _crowd.get_positions()


## Everyone on foot: townsfolk plus the household and neighbours (tools).
func get_people_positions() -> Array[Vector3]:
	var people: Array[Vector3] = _crowd.get_positions()
	if _people_source.is_valid():
		people.append_array(_people_source.call())
	return people


## Every car's footprint (see [method CarTraffic.get_footprints]; tools).
func get_car_footprints() -> Array[Dictionary]:
	return _traffic.get_footprints()


func _process(delta: float) -> void:
	if not _enabled:
		return
	_crowd.step(delta)
	_traffic.step(delta)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = float(_settings.get("spawn_interval_seconds", DEFAULT_SPAWN_INTERVAL))
		_top_up()


## Fills the town to its target at once, before anyone sees it.
func _fill_town() -> void:
	if not _enabled:
		return
	_traffic.fill(floori(_car_target), _parked_target)
	for _attempt: int in floori(_pedestrian_target) * 2:
		if _crowd.get_count() >= floori(_pedestrian_target):
			break
		_crowd.spawn(true)


## Someone sets off when fewer than the target are out and about (now and
## then when the target is only a fraction), and parked cars are evened out.
func _top_up() -> void:
	var interval: float = float(_settings.get("spawn_interval_seconds", DEFAULT_SPAWN_INTERVAL))
	var visitor_period: float = float(_settings.get("visitor_period_seconds", DEFAULT_VISITOR_PERIOD))
	if AmbientPopulation.should_spawn(_traffic.get_driving_count(), _car_target, _rng.randf(), interval, visitor_period):
		_traffic.start_trip()
	_traffic.keep_parked(_parked_target)
	for _spawn: int in MAX_SPAWNS_PER_CHECK:
		if AmbientPopulation.should_spawn(_crowd.get_count(), _pedestrian_target, _rng.randf(), interval, visitor_period):
			_crowd.spawn(false)


## True if something of size [param radius] at [param point] is in the
## camera's view right now (buildings in between don't count as hiding it).
func _can_see(point: Vector3, radius: float) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return false
	for plane: Plane in camera.get_frustum():
		if plane.distance_to(point) > radius:
			return false
	return true


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


## Re-reads the roads and works out the population targets.
func _refresh() -> void:
	_refresh_queued = false
	var lanes: RoadLanes = RoadLanes.from_grid(_city_map.get_grid())
	var walkways: Walkways = _city_map.get_walkways()
	_traffic.set_lanes(lanes, walkways)
	_crowd.set_lanes(lanes, walkways)
	var connected: int = _count_connected_buildings()
	_car_target = AmbientPopulation.target(_settings.get("cars", {}), lanes.get_cell_count(), connected, GameState.city_level)
	_parked_target = AmbientPopulation.parked_target(_settings.get("cars", {}), _traffic.get_bay_count())
	_pedestrian_target = AmbientPopulation.target(_settings.get("pedestrians", {}), lanes.get_cell_count(), connected, GameState.city_level)


## Buildings that need a road and have one (decorations don't count).
func _count_connected_buildings() -> int:
	var count: int = 0
	var grid: CityGrid = _city_map.get_grid()
	for building: Dictionary in _city_map.get_buildings():
		if grid.needs_road(building) and grid.is_connected_to_road(building):
			count += 1
	return count
