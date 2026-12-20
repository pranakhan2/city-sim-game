## Draws the city from [CityMap]: the district ground, every building, road
## pieces that join their neighbours, and a "!" over buildings that need a
## road but have none (play buildings show that on their badge instead).
##
## Purely a view - it never changes the map. It redraws (at most once per
## frame) whenever the map emits [signal CityMap.map_changed]. All meshes
## come from PlaceholderArt so real art can be swapped in there.
class_name CityView
extends Node3D

## Colour of the land around the buildable district (darker, so the edge is clear).
const OUTSKIRTS_COLOUR: Color = Color(0.42, 0.62, 0.36)

## Extra cells of outskirts drawn around the district on every side.
const OUTSKIRTS_MARGIN_CELLS: int = 30

## Outskirts sit this far below the district tiles so the two never flicker.
const OUTSKIRTS_DROP: float = 0.02

## How far above a building's top the warning marker floats.
const WARNING_MARKER_GAP: float = 0.5

## Extra height for buildings with a pitched roof or canopy above "height".
const ROOF_ALLOWANCE: float = 0.6

var _city_map: CityMap
var _buildings_root: Node3D
var _redraw_queued: bool = false

## Origin of a building not to draw (it is being moved and the ghost shows it).
var _hidden_origin: Vector2i = CityGrid.NO_CELL


## Connects the view to [param city_map] and draws it. Call once, after
## both are in the tree.
func setup(city_map: CityMap) -> void:
	_city_map = city_map
	_build_ground()
	_buildings_root = Node3D.new()
	_buildings_root.name = "Buildings"
	add_child(_buildings_root)
	_city_map.map_changed.connect(_queue_redraw)
	redraw()


## Rebuilds every building visual now (normally done automatically).
func redraw() -> void:
	_redraw_queued = false
	for child: Node in _buildings_root.get_children():
		child.queue_free()
	for building: Dictionary in _city_map.get_buildings():
		if building["cell"] != _hidden_origin:
			_buildings_root.add_child(_create_visual(building))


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
	outskirts.position.y = -PlaceholderArt.GROUND_TILE_THICKNESS / 2.0 - OUTSKIRTS_DROP
	add_child(outskirts)


func _create_visual(building: Dictionary) -> Node3D:
	var cell: Vector2i = building["cell"]
	if _city_map.get_grid().is_road_building(building["id"]):
		var road: Node3D = PlaceholderArt.create_road_piece(_city_map.get_grid().get_road_neighbour_mask(cell))
		road.position = _city_map.cell_to_world(cell)
		return road
	var visual: Node3D = PlaceholderArt.create_building(building["id"])
	visual.position = _city_map.get_building_world_centre(building)
	visual.rotation.y = building_rotation_radians(building["rotation"])
	# Play buildings show "no road" on their floating badge instead
	# ([MinigameMarkers]), so there is never a "!" on top of a badge.
	if not _city_map.is_connected_to_road(building) and not PlaceholderArt.is_play_building(_city_map.get_definition(building)):
		var marker: Node3D = PlaceholderArt.create_warning_marker()
		var height: float = float(_city_map.get_definition(building).get("height", PlaceholderArt.DEFAULT_BUILDING_HEIGHT))
		marker.position.y = height + ROOF_ALLOWANCE + WARNING_MARKER_GAP
		visual.add_child(marker)
	return visual


## Y rotation (radians) of a building visual for [param rotation] quarter
## turns. Matches CityGrid.FRONT_DIRECTIONS (0 = door faces +z).
static func building_rotation_radians(rotation: int) -> float:
	return CityGrid.normalize_rotation(rotation) * PI / 2.0
