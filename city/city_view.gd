## Draws the city from [CityMap]: the district ground, every building, road
## pieces that join their neighbours, and a "!" over buildings that need a
## road but have none (play buildings show that on their badge instead).
##
## Purely a view - it never changes the map. It redraws (at most once per
## frame) whenever the map emits [signal CityMap.map_changed]. All meshes
## come from PlaceholderArt so real art can be swapped in there.
##
## Batched for phones and the web: the ground is one mesh, and buildings
## and roads are drawn by a [TownBatch] (one MultiMesh per look per chunk),
## so neither draw calls nor redraw time grow with every building placed.
## There are no per-building nodes; taps pick with CityMap's boxes.
class_name CityView
extends Node3D

## Colour of the land around the buildable district (darker, so the edge is clear).
const OUTSKIRTS_COLOUR: Color = Color(0.42, 0.62, 0.36)

## Extra cells of outskirts drawn around the district on every side.
const OUTSKIRTS_MARGIN_CELLS: int = 30

## Outskirts sit this far below the district tiles so the two never flicker.
const OUTSKIRTS_DROP: float = 0.02

## How far above a building's top the warning marker floats.
const WARNING_ICON: String = "warning"
const WARNING_MARKER_GAP: float = 0.5

## Extra height for buildings with a pitched roof or canopy above "height".
const ROOF_ALLOWANCE: float = 0.6

var _city_map: CityMap
var _batch: TownBatch
var _road_extras: RoadExtras
var _markers_root: Node3D
var _redraw_queued: bool = false

## Building origin -> its warning marker, kept between redraws.
var _warning_markers: Dictionary = {}

## Origin of a building not to draw (it is being moved and the ghost shows it).
var _hidden_origin: Vector2i = CityGrid.NO_CELL


## Connects the view to [param city_map] and draws it. Call once, after
## both are in the tree.
func setup(city_map: CityMap) -> void:
	_city_map = city_map
	_build_ground()
	_batch = TownBatch.new()
	_batch.name = "Buildings"
	add_child(_batch)
	_road_extras = RoadExtras.new()
	_road_extras.name = "RoadExtras"
	add_child(_road_extras)
	_markers_root = Node3D.new()
	_markers_root.name = "WarningMarkers"
	add_child(_markers_root)
	_city_map.map_changed.connect(_queue_redraw)
	redraw()


## Brings every building visual up to date now (normally done
## automatically, deferred, after a map change).
func redraw() -> void:
	_redraw_queued = false
	_batch.rebuild(_city_map.get_grid(), _hidden_origin, _city_map.get_walkways().get_mid_block_cells())
	_road_extras.rebuild(_city_map.get_walkways())
	_update_warning_markers()


## Hides the building whose origin is [param origin] (while it is being
## moved); pass [constant CityGrid.NO_CELL] to show everything again.
func set_hidden_origin(origin: Vector2i) -> void:
	_hidden_origin = origin
	_queue_redraw()


func _queue_redraw() -> void:
	if _redraw_queued:
		return
	_redraw_queued = true
	redraw.call_deferred()


func _build_ground() -> void:
	var district: Vector2i = _city_map.get_district_size()
	add_child(PlaceholderArt.create_ground(district))
	var outskirts_cells: Vector2 = Vector2(district + Vector2i.ONE * OUTSKIRTS_MARGIN_CELLS * 2)
	var outskirts_size: Vector3 = Vector3(outskirts_cells.x * PlaceholderArt.CELL_SIZE, PlaceholderArt.GROUND_TILE_THICKNESS, outskirts_cells.y * PlaceholderArt.CELL_SIZE)
	var outskirts: MeshInstance3D = PlaceholderArt.create_box(outskirts_size, OUTSKIRTS_COLOUR)
	outskirts.name = "Outskirts"
	outskirts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outskirts.position.y = -PlaceholderArt.GROUND_TILE_THICKNESS / 2.0 - OUTSKIRTS_DROP
	add_child(outskirts)


## A warning sign over each building that needs a road but has none. Play
## buildings show "no road" on their floating badge instead
## ([MinigameMarkers]), so there is never a sign on top of a badge.
func _update_warning_markers() -> void:
	var wanted: Dictionary = {}
	for building: Dictionary in _city_map.get_buildings():
		if _needs_warning(building):
			var height: float = float(_city_map.get_definition(building).get("height", PlaceholderArt.DEFAULT_BUILDING_HEIGHT))
			wanted[building["cell"]] = _city_map.get_building_world_centre(building) + Vector3.UP * (height + ROOF_ALLOWANCE + WARNING_MARKER_GAP)
	for origin: Vector2i in _warning_markers.keys():
		if not wanted.has(origin):
			_warning_markers[origin].queue_free()
			_warning_markers.erase(origin)
	for origin: Vector2i in wanted:
		if not _warning_markers.has(origin):
			var warning: WorldTag = WorldTag.new(WorldTag.Priority.WARNING)
			warning.icon_name = WARNING_ICON
			_warning_markers[origin] = warning
			_markers_root.add_child(_warning_markers[origin])
		_warning_markers[origin].position = wanted[origin]


func _needs_warning(building: Dictionary) -> bool:
	if building["cell"] == _hidden_origin or _city_map.get_grid().is_road_building(building["id"]):
		return false
	return not _city_map.is_connected_to_road(building) and not PlaceholderArt.is_play_building(_city_map.get_definition(building))


## Y rotation (radians) of a building visual for [param rotation] quarter
## turns. Matches CityGrid.FRONT_DIRECTIONS (0 = door faces +z).
static func building_rotation_radians(rotation: int) -> float:
	return CityGrid.normalize_rotation(rotation) * PI / 2.0
