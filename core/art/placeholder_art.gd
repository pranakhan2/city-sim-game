## Factory for procedural placeholder visuals (flat-coloured primitives).
##
## Every system asks this class for its visuals instead of building meshes
## itself, so swapping in real art later means changing only this file (e.g.
## return an instanced .glb scene from [method create_building]).
##
## All functions are static: [code]add_child(PlaceholderArt.create_building("cafe"))[/code].
## Sizes are in world units where one grid cell = [constant CELL_SIZE].
class_name PlaceholderArt
extends RefCounted

## World size of one grid cell. The city grid should use the same value.
const CELL_SIZE: float = 2.0

## Fraction of the footprint a building box fills, leaving a gap between neighbours.
const BUILDING_FOOTPRINT_FILL: float = 0.85

## Height used when a building definition has none.
const DEFAULT_BUILDING_HEIGHT: float = 1.0

## Colour used when a definition has none or an unknown id is requested.
const FALLBACK_COLOUR: Color = Color(0.8, 0.3, 0.8)

## Roof slab is this much darker than the walls.
const ROOF_DARKEN: float = 0.25

## Roof slab thickness.
const ROOF_THICKNESS: float = 0.12

## Roof overhang beyond the walls on each side.
const ROOF_OVERHANG: float = 0.08

## Buildings shorter than this (roads, parks) get no roof slab.
const MIN_HEIGHT_FOR_ROOF: float = 0.5

## Values of a definition's "style" field (data/buildings.json).
const STYLE_BLOCK: String = "block"
const STYLE_HOUSE: String = "house"
const STYLE_SHOP: String = "shop"
const STYLE_PARK: String = "park"
const STYLE_PLAZA: String = "plaza"
const STYLE_TREE: String = "tree"
const STYLE_BENCH: String = "bench"
const STYLE_FLOWERS: String = "flowers"
const STYLE_FOUNTAIN: String = "fountain"
const STYLE_ROAD: String = "road"

## Pitched roof height as a fraction of the wall width, and its colour.
const PITCHED_ROOF_RATIO: float = 0.4
const ROOF_TILE_COLOUR: Color = Color(0.62, 0.3, 0.26)

## Door on the front (+z) face: size, colour, and the wall height it needs above it.
const DOOR_SIZE: Vector3 = Vector3(0.45, 0.7, 0.06)
const DOOR_COLOUR: Color = Color(0.36, 0.24, 0.18)
const DOOR_HEADROOM: float = 0.15

## Front windows: size, colour, horizontal offset (fraction of wall width),
## height (fraction of wall height) and the wall width needed to fit them.
const WINDOW_SIZE: Vector3 = Vector3(0.4, 0.35, 0.05)
const WINDOW_COLOUR: Color = Color(0.72, 0.86, 0.95)
const WINDOW_OFFSET_RATIO: float = 0.3
const WINDOW_HEIGHT_RATIO: float = 0.55
const WINDOWS_MIN_WIDTH: float = 2.5

## Shop awning over the door: proportions, tilt and colours.
const AWNING_WIDTH_RATIO: float = 0.8
const AWNING_THICKNESS: float = 0.05
const AWNING_DEPTH: float = 0.45
const AWNING_HEIGHT_RATIO: float = 0.78
const AWNING_TILT_RADIANS: float = 0.35
const AWNING_COLOUR: Color = Color(0.98, 0.96, 0.9)
const AWNING_STRIPE_DEPTH: float = 0.06
const AWNING_STRIPE_DROP: float = 0.1

## Park lawn path and trees (tree spots are fractions of the footprint from its centre).
const PARK_PATH_WIDTH: float = 0.4
const PATH_COLOUR: Color = Color(0.88, 0.82, 0.68)
const PARK_TREE_SPOTS: Array[Vector2] = [Vector2(-0.28, -0.28), Vector2(0.28, 0.25), Vector2(0.25, -0.3)]
const PARK_TREE_HEIGHT: float = 1.1
const PLAZA_TREE_SPREAD: float = 1.2

## Tree proportions and colours.
const TREE_COLOUR: Color = Color(0.25, 0.56, 0.29)
const TRUNK_COLOUR: Color = Color(0.45, 0.31, 0.2)
const TRUNK_RADIUS: float = 0.08
const TRUNK_HEIGHT_RATIO: float = 0.55
const CANOPY_RADIUS_RATIO: float = 0.3

## Bench parts.
const BENCH_SEAT_SIZE: Vector3 = Vector3(1.2, 0.08, 0.4)
const BENCH_SEAT_HEIGHT: float = 0.3
const BENCH_BACK_SIZE: Vector3 = Vector3(1.2, 0.3, 0.06)
const BENCH_LEG_SIZE: Vector3 = Vector3(0.08, 0.3, 0.36)
const BENCH_LEG_COLOUR: Color = Color(0.3, 0.3, 0.32)

## Flower bed: soil fill, bloom size, positions (fractions of footprint) and colours.
const FLOWER_BED_FILL: float = 0.7
const FLOWER_RADIUS: float = 0.13
const FLOWER_SPOTS: Array[Vector2] = [Vector2(-0.2, -0.2), Vector2(0.18, -0.15), Vector2(0.0, 0.05), Vector2(-0.18, 0.2), Vector2(0.2, 0.2)]
const FLOWER_COLOURS: Array[Color] = [Color(0.95, 0.45, 0.55), Color(1.0, 0.85, 0.3), Color(0.7, 0.5, 0.95)]

## Fountain proportions and colours.
const FOUNTAIN_RADIUS_RATIO: float = 0.38
const FOUNTAIN_BASIN_RATIO: float = 0.5
const FOUNTAIN_WATER_RATIO: float = 0.85
const FOUNTAIN_SPOUT_WIDTH: float = 0.12
const FOUNTAIN_HEIGHT: float = 0.6
const FOUNTAIN_STONE_COLOUR: Color = Color(0.72, 0.74, 0.77)
const WATER_COLOUR: Color = Color(0.45, 0.7, 0.92)

## Road pieces: slab height/colour, lane marking and kerb sizes/colours.
const ROAD_HEIGHT: float = 0.05
const ROAD_COLOUR: Color = Color(0.36, 0.37, 0.4)
const MARKING_WIDTH: float = 0.12
const MARKING_THICKNESS: float = 0.01
const MARKING_COLOUR: Color = Color(0.96, 0.9, 0.6)
const KERB_WIDTH: float = 0.14
const KERB_HEIGHT: float = 0.09
const KERB_COLOUR: Color = Color(0.78, 0.78, 0.76)

## World direction of each road neighbour bit, in CityGrid.ROAD_* bit order
## (north = -z, east = +x, south = +z, west = -x).
const ROAD_SIDE_DIRECTIONS: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]

## Warning marker ("!") look.
const WARNING_FONT_SIZE: int = 128
const WARNING_OUTLINE_SIZE: int = 32
const WARNING_PIXEL_SIZE: float = 0.02
const WARNING_COLOUR: Color = Color(1.0, 0.8, 0.15)
const WARNING_OUTLINE_COLOUR: Color = Color(0.45, 0.2, 0.05)

## Person body (capsule) radius and height.
const PERSON_RADIUS: float = 0.18
const PERSON_HEIGHT: float = 0.8

## Person head radius.
const PERSON_HEAD_RADIUS: float = 0.16

## Skin tone of placeholder heads.
const HEAD_COLOUR: Color = Color(0.96, 0.82, 0.68)

## Person details: hair cap (a squashed sphere slightly bigger than the
## head, shifted back), eyes on the front (+z) so the facing reads, and
## two short legs under the body.
const PERSON_HAIR_SCALE: Vector3 = Vector3(1.08, 0.75, 1.08)
const PERSON_HAIR_LIFT: float = 0.06
const PERSON_HAIR_BACK_SHIFT: float = 0.03
const PERSON_EYE_RADIUS: float = 0.028
const PERSON_EYE_SPACING: float = 0.065
const PERSON_EYE_LIFT: float = 0.02
const PERSON_EYE_COLOUR: Color = Color(0.12, 0.1, 0.1)
const PERSON_LEG_SIZE: Vector3 = Vector3(0.09, 0.22, 0.09)
const PERSON_LEG_SPACING: float = 0.08
const PERSON_LEG_COLOUR: Color = Color(0.25, 0.27, 0.35)
## Body sits on the legs, overlapping them a little.
const PERSON_BODY_LIFT: float = 0.12

## Height of the top of a person's head above their feet (for placing
## bubbles and tap targets above characters).
const PERSON_TOTAL_HEIGHT: float = PERSON_BODY_LIFT + PERSON_HEIGHT + PERSON_HEAD_RADIUS * 2.0

## Thickness of a ground tile.
const GROUND_TILE_THICKNESS: float = 0.1

## Default grass colour, plus a slightly different shade for a checkerboard.
const GRASS_COLOUR: Color = Color(0.55, 0.78, 0.45)
const GRASS_ALT_COLOUR: Color = Color(0.5, 0.74, 0.41)

## Matte finish for every placeholder surface (no distracting highlights).
const MATERIAL_ROUGHNESS: float = 0.9

## Shared materials by colour, so thousands of tiles reuse a handful of materials.
static var _material_cache: Dictionary = {}


## A placeholder building for [param building_id] using its colour, height,
## footprint and style from data/buildings.json. The returned node's origin
## is at the centre of the footprint, on the ground (y = 0); the front (door)
## faces +z. Rotate the node about Y to turn it.
static func create_building(building_id: String) -> Node3D:
	return create_building_from_definition(GameData.get_building(building_id))


## Same as [method create_building] but from a definition dictionary
## (useful for previews of modified or not-yet-saved definitions).
## The definition's "style" picks the look (see STYLE_* constants);
## unknown or missing styles fall back to a plain block with a door.
static func create_building_from_definition(definition: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(definition.get("id", "Building")).to_pascal_case()
	var colour: Color = colour_from_definition(definition)
	var height: float = float(definition.get("height", DEFAULT_BUILDING_HEIGHT))
	var area: Vector2 = footprint_world_size(definition)
	match String(definition.get("style", STYLE_BLOCK)):
		STYLE_ROAD:
			root.add_child(_road_slab(colour))
		STYLE_HOUSE:
			_add_house(root, area, height, colour)
		STYLE_SHOP:
			_add_shop(root, area, height, colour)
		STYLE_PARK:
			_add_park(root, area, height, colour)
		STYLE_PLAZA:
			_add_plaza(root, area, height, colour)
		STYLE_TREE:
			_add_tree(root, Vector3.ZERO, height, colour)
		STYLE_BENCH:
			_add_bench(root, colour)
		STYLE_FLOWERS:
			_add_flower_bed(root, area, height, colour)
		STYLE_FOUNTAIN:
			_add_fountain(root, area, height, colour)
		_:
			_add_block(root, area, height, colour)
	return root


## A placeholder furniture piece for [param definition] (a
## data/furniture.json entry; its "style" picks the look - bed, sofa,
## fridge, screen, lamp, rug, plant...). Footprint cells are
## [param cell_size] world units. Origin at the footprint centre on the
## floor; the front faces +z. Built by [PlaceholderFurniture].
static func create_furniture(definition: Dictionary, cell_size: float) -> Node3D:
	return PlaceholderFurniture.create(definition, cell_size)


## The shell of a home interior: a board floor of [param cells] cells
## (centred on the origin, top at y = 0) and walls [param wall_height]
## tall along the north (-z) and west (-x) edges. See [PlaceholderFurniture].
static func create_room(cells: Vector2i, cell_size: float, wall_height: float) -> Node3D:
	return PlaceholderFurniture.create_room(cells, cell_size, wall_height)


## A one-cell road piece that visually joins the neighbours in
## [param connections], a bit mask using [constant CityGrid.ROAD_NORTH] (-z),
## ROAD_EAST (+x), ROAD_SOUTH (+z) and ROAD_WEST (-x). Lane markings run
## towards each joined neighbour (so straights, corners and junctions look
## different) and a kerb lines every side that is not joined.
static func create_road_piece(connections: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Road"
	root.add_child(_road_slab(ROAD_COLOUR))
	var marking_y: float = ROAD_HEIGHT + MARKING_THICKNESS / 2.0
	for index: int in ROAD_SIDE_DIRECTIONS.size():
		var direction: Vector3 = ROAD_SIDE_DIRECTIONS[index]
		var along_x: bool = absf(direction.x) > 0.0
		if connections & (1 << index):
			var half_length: float = CELL_SIZE / 4.0
			var size: Vector3 = Vector3(half_length * 2.0, MARKING_THICKNESS, MARKING_WIDTH) if along_x else Vector3(MARKING_WIDTH, MARKING_THICKNESS, half_length * 2.0)
			var marking: MeshInstance3D = create_box(size, MARKING_COLOUR)
			marking.position = direction * half_length + Vector3.UP * marking_y
			root.add_child(marking)
		else:
			var kerb_size: Vector3 = Vector3(KERB_WIDTH, KERB_HEIGHT, CELL_SIZE) if along_x else Vector3(CELL_SIZE, KERB_HEIGHT, KERB_WIDTH)
			var kerb: MeshInstance3D = create_box(kerb_size, KERB_COLOUR)
			kerb.position = direction * (CELL_SIZE - KERB_WIDTH) / 2.0 + Vector3.UP * KERB_HEIGHT / 2.0
			root.add_child(kerb)
	var centre: MeshInstance3D = create_box(Vector3(MARKING_WIDTH, MARKING_THICKNESS, MARKING_WIDTH), MARKING_COLOUR)
	centre.position.y = marking_y
	root.add_child(centre)
	return root


## A floating "!" that always faces the camera, used to flag a building
## that is not working (e.g. not connected to a road). Origin at its base.
static func create_warning_marker() -> Node3D:
	var label: Label3D = Label3D.new()
	label.name = "WarningMarker"
	label.text = "!"
	label.font_size = WARNING_FONT_SIZE
	label.outline_size = WARNING_OUTLINE_SIZE
	label.modulate = WARNING_COLOUR
	label.outline_modulate = WARNING_OUTLINE_COLOUR
	label.pixel_size = WARNING_PIXEL_SIZE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return label


## A see-through, unlit material for placement previews ("ghosts") and cell
## highlights. Cached per colour; [param colour]'s alpha sets the opacity.
static func get_ghost_material(colour: Color) -> StandardMaterial3D:
	var key: String = "ghost_" + colour.to_html()
	if not _material_cache.has(key):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = colour
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material_cache[key] = material
	return _material_cache[key]


## Gives every mesh under [param node] the ghost material for [param colour]
## and stops them casting shadows. Used to tint a placement preview.
static func apply_ghost_look(node: Node, colour: Color) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node
		mesh_instance.material_override = get_ghost_material(colour)
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		apply_ghost_look(child, colour)


## A simple person: capsule body on two short legs, sphere head with eyes
## on the front (+z, so turning the node shows where they face) and, if
## [param hair_colour] is given (alpha > 0), a hair cap. Origin at the feet.
## [param body_colour] distinguishes family members. Child names: "Body",
## "Head", "Hair" (optional), "LeftEye"/"RightEye", "LeftLeg"/"RightLeg".
static func create_person(body_colour: Color, hair_colour: Color = Color(0, 0, 0, 0)) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Person"
	for side: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = create_box(PERSON_LEG_SIZE, PERSON_LEG_COLOUR)
		leg.name = "LeftLeg" if side < 0.0 else "RightLeg"
		leg.position = Vector3(side * PERSON_LEG_SPACING, PERSON_LEG_SIZE.y / 2.0, 0.0)
		root.add_child(leg)
	var body_mesh: CapsuleMesh = CapsuleMesh.new()
	body_mesh.radius = PERSON_RADIUS
	body_mesh.height = PERSON_HEIGHT
	var body: MeshInstance3D = _mesh_instance(body_mesh, body_colour)
	body.name = "Body"
	body.position.y = PERSON_BODY_LIFT + PERSON_HEIGHT / 2.0
	root.add_child(body)
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = PERSON_HEAD_RADIUS
	head_mesh.height = PERSON_HEAD_RADIUS * 2.0
	var head: MeshInstance3D = _mesh_instance(head_mesh, HEAD_COLOUR)
	head.name = "Head"
	head.position.y = PERSON_BODY_LIFT + PERSON_HEIGHT + PERSON_HEAD_RADIUS * 0.8
	root.add_child(head)
	if hair_colour.a > 0.0:
		var hair: MeshInstance3D = _mesh_instance(head_mesh, hair_colour)
		hair.name = "Hair"
		hair.scale = PERSON_HAIR_SCALE
		hair.position = head.position + Vector3(0.0, PERSON_HAIR_LIFT, -PERSON_HAIR_BACK_SHIFT)
		root.add_child(hair)
	var eye_mesh: SphereMesh = SphereMesh.new()
	eye_mesh.radius = PERSON_EYE_RADIUS
	eye_mesh.height = PERSON_EYE_RADIUS * 2.0
	for side: float in [-1.0, 1.0]:
		var eye: MeshInstance3D = _mesh_instance(eye_mesh, PERSON_EYE_COLOUR)
		eye.name = "LeftEye" if side < 0.0 else "RightEye"
		eye.position = head.position + Vector3(side * PERSON_EYE_SPACING, PERSON_EYE_LIFT, PERSON_HEAD_RADIUS * 0.92)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(eye)
	return root


## One flat ground tile covering a single cell, top surface at y = 0.
static func create_ground_tile(colour: Color = GRASS_COLOUR) -> MeshInstance3D:
	var tile: MeshInstance3D = create_box(Vector3(CELL_SIZE, GROUND_TILE_THICKNESS, CELL_SIZE), colour)
	tile.name = "GroundTile"
	tile.position.y = -GROUND_TILE_THICKNESS / 2.0
	return tile


## A checkerboard ground of [param cells] cells, centred on the origin,
## top surface at y = 0. Children are positioned at cell centres.
static func create_ground(cells: Vector2i) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Ground"
	var origin_offset: Vector3 = Vector3(cells.x, 0, cells.y) * CELL_SIZE / 2.0
	for x: int in cells.x:
		for z: int in cells.y:
			var colour: Color = GRASS_COLOUR if (x + z) % 2 == 0 else GRASS_ALT_COLOUR
			var tile: MeshInstance3D = create_ground_tile(colour)
			tile.position += Vector3(x + 0.5, 0, z + 0.5) * CELL_SIZE - origin_offset
			root.add_child(tile)
	return root


## A box mesh instance of [param size] centred on its origin.
static func create_box(size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _mesh_instance(mesh, colour)


## Shared matte material for [param colour] (cached).
static func get_material(colour: Color) -> StandardMaterial3D:
	var key: String = colour.to_html()
	if not _material_cache.has(key):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = MATERIAL_ROUGHNESS
		_material_cache[key] = material
	return _material_cache[key]


## The colour in a definition's "colour" field (hex string), or the fallback.
static func colour_from_definition(definition: Dictionary) -> Color:
	var hex: String = String(definition.get("colour", ""))
	return Color.from_string(hex, FALLBACK_COLOUR)


## World-space width/depth of a definition's footprint (cells * CELL_SIZE).
static func footprint_world_size(definition: Dictionary) -> Vector2:
	var footprint: Array = definition.get("footprint", [1, 1])
	return Vector2(float(footprint[0]), float(footprint[1])) * CELL_SIZE


static func _mesh_instance(mesh: Mesh, colour: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = get_material(colour)
	return instance


# --- Building styles (all build into [param root], front facing +z) --------------

static func _add_block(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	_add_walls(root, walls, height, colour)
	if height >= MIN_HEIGHT_FOR_ROOF:
		var roof: MeshInstance3D = create_box(Vector3(walls.x + ROOF_OVERHANG * 2.0, ROOF_THICKNESS, walls.y + ROOF_OVERHANG * 2.0), colour.darkened(ROOF_DARKEN))
		roof.name = "Roof"
		roof.position.y = height + ROOF_THICKNESS / 2.0
		root.add_child(roof)
	_add_front_details(root, walls, height)


static func _add_house(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	_add_walls(root, walls, height, colour)
	# Ridge runs front-to-back so the gable faces the street, like a doll's house.
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(walls.x + ROOF_OVERHANG * 2.0, walls.x * PITCHED_ROOF_RATIO, walls.y + ROOF_OVERHANG * 2.0)
	var roof: MeshInstance3D = _mesh_instance(prism, ROOF_TILE_COLOUR)
	roof.name = "Roof"
	roof.position.y = height + prism.size.y / 2.0
	root.add_child(roof)
	_add_front_details(root, walls, height)


static func _add_shop(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	_add_block(root, area, height, colour)
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	var awning: MeshInstance3D = create_box(Vector3(walls.x * AWNING_WIDTH_RATIO, AWNING_THICKNESS, AWNING_DEPTH), AWNING_COLOUR)
	awning.name = "Awning"
	awning.position = Vector3(0.0, minf(height * AWNING_HEIGHT_RATIO, height - AWNING_THICKNESS), walls.y / 2.0 + AWNING_DEPTH / 2.0)
	awning.rotation.x = AWNING_TILT_RADIANS
	root.add_child(awning)
	var stripe: MeshInstance3D = create_box(Vector3(walls.x * AWNING_WIDTH_RATIO, AWNING_THICKNESS * 1.5, AWNING_STRIPE_DEPTH), colour)
	stripe.position = awning.position + Vector3(0.0, -AWNING_STRIPE_DROP, AWNING_DEPTH / 2.0)
	root.add_child(stripe)


static func _add_park(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var lawn: MeshInstance3D = create_box(Vector3(area.x * BUILDING_FOOTPRINT_FILL, height, area.y * BUILDING_FOOTPRINT_FILL), colour)
	lawn.name = "Lawn"
	lawn.position.y = height / 2.0
	root.add_child(lawn)
	var path: MeshInstance3D = create_box(Vector3(PARK_PATH_WIDTH, height + MARKING_THICKNESS, area.y * BUILDING_FOOTPRINT_FILL), PATH_COLOUR)
	path.position.y = path.mesh.size.y / 2.0
	root.add_child(path)
	for corner: Vector2 in PARK_TREE_SPOTS:
		_add_tree(root, Vector3(corner.x * area.x, height, corner.y * area.y), PARK_TREE_HEIGHT, TREE_COLOUR)


static func _add_plaza(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var paving: MeshInstance3D = create_box(Vector3(area.x * BUILDING_FOOTPRINT_FILL, height, area.y * BUILDING_FOOTPRINT_FILL), colour)
	paving.position.y = height / 2.0
	root.add_child(paving)
	var fountain: Node3D = Node3D.new()
	fountain.position.y = height
	_add_fountain(fountain, Vector2.ONE * CELL_SIZE, FOUNTAIN_HEIGHT, FOUNTAIN_STONE_COLOUR)
	root.add_child(fountain)
	for corner: Vector2 in PARK_TREE_SPOTS:
		_add_tree(root, Vector3(corner.x * area.x * PLAZA_TREE_SPREAD, height, corner.y * area.y * PLAZA_TREE_SPREAD), PARK_TREE_HEIGHT, TREE_COLOUR)


## A trunk plus round canopy standing at [param base] (canopy top at base + height).
static func _add_tree(root: Node3D, base: Vector3, height: float, colour: Color) -> void:
	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.top_radius = TRUNK_RADIUS
	trunk_mesh.bottom_radius = TRUNK_RADIUS
	trunk_mesh.height = height * TRUNK_HEIGHT_RATIO
	var trunk: MeshInstance3D = _mesh_instance(trunk_mesh, TRUNK_COLOUR)
	trunk.position = base + Vector3.UP * trunk_mesh.height / 2.0
	root.add_child(trunk)
	var canopy_radius: float = height * CANOPY_RADIUS_RATIO
	var canopy_mesh: SphereMesh = SphereMesh.new()
	canopy_mesh.radius = canopy_radius
	canopy_mesh.height = canopy_radius * 2.0
	var canopy: MeshInstance3D = _mesh_instance(canopy_mesh, colour)
	canopy.position = base + Vector3.UP * (height - canopy_radius)
	root.add_child(canopy)


static func _add_bench(root: Node3D, colour: Color) -> void:
	var seat: MeshInstance3D = create_box(BENCH_SEAT_SIZE, colour)
	seat.position.y = BENCH_SEAT_HEIGHT
	root.add_child(seat)
	var back: MeshInstance3D = create_box(BENCH_BACK_SIZE, colour)
	# Back on the far (-z) side so people sit facing the front.
	back.position = Vector3(0.0, BENCH_SEAT_HEIGHT + BENCH_BACK_SIZE.y / 2.0, -BENCH_SEAT_SIZE.z / 2.0)
	root.add_child(back)
	for side: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = create_box(BENCH_LEG_SIZE, BENCH_LEG_COLOUR)
		leg.position = Vector3(side * (BENCH_SEAT_SIZE.x / 2.0 - BENCH_LEG_SIZE.x), BENCH_LEG_SIZE.y / 2.0, 0.0)
		root.add_child(leg)


static func _add_flower_bed(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var soil: MeshInstance3D = create_box(Vector3(area.x * FLOWER_BED_FILL, height, area.y * FLOWER_BED_FILL), colour)
	soil.position.y = height / 2.0
	root.add_child(soil)
	for index: int in FLOWER_SPOTS.size():
		var bloom_mesh: SphereMesh = SphereMesh.new()
		bloom_mesh.radius = FLOWER_RADIUS
		bloom_mesh.height = FLOWER_RADIUS * 2.0
		var bloom: MeshInstance3D = _mesh_instance(bloom_mesh, FLOWER_COLOURS[index % FLOWER_COLOURS.size()])
		bloom.position = Vector3(FLOWER_SPOTS[index].x * area.x, height + FLOWER_RADIUS, FLOWER_SPOTS[index].y * area.y)
		root.add_child(bloom)


static func _add_fountain(root: Node3D, area: Vector2, height: float, colour: Color) -> void:
	var radius: float = minf(area.x, area.y) * FOUNTAIN_RADIUS_RATIO
	var basin_mesh: CylinderMesh = CylinderMesh.new()
	basin_mesh.top_radius = radius
	basin_mesh.bottom_radius = radius
	basin_mesh.height = height * FOUNTAIN_BASIN_RATIO
	var basin: MeshInstance3D = _mesh_instance(basin_mesh, colour)
	basin.position.y = basin_mesh.height / 2.0
	root.add_child(basin)
	var water_mesh: CylinderMesh = CylinderMesh.new()
	water_mesh.top_radius = radius * FOUNTAIN_WATER_RATIO
	water_mesh.bottom_radius = radius * FOUNTAIN_WATER_RATIO
	water_mesh.height = MARKING_THICKNESS
	var water: MeshInstance3D = _mesh_instance(water_mesh, WATER_COLOUR)
	water.position.y = basin_mesh.height + MARKING_THICKNESS / 2.0
	root.add_child(water)
	var spout: MeshInstance3D = create_box(Vector3(FOUNTAIN_SPOUT_WIDTH, height, FOUNTAIN_SPOUT_WIDTH), colour)
	spout.position.y = height / 2.0
	root.add_child(spout)


## Walls box centred on the footprint.
static func _add_walls(root: Node3D, walls: Vector2, height: float, colour: Color) -> void:
	var box: MeshInstance3D = create_box(Vector3(walls.x, height, walls.y), colour)
	box.name = "Walls"
	box.position.y = height / 2.0
	root.add_child(box)


## Door (centre of the front face) and a window either side when there is
## room, so the entrance side is obvious.
static func _add_front_details(root: Node3D, walls: Vector2, height: float) -> void:
	if height < DOOR_SIZE.y + DOOR_HEADROOM:
		return
	var front_z: float = walls.y / 2.0 + DOOR_SIZE.z / 2.0
	var door: MeshInstance3D = create_box(DOOR_SIZE, DOOR_COLOUR)
	door.name = "Door"
	door.position = Vector3(0.0, DOOR_SIZE.y / 2.0, front_z)
	root.add_child(door)
	if walls.x < WINDOWS_MIN_WIDTH:
		return
	for side: float in [-1.0, 1.0]:
		var window: MeshInstance3D = create_box(WINDOW_SIZE, WINDOW_COLOUR)
		window.position = Vector3(side * walls.x * WINDOW_OFFSET_RATIO, minf(height * WINDOW_HEIGHT_RATIO, height - WINDOW_SIZE.y), front_z)
		root.add_child(window)


static func _road_slab(colour: Color) -> MeshInstance3D:
	var slab: MeshInstance3D = create_box(Vector3(CELL_SIZE, ROAD_HEIGHT, CELL_SIZE), colour)
	slab.name = "Asphalt"
	slab.position.y = ROAD_HEIGHT / 2.0
	return slab
