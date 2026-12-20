## The main menu's living backdrop: a small 3D town under a soft sky, seen
## from a camera that slowly circles it.
##
## Shows the player's own city (read-only) when their save has enough
## buildings ([code]own_city_min_buildings[/code] in data/main_menu.json),
## otherwise a fixed little island town with the family strolling down
## the high street. Both are built from building records with [CityGrid]
## (node-free: footprints, road joins) and [PlaceholderArt] meshes, the
## same way the city view draws them - but nothing here is connected to
## the city's systems, so the menu can never change the save.
##
## The menu tells the backdrop which part of the screen is free of UI
## ([method frame_area]); the camera then zooms and shifts so the town sits
## in that space. Cheap enough for phones and the single-threaded web
## build: the town is batched like the city ([TownBatch]: one MultiMesh per
## look), the ground is one mesh, one shadowed light, no post effects.
class_name MenuBackdrop
extends Node3D

## Data table with the backdrop's tuning and diorama layout.
const SETTINGS_TABLE: String = "main_menu"
## City tuning (district size of the player's city).
const CITY_TABLE: String = "city"
## Starting family (member colours for the strolling family).
const FAMILY_TABLE: String = "family"
## District size used if city.json has none.
const DEFAULT_DISTRICT_SIZE: Vector2i = Vector2i(24, 24)

# --- Look ----------------------------------------------------------------------------
## Background and fog colour: a soft, nearly neutral haze. It also tints
## the faint edge highlights on roofs, so it must not be strongly coloured.
const HAZE_COLOUR: Color = Color(0.86, 0.87, 0.9)
const AMBIENT_COLOUR: Color = Color(0.82, 0.85, 0.95)
const AMBIENT_ENERGY: float = 0.38
const FOG_DENSITY: float = 0.003
const SUN_COLOUR: Color = Color(1.0, 0.93, 0.82)
const SUN_ENERGY: float = 0.72
const SUN_ROTATION_DEGREES: Vector3 = Vector3(-52, -40, 0)
const SHADOW_MAX_DISTANCE: float = 80.0
const SHADOW_BLUR: float = 1.5

## Island diorama: water, beach ring, earth and grass colours and sizes.
const WATER_COLOUR: Color = Color(0.3, 0.56, 0.76)
const WATER_SIZE: float = 600.0
const WATER_LEVEL: float = -0.55
const SAND_COLOUR: Color = Color(0.94, 0.87, 0.7)
const SAND_EXTRA_RADIUS: float = 1.1
const SAND_HEIGHT: float = 0.2
const EARTH_COLOUR: Color = Color(0.6, 0.45, 0.32)
const EARTH_HEIGHT: float = 0.9
const GRASS_HEIGHT: float = 0.3
const ISLAND_SEGMENTS: int = 48

## Land around the player's district (as in the city view).
const OUTSKIRTS_COLOUR: Color = Color(0.42, 0.62, 0.36)
const OUTSKIRTS_MARGIN_CELLS: int = 30
const OUTSKIRTS_DROP: float = 0.02

## Framing: tallest thing in town (world units, for fitting the view), the
## smallest radius ever framed, and how quickly the camera eases to a new
## framing after the layout changes (per second).
const TOWN_HEIGHT_ALLOWANCE: float = 3.0
const MIN_FRAMED_RADIUS: float = 8.0
const FRAMING_EASE_SPEED: float = 4.0

## Strolling family: step bounce height and steps per world unit walked.
const STEP_BOUNCE: float = 0.06
const STEPS_PER_UNIT: float = 2.2
## Small distance used to find the walking direction along the loop.
const FACING_LOOKAHEAD: float = 0.05

var _settings: Dictionary = {}
var _camera: Camera3D
var _yaw_degrees: float = 0.0
var _time: float = 0.0
## Centre and radius of the town on the ground (what the camera frames).
var _focus_centre: Vector3 = Vector3.ZERO
var _focus_radius: float = MIN_FRAMED_RADIUS
## Current and wanted camera distance / screen offsets (eased between).
var _distance: float = 0.0
var _target_distance: float = 0.0
var _offset: Vector2 = Vector2.ZERO
var _target_offset: Vector2 = Vector2.ZERO
var _has_framing: bool = false
var _showing_own_city: bool = false

## Strolling family members and their loop (world points, closed).
var _walkers: Array[Node3D] = []
var _stroll_points: PackedVector3Array = PackedVector3Array()
var _stroll_length: float = 0.0
var _stroll_speed: float = 0.0
var _stroll_spacing: float = 0.0


func _ready() -> void:
	_settings = GameData.get_table(SETTINGS_TABLE)
	_yaw_degrees = float(_camera_setting("start_yaw_degrees", 0.0))
	_build_environment()
	_build_camera()
	rebuild()


## Rebuilds the town: the player's city if the save has enough of one,
## otherwise the diorama. Call after the save changes (e.g. reset).
func rebuild() -> void:
	for child: Node in get_children():
		if child.is_in_group(&"menu_town"):
			child.queue_free()
	_walkers.clear()
	var town: Node3D = Node3D.new()
	town.name = "Town"
	town.add_to_group(&"menu_town")
	add_child(town)
	_showing_own_city = _should_show_own_city()
	if _showing_own_city:
		_build_own_city(town)
	else:
		_build_diorama(town)
	_has_framing = false


## True when the backdrop shows the player's own city.
func is_showing_own_city() -> bool:
	return _showing_own_city


## Frames the town inside [param area] (viewport pixels): the part of the
## screen the menu leaves uncovered. Eases there unless this is the first call.
func frame_area(area: Rect2) -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var half_fov: float = deg_to_rad(_camera.fov) / 2.0
	var aspect: float = viewport_size.x / viewport_size.y
	var tilt: float = deg_to_rad(float(_camera_setting("tilt_degrees", 35.0)))
	var margin: float = float(_camera_setting("fit_margin", 1.0))
	# The town is a flat disc seen from above at an angle: its on-screen
	# height is its depth foreshortened plus its buildings standing up.
	var half_height_world: float = _focus_radius * sin(tilt) + TOWN_HEIGHT_ALLOWANCE * cos(tilt)
	var share: Vector2 = area.size / viewport_size
	var distance_for_height: float = half_height_world / (tan(half_fov) * share.y)
	var distance_for_width: float = _focus_radius / (tan(half_fov) * aspect * share.x)
	_target_distance = maxf(distance_for_height, distance_for_width) * margin
	# Shift the view so the town's centre lands in the middle of the area.
	var centre_ndc: Vector2 = Vector2(area.get_center().x / viewport_size.x * 2.0 - 1.0, 1.0 - area.get_center().y / viewport_size.y * 2.0)
	var half_extent: Vector2 = Vector2(tan(half_fov) * aspect, tan(half_fov)) * _target_distance
	_target_offset = -centre_ndc * half_extent
	if not _has_framing:
		_distance = _target_distance
		_offset = _target_offset
		_has_framing = true


func _process(delta: float) -> void:
	_time += delta
	_yaw_degrees += float(_camera_setting("orbit_degrees_per_second", 0.0)) * delta
	var ease_weight: float = clampf(delta * FRAMING_EASE_SPEED, 0.0, 1.0)
	_distance = lerpf(_distance, _target_distance, ease_weight)
	_offset = _offset.lerp(_target_offset, ease_weight)
	_update_camera()
	_update_walkers()


# --- Scene setup ----------------------------------------------------------------------

func _build_environment() -> void:
	# A plain background colour, not a sky: the camera looks down at the
	# town and never sees the horizon, and a sky would add reflections
	# (bright fringes on roof edges) and cost fill rate on phones.
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = HAZE_COLOUR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT_COLOUR
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# Faint depth fog melts the far water into the haze colour.
	environment.fog_enabled = true
	environment.fog_light_color = HAZE_COLOUR
	environment.fog_density = FOG_DENSITY
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = SUN_COLOUR
	sun.light_energy = SUN_ENERGY
	sun.rotation_degrees = SUN_ROTATION_DEGREES
	sun.shadow_enabled = true
	sun.shadow_blur = SHADOW_BLUR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = SHADOW_MAX_DISTANCE
	add_child(sun)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = float(_camera_setting("fov_degrees", 40.0))
	add_child(_camera)
	_camera.make_current()


func _update_camera() -> void:
	var sway: float = float(_camera_setting("sway_degrees", 0.0)) * sin(_time * TAU / maxf(float(_camera_setting("sway_period_seconds", 1.0)), 0.01))
	var tilt: float = deg_to_rad(float(_camera_setting("tilt_degrees", 35.0)) + sway)
	var yaw: float = deg_to_rad(_yaw_degrees)
	var direction: Vector3 = Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	_camera.position = _focus_centre + direction * _distance
	_camera.look_at(_focus_centre, Vector3.UP)
	_camera.h_offset = _offset.x
	_camera.v_offset = _offset.y


# --- Towns ----------------------------------------------------------------------------

func _should_show_own_city() -> bool:
	if not SaveManager.has_save():
		return false
	var needed: int = int(_settings.get("own_city_min_buildings", 0))
	var count: int = 0
	for building: Dictionary in GameState.buildings:
		var definition: Dictionary = GameData.get_building(String(building.get("id", "")))
		if String(definition.get("category", "")) != CityGrid.ROAD_CATEGORY:
			count += 1
	return needed > 0 and count >= needed


## The player's city exactly as saved, on its district ground.
func _build_own_city(town: Node3D) -> void:
	var district: Vector2i = _read_size(GameData.get_table(CITY_TABLE).get("district_size", []), DEFAULT_DISTRICT_SIZE)
	var grid: CityGrid = CityGrid.new(district, _definitions_by_id())
	for building: Dictionary in GameState.buildings:
		_add_record(grid, String(building.get("id", "")), building.get("cell", Vector2i.ZERO), int(building.get("rotation", 0)))
	town.add_child(PlaceholderArt.create_ground(district))
	var outskirts_cells: Vector2 = Vector2(district + Vector2i.ONE * OUTSKIRTS_MARGIN_CELLS * 2)
	var outskirts: MeshInstance3D = PlaceholderArt.create_box(Vector3(outskirts_cells.x, PlaceholderArt.GROUND_TILE_THICKNESS, outskirts_cells.y) * Vector3(PlaceholderArt.CELL_SIZE, 1.0, PlaceholderArt.CELL_SIZE), OUTSKIRTS_COLOUR)
	outskirts.position.y = -PlaceholderArt.GROUND_TILE_THICKNESS / 2.0 - OUTSKIRTS_DROP
	outskirts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(outskirts)
	_add_building_visuals(town, grid)
	_frame_buildings(grid)


## The fixed island town from data/main_menu.json, with the family strolling.
func _build_diorama(town: Node3D) -> void:
	var diorama: Dictionary = _settings.get("diorama", {})
	var grid_size: Vector2i = _read_size(diorama.get("grid_size", []), Vector2i(12, 12))
	var grid: CityGrid = CityGrid.new(grid_size, _definitions_by_id())
	for road: Variant in diorama.get("roads", []):
		if road is Dictionary:
			for cell: Vector2i in _straight_run(_read_cell(road.get("from")), _read_cell(road.get("to"))):
				# Crossing runs share their junction cell.
				if not grid.is_road(cell):
					_add_record(grid, "road", cell, 0)
	for entry: Variant in diorama.get("buildings", []):
		if entry is Dictionary:
			_add_record(grid, String(entry.get("id", "")), _read_cell(entry.get("cell")), int(entry.get("rotation", 0)))
	var island_radius: float = float(diorama.get("island_radius_cells", 6.0)) * PlaceholderArt.CELL_SIZE
	_build_island(town, island_radius)
	_add_building_visuals(town, grid)
	_focus_centre = Vector3.ZERO
	_focus_radius = island_radius
	_build_stroll(town, diorama.get("stroll", {}), grid_size)


## Water to the horizon, a sandy beach ring, and a grass-topped disc of earth.
func _build_island(town: Node3D, radius: float) -> void:
	var water_mesh: PlaneMesh = PlaneMesh.new()
	water_mesh.size = Vector2.ONE * WATER_SIZE
	var water: MeshInstance3D = MeshInstance3D.new()
	water.mesh = water_mesh
	water.material_override = PlaceholderArt.get_material(WATER_COLOUR)
	water.position.y = WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(water)
	town.add_child(_disc(radius + SAND_EXTRA_RADIUS, SAND_HEIGHT, WATER_LEVEL + SAND_HEIGHT / 2.0 - 0.05, SAND_COLOUR))
	town.add_child(_disc(radius, EARTH_HEIGHT, -GRASS_HEIGHT - EARTH_HEIGHT / 2.0, EARTH_COLOUR))
	town.add_child(_disc(radius, GRASS_HEIGHT, -GRASS_HEIGHT / 2.0, PlaceholderArt.GRASS_COLOUR))


func _disc(radius: float, height: float, centre_y: float, colour: Color) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = ISLAND_SEGMENTS
	mesh.rings = 1
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = PlaceholderArt.get_material(colour)
	disc.position.y = centre_y
	# The island lies under the town: its shadow would fall on the water only.
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc


## Adds a building to [param grid] if it fits (data mistakes are skipped
## with a warning instead of overlapping).
func _add_record(grid: CityGrid, building_id: String, cell: Vector2i, rotation: int) -> void:
	var check: CityGrid.PlacementCheck = grid.check_placement(building_id, cell, rotation)
	if not check.ok:
		push_warning("MenuBackdrop: skipping %s at %s (%s)" % [building_id, cell, check.reason])
		return
	grid.add_building(building_id, cell, rotation)


## Every building and road, batched and placed like the city view does
## (roads join up).
func _add_building_visuals(town: Node3D, grid: CityGrid) -> void:
	var batch: TownBatch = TownBatch.new()
	batch.name = "Buildings"
	town.add_child(batch)
	batch.rebuild(grid)


## Points the camera at the middle of the player's buildings.
func _frame_buildings(grid: CityGrid) -> void:
	var buildings: Array[Dictionary] = grid.get_buildings()
	if buildings.is_empty():
		_focus_centre = Vector3.ZERO
		_focus_radius = MIN_FRAMED_RADIUS
		return
	var bounds: Rect2 = Rect2()
	for index: int in buildings.size():
		var building: Dictionary = buildings[index]
		var footprint: Vector2i = grid.get_footprint_size(building["id"], building["rotation"])
		var rect: Rect2 = Rect2(Vector2(building["cell"]), Vector2(footprint))
		bounds = rect if index == 0 else bounds.merge(rect)
	_focus_centre = _cell_to_world(grid, bounds.get_center())
	_focus_radius = maxf(bounds.size.length() / 2.0 * PlaceholderArt.CELL_SIZE, MIN_FRAMED_RADIUS)


## World position of a point given in cells from the grid's top-left
## corner; the grid is centred on the world origin (as in the city).
func _cell_to_world(grid: CityGrid, cell_point: Vector2) -> Vector3:
	var half: Vector2 = Vector2(grid.size) / 2.0
	return Vector3(cell_point.x - half.x, 0.0, cell_point.y - half.y) * PlaceholderArt.CELL_SIZE


# --- Strolling family -----------------------------------------------------------------

func _build_stroll(town: Node3D, stroll: Dictionary, grid_size: Vector2i) -> void:
	_stroll_points = PackedVector3Array()
	var half: Vector2 = Vector2(grid_size) / 2.0
	for point: Variant in stroll.get("path", []):
		if point is Array and (point as Array).size() >= 2:
			_stroll_points.append(Vector3(float(point[0]) - half.x, 0.0, float(point[1]) - half.y) * PlaceholderArt.CELL_SIZE)
	_stroll_length = 0.0
	for index: int in _stroll_points.size():
		_stroll_length += _stroll_points[index].distance_to(_stroll_points[(index + 1) % _stroll_points.size()])
	_stroll_speed = float(stroll.get("speed", 1.0))
	_stroll_spacing = float(stroll.get("spacing", 1.0))
	if _stroll_points.size() < 2 or _stroll_length <= 0.0:
		return
	for member: Variant in _stroller_looks():
		if member is Dictionary:
			var person: Node3D = PlaceholderArt.create_person(
				Color.from_string(String(member.get("colour", "")), Color.WHITE),
				Color.from_string(String(member.get("hair_colour", "")), Color(0, 0, 0, 0)))
			person.scale = Vector3.ONE * float(member.get("scale", 1.0))
			town.add_child(person)
			_walkers.append(person)


## Looks ({colour, hair_colour, scale}) of the people strolling the loop:
## the saved household's residents, or data/family.json "menu_strollers"
## before there is one.
func _stroller_looks() -> Array:
	var table: Dictionary = GameData.get_table(FAMILY_TABLE)
	if GameState.family.is_empty():
		return table.get("menu_strollers", [])
	var stages: LifeStages = LifeStages.new(table)
	var looks: Array = []
	for entry: Variant in GameState.family:
		if entry is Dictionary:
			var resident: Resident = Resident.from_dict(entry, null, table)
			looks.append({"colour": resident.colour.to_html(), "hair_colour": stages.get_display_hair(resident).to_html(), "scale": stages.get_scale(resident.stage)})
	return looks


## Moves each family member along the loop, one behind the other.
func _update_walkers() -> void:
	for index: int in _walkers.size():
		var distance: float = _time * _stroll_speed - index * _stroll_spacing
		var here: Vector3 = _point_on_stroll(distance)
		var ahead: Vector3 = _point_on_stroll(distance + FACING_LOOKAHEAD)
		var walker: Node3D = _walkers[index]
		walker.position = here + Vector3(0.0, absf(sin(distance * STEPS_PER_UNIT * PI)) * STEP_BOUNCE, 0.0)
		if not here.is_equal_approx(ahead):
			# People face +z, so turn that axis towards the walking direction.
			var heading: Vector3 = ahead - here
			walker.rotation.y = atan2(heading.x, heading.z)


## The point [param distance] world units along the closed stroll loop.
func _point_on_stroll(distance: float) -> Vector3:
	var remaining: float = fposmod(distance, _stroll_length)
	for index: int in _stroll_points.size():
		var from_point: Vector3 = _stroll_points[index]
		var to_point: Vector3 = _stroll_points[(index + 1) % _stroll_points.size()]
		var segment: float = from_point.distance_to(to_point)
		if remaining <= segment and segment > 0.0:
			return from_point.lerp(to_point, remaining / segment)
		remaining -= segment
	return _stroll_points[0]


# --- Data helpers ---------------------------------------------------------------------

func _camera_setting(key: String, fallback: float) -> float:
	return float(_settings.get("camera", {}).get(key, fallback))


static func _definitions_by_id() -> Dictionary:
	var definitions: Dictionary = {}
	for definition: Dictionary in GameData.get_buildings():
		definitions[String(definition.get("id", ""))] = definition
	return definitions


static func _read_size(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int(raw[0]), int(raw[1]))
	return fallback


static func _read_cell(raw: Variant) -> Vector2i:
	return _read_size(raw, Vector2i.ZERO)


## Cells from [param from_cell] to [param to_cell] inclusive (a straight
## horizontal or vertical run; x first, then y).
static func _straight_run(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [from_cell]
	var cell: Vector2i = from_cell
	var step: Vector2i = (to_cell - from_cell).sign()
	while cell.x != to_cell.x:
		cell.x += step.x
		cells.append(cell)
	while cell.y != to_cell.y:
		cell.y += step.y
		cells.append(cell)
	return cells
