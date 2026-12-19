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

## Categories whose pieces fill their whole cell so neighbours join up
## seamlessly (a road is one continuous strip, not a row of tiles).
const SEAMLESS_CATEGORIES: Array[String] = ["road"]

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

## Person body (capsule) radius and height.
const PERSON_RADIUS: float = 0.18
const PERSON_HEIGHT: float = 0.8

## Person head radius.
const PERSON_HEAD_RADIUS: float = 0.16

## Skin tone of placeholder heads.
const HEAD_COLOUR: Color = Color(0.96, 0.82, 0.68)

## Thickness of a ground tile.
const GROUND_TILE_THICKNESS: float = 0.1

## Default grass colour, plus a slightly different shade for a checkerboard.
const GRASS_COLOUR: Color = Color(0.55, 0.78, 0.45)
const GRASS_ALT_COLOUR: Color = Color(0.5, 0.74, 0.41)

## Matte finish for every placeholder surface (no distracting highlights).
const MATERIAL_ROUGHNESS: float = 0.9

## Shared materials by colour, so thousands of tiles reuse a handful of materials.
static var _material_cache: Dictionary = {}


## A placeholder building for [param building_id] using its colour, height and
## footprint from data/buildings.json. The returned node's origin is at the
## centre of the footprint, on the ground (y = 0).
static func create_building(building_id: String) -> Node3D:
	return create_building_from_definition(GameData.get_building(building_id))


## Same as [method create_building] but from a definition dictionary
## (useful for previews of modified or not-yet-saved definitions).
static func create_building_from_definition(definition: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(definition.get("id", "Building")).to_pascal_case()
	var colour: Color = colour_from_definition(definition)
	var height: float = float(definition.get("height", DEFAULT_BUILDING_HEIGHT))
	var fill: float = 1.0 if String(definition.get("category", "")) in SEAMLESS_CATEGORIES else BUILDING_FOOTPRINT_FILL
	var footprint: Vector2 = footprint_world_size(definition) * fill
	var walls: MeshInstance3D = create_box(Vector3(footprint.x, height, footprint.y), colour)
	walls.name = "Walls"
	walls.position.y = height / 2.0
	root.add_child(walls)
	if height >= MIN_HEIGHT_FOR_ROOF:
		var roof_size: Vector3 = Vector3(footprint.x + ROOF_OVERHANG * 2.0, ROOF_THICKNESS, footprint.y + ROOF_OVERHANG * 2.0)
		var roof: MeshInstance3D = create_box(roof_size, colour.darkened(ROOF_DARKEN))
		roof.name = "Roof"
		roof.position.y = height + ROOF_THICKNESS / 2.0
		root.add_child(roof)
	return root


## A simple person: capsule body plus sphere head. Origin at the feet.
## [param body_colour] distinguishes family members.
static func create_person(body_colour: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Person"
	var body_mesh: CapsuleMesh = CapsuleMesh.new()
	body_mesh.radius = PERSON_RADIUS
	body_mesh.height = PERSON_HEIGHT
	var body: MeshInstance3D = _mesh_instance(body_mesh, body_colour)
	body.name = "Body"
	body.position.y = PERSON_HEIGHT / 2.0
	root.add_child(body)
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = PERSON_HEAD_RADIUS
	head_mesh.height = PERSON_HEAD_RADIUS * 2.0
	var head: MeshInstance3D = _mesh_instance(head_mesh, HEAD_COLOUR)
	head.name = "Head"
	head.position.y = PERSON_HEIGHT + PERSON_HEAD_RADIUS * 0.8
	root.add_child(head)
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
