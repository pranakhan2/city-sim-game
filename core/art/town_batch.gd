## Draws every building and road piece of a [CityGrid] with a handful of
## MultiMeshes instead of one node tree per building.
##
## Each distinct look (a building id, or a road piece's connection mask -
## open towards the district edge where a road leaves town - plus the two
## straights with a mid-block zebra, see [Walkways]) has ONE cached merged mesh ([method PlaceholderArt.get_building_mesh] /
## [method PlaceholderArt.get_road_mesh]); every copy of it inside one
## chunk of [constant CHUNK_CELLS] x [constant CHUNK_CELLS] cells is an
## instance of one MultiMeshInstance3D. So a city costs about one draw call
## per look per chunk on screen (plus the shadow pass for looks that cast),
## however many buildings it has, and chunks off screen are culled.
##
## [method rebuild] is cheap enough to call on every map change: it only
## recomputes instance transforms (no vertex work) and re-uploads the
## MultiMeshes whose instances actually changed. Used by [CityView] and
## [MenuBackdrop]; nothing here is pickable (CityMap picks with boxes).
class_name TownBatch
extends Node3D

## Side of a culling chunk in cells. Bigger = fewer draw calls when the
## whole town is on screen; smaller = better culling when zoomed in.
## Measured on the full 24x24 big-city preset: 24 (one chunk) gave ~90
## 3D draws and ~55k triangles, 12 gave ~130 / ~45k, 8 ~170 / ~44k - on
## phones and the web, draw calls cost far more than those triangles.
const CHUNK_CELLS: int = 24

## Group key -> MultiMeshInstance3D, and the transforms it was last given.
var _instances: Dictionary = {}
var _uploaded: Dictionary = {}


## Redraws from [param grid] (a building at [param hidden_origin] is left
## out - it is being moved and its ghost shows it). The grid is centred on
## the world origin, as in the city. [param mid_crossings] (road cell ->
## true) are the straights with a mid-block zebra - pass
## [method Walkways.get_mid_block_cells] so the art matches where people
## cross; null works them out with the data's rule.
func rebuild(grid: CityGrid, hidden_origin: Vector2i = CityGrid.NO_CELL, mid_crossings: Variant = null) -> void:
	if mid_crossings == null:
		var reach: int = int(Walkways.settings_from_data().get("crossing_reach_cells", Walkways.DEFAULTS["crossing_reach_cells"]))
		mid_crossings = Walkways.find_mid_block_crossings(grid, reach)
	var groups: Dictionary = {}
	var meshes: Dictionary = {}
	var shadows: Dictionary = {}
	for building: Dictionary in grid.get_buildings():
		var cell: Vector2i = building["cell"]
		if cell == hidden_origin:
			continue
		var building_id: String = building["id"]
		var look: String
		var transform: Transform3D
		if grid.is_road_building(building_id):
			var mask: int = Walkways.effective_mask(grid, cell)
			var zebra: bool = (mid_crossings as Dictionary).has(cell)
			look = "road|%d|%s" % [mask, zebra]
			if not meshes.has(look):
				meshes[look] = PlaceholderArt.get_road_mesh(mask, zebra)
				shadows[look] = false
			transform = Transform3D(Basis(), _cell_point_to_world(grid, Vector2(cell) + Vector2(0.5, 0.5)))
		else:
			look = "building|" + building_id
			if not meshes.has(look):
				var definition: Dictionary = grid.get_definition(building_id)
				meshes[look] = PlaceholderArt.get_building_mesh(definition)
				shadows[look] = PlaceholderArt.casts_shadow(definition)
			var rotation: int = int(building["rotation"])
			var footprint: Vector2i = grid.get_footprint_size(building_id, rotation)
			transform = Transform3D(Basis(Vector3.UP, CityGrid.normalize_rotation(rotation) * PI / 2.0),
				_cell_point_to_world(grid, Vector2(cell) + Vector2(footprint) / 2.0))
		var chunk: Vector2i = cell / CHUNK_CELLS
		var key: String = "%s@%d,%d" % [look, chunk.x, chunk.y]
		if not groups.has(key):
			groups[key] = {"look": look, "transforms": []}
		groups[key]["transforms"].append(transform)
	for key: String in _instances.keys():
		if not groups.has(key):
			_instances[key].queue_free()
			_instances.erase(key)
			_uploaded.erase(key)
	for key: String in groups:
		var look: String = groups[key]["look"]
		_upload(key, meshes[look], shadows[look], groups[key]["transforms"])


## Number of MultiMeshInstance3D nodes in use (for tests and benchmarks).
func get_batch_count() -> int:
	return _instances.size()


func _upload(key: String, mesh: Mesh, cast_shadows: bool, transforms: Array) -> void:
	if _uploaded.get(key, []) == transforms:
		return
	var instance: MultiMeshInstance3D = _instances.get(key)
	if instance == null:
		instance = MultiMeshInstance3D.new()
		instance.name = key.validate_node_name()
		instance.multimesh = MultiMesh.new()
		instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		instance.multimesh.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		_instances[key] = instance
	var multimesh: MultiMesh = instance.multimesh
	multimesh.instance_count = transforms.size()
	for index: int in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
	_uploaded[key] = transforms


## World position of a point given in cells from the grid's top-left corner.
static func _cell_point_to_world(grid: CityGrid, cell_point: Vector2) -> Vector3:
	var half: Vector2 = Vector2(grid.size) / 2.0
	return Vector3(cell_point.x - half.x, 0.0, cell_point.y - half.y) * PlaceholderArt.CELL_SIZE
