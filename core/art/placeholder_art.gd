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

## Road pieces: slab height/colour, lane marking sizes/colours.
const ROAD_HEIGHT: float = 0.05
const ROAD_COLOUR: Color = Color(0.36, 0.37, 0.4)
const MARKING_WIDTH: float = 0.08
const MARKING_THICKNESS: float = 0.01
const MARKING_COLOUR: Color = Color(0.96, 0.9, 0.6)
## Centre-line dash: length along the arm, and where it starts (from the
## cell centre), so dashes of neighbouring cells read as one dashed line.
const MARKING_DASH_LENGTH: float = 0.5
const MARKING_DASH_START: float = 0.25

## Road cross-section (cell-local, world units from the centre line; a cell
## is [constant CELL_SIZE] = 2.0 wide): the carriageway (two lanes, cars
## drive on the right) is [constant ROAD_CARRIAGEWAY_HALF_WIDTH] either side
## of the centre line; the rest of the cell, out to the edge, is pavement.
## So a sidewalk strip runs along every side of a road cell that is not
## joined to another road, and a square of pavement sits in every corner.
## [Walkways] (people) and data/ambient.json "cars.lane_offset" rely on
## these numbers: keep lane_offset + half a car's width below the half width.
const ROAD_CARRIAGEWAY_HALF_WIDTH: float = 0.6
## Pavement: raised a little above the asphalt (its side reads as the kerb),
## lighter paving colour, and a pale kerb stone along the carriageway edge.
const SIDEWALK_RAISE: float = 0.025
const SIDEWALK_COLOUR: Color = Color(0.71, 0.69, 0.65)
const KERB_WIDTH: float = 0.05
const KERB_COLOUR: Color = Color(0.86, 0.85, 0.82)
## Where people walk: this far from the centre line, on the pavement. The
## zebra crossings are centred on this line so a crossing joins up with
## the pavement walk on both sides.
const SIDEWALK_WALK_LINE: float = 0.83
## Zebra crossings: depth along the traffic, stripe width and count across
## the carriageway, colour. Junctions (3+ joined roads) get one on every
## joined arm; a straight road can have one across its middle (mid-block).
const CROSSING_DEPTH: float = 0.24
const CROSSING_MID_DEPTH: float = 0.3
const CROSSING_STRIPES: int = 5
const CROSSING_STRIPE_WIDTH: float = 0.13
const CROSSING_COLOUR: Color = Color(0.95, 0.95, 0.92)

## Parking bays ([ParkingBays], drawn by [RoadExtras]): a paved lay-by over
## the pavement, level with it, with slanted ends to pull in and out over,
## and pavement behind it for people to pass. Distances from the bay's
## middle along the road / from the road's centre line outwards.
const BAY_HEIGHT: float = ROAD_HEIGHT + SIDEWALK_RAISE + MARKING_THICKNESS
const BAY_OUTER: float = 1.02
const BAY_LENGTH: Vector2 = Vector2(-0.6, 1.1)
const BAY_MOUTH: Vector2 = Vector2(-1.45, 1.6)
const BAY_COLOUR: Color = Color(0.47, 0.48, 0.52)
const BAY_WALK_OUTER: float = 1.29
const BAY_WALK_LENGTH: Vector2 = Vector2(-1.75, 1.75)

## Roads that leave town run on past the district edge into a tunnel through
## a green hill, so cars drive away and are really out of sight: distance
## from the edge to the tunnel mouth, how far inside a car's rear axle ends,
## and the look of it.
const TUNNEL_DISTANCE: float = 7.0
const TUNNEL_HIDDEN_LENGTH: float = 1.4
const TUNNEL_LENGTH: float = 3.2
const TUNNEL_OPENING: Vector2 = Vector2(1.36, 0.92)
const TUNNEL_WALL: Vector3 = Vector3(2.5, 1.35, 0.4)
const TUNNEL_WALL_COLOUR: Color = Color(0.74, 0.69, 0.62)
const TUNNEL_TRIM_COLOUR: Color = Color(0.86, 0.82, 0.74)
const TUNNEL_DARK_COLOUR: Color = Color(0.1, 0.11, 0.14)
const TUNNEL_HILL_RADII: Vector3 = Vector3(2.5, 2.1, 2.6)
## How far behind the wall the hill is centred (share of its depth): its
## front must not bulge out of the wall and over the tunnel mouth.
const TUNNEL_HILL_SETBACK: float = 0.86
const TUNNEL_HILL_COLOUR: Color = Color(0.46, 0.68, 0.38)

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

## Rooftop play sign (sizes come from data/markers.json "sign"): data table,
## fallbacks, and the play triangle on the board.
const MARKERS_TABLE: String = "markers"
const FALLBACK_PLAY_ACCENT: Color = Color(0.09, 0.71, 0.69)
const SIGN_DEFAULTS: Dictionary = {
	"board_width_ratio": 0.7, "board_max_width": 1.8, "board_height": 0.62, "board_depth": 0.08,
	"post_height": 0.28, "emblem_colour": "#ffffff", "trim_height": 0.07, "trim_width": 0.12,
}
const SIGN_POST_WIDTH: float = 0.07
const SIGN_EMBLEM_SIZE: float = 0.4
const SIGN_EMBLEM_DEPTH: float = 0.03

## Ambient vehicles and townsfolk (city/ambient/) are each ONE merged mesh
## with vertex colours (one draw call per actor). Values of a vehicle's style:
const VEHICLE_CAR: String = "car"
const VEHICLE_VAN: String = "van"
const VEHICLE_BUS: String = "bus"
## Vehicle detail colours.
const GLASS_COLOUR: Color = Color(0.62, 0.8, 0.92)
const WHEEL_COLOUR: Color = Color(0.16, 0.16, 0.18)
const WINDSCREEN_COLOUR: Color = Color(0.2, 0.29, 0.38)
const HEADLIGHT_COLOUR: Color = Color(1.0, 0.95, 0.7)
const TAIL_LIGHT_COLOUR: Color = Color(0.85, 0.15, 0.15)
const BUMPER_COLOUR: Color = Color(0.3, 0.31, 0.34)
const VEHICLE_ROOF_LIGHTEN: float = 0.25
## How far car and van windscreens lean back (radians).
const WINDSCREEN_SLOPE: float = 0.75
## Wheel size and the segment counts used for small low-poly parts.
const WHEEL_RADIUS: float = 0.09
const WHEEL_WIDTH: float = 0.08
## Wheels are this share of a vehicle's length either side of its middle.
const VEHICLE_AXLE_SHARE: float = 0.32
const LOW_POLY_SEGMENTS: int = MeshParts.LOW_POLY_SEGMENTS
const LOW_POLY_RINGS: int = MeshParts.LOW_POLY_RINGS

## Segment counts for the rounder town shapes (more than small parts get,
## because they are seen close up): tree trunks and fountain basins.
const TRUNK_SEGMENTS: int = 6
const BASIN_SEGMENTS: int = 16

## Styles too small or flat for their shadow to be worth a shadow pass
## (see "Rendering and performance" in docs/ARCHITECTURE.md).
const STYLES_WITHOUT_SHADOW: Array[String] = [STYLE_ROAD, STYLE_BENCH, STYLE_FLOWERS, STYLE_FOUNTAIN]

## Name of the single MeshInstance3D inside every visual this class returns.
const MESH_NODE_NAME: String = "Mesh"

## Shared materials by colour, so thousands of tiles reuse a handful of materials.
static var _material_cache: Dictionary = {}

## Merged meshes (buildings, road pieces, ground, vehicles, townsfolk,
## furniture) by a key describing their look, shared by every copy.
static var _merged_mesh_cache: Dictionary = {}


## A placeholder building for [param building_id] using its colour, height,
## footprint and style from data/buildings.json. The returned node's origin
## is at the centre of the footprint, on the ground (y = 0); the front (door)
## faces +z. Rotate the node about Y to turn it. It holds one MeshInstance3D
## (named [constant MESH_NODE_NAME]) with the merged mesh from
## [method get_building_mesh] - one draw call per building.
static func create_building(building_id: String) -> Node3D:
	return create_building_from_definition(GameData.get_building(building_id))


## Same as [method create_building] but from a definition dictionary
## (useful for previews of modified or not-yet-saved definitions).
## The definition's "style" picks the look (see STYLE_* constants);
## unknown or missing styles fall back to a plain block with a door.
static func create_building_from_definition(definition: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(definition.get("id", "Building")).to_pascal_case()
	root.add_child(_merged_instance(get_building_mesh(definition), casts_shadow(definition)))
	return root


## The building's whole look as ONE vertex-coloured mesh (walls, roof,
## door, windows, awning, trees, play sign...), cached per look so every
## copy of a building shares it. Origin and facing as in
## [method create_building]. The city draws these through MultiMeshes
## ([TownBatch]); draw with [method get_vertex_colour_material] (already
## set on the surface).
static func get_building_mesh(definition: Dictionary) -> Mesh:
	var key: String = "building|%s|%s|%s|%s|%s|%s" % [definition.get("id", ""), definition.get("style", ""),
		definition.get("colour", ""), definition.get("height", ""), definition.get("footprint", ""), is_play_building(definition)]
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _building_parts(definition).commit()
	return _merged_mesh_cache[key]


## Whether a building of [param definition] should cast a shadow. Roads,
## benches, flower beds and fountains do not: their shadows are barely
## visible but would cost shadow-pass work on phones.
static func casts_shadow(definition: Dictionary) -> bool:
	return not STYLES_WITHOUT_SHADOW.has(String(definition.get("style", STYLE_BLOCK)))


## True if [param definition] (a data/buildings.json entry) hosts a
## mini-game registered in data/minigames.json. Such buildings get the
## rooftop play sign here and a floating badge in the city
## ([MinigameMarkers]), so players can spot where to play at a glance.
static func is_play_building(definition: Dictionary) -> bool:
	var minigame_id: String = String(definition.get("hosted_minigame", ""))
	return not minigame_id.is_empty() and not GameData.get_minigame(minigame_id).is_empty()


## The shared "play" accent colour (data/markers.json "play_accent_colour").
static func get_play_accent_colour() -> Color:
	var hex: String = String(GameData.get_table(MARKERS_TABLE).get("play_accent_colour", ""))
	return Color.from_string(hex, FALLBACK_PLAY_ACCENT)


## A placeholder furniture piece for [param definition] (a
## data/furniture.json entry; its "style" picks the look - bed, sofa,
## fridge, screen, lamp, rug, plant...). Footprint cells are
## [param cell_size] world units. Origin at the footprint centre on the
## floor; the front faces +z. Built by [PlaceholderFurniture] as one merged mesh.
static func create_furniture(definition: Dictionary, cell_size: float) -> Node3D:
	return PlaceholderFurniture.create(definition, cell_size)


## The shell of a home interior: a board floor of [param cells] cells
## (centred on the origin, top at y = 0) and walls [param wall_height]
## tall along the north (-z) and west (-x) edges. See [PlaceholderFurniture].
static func create_room(cells: Vector2i, cell_size: float, wall_height: float) -> Node3D:
	return PlaceholderFurniture.create_room(cells, cell_size, wall_height)


## A one-cell road piece that visually joins the neighbours in
## [param connections], a bit mask using [constant CityGrid.ROAD_NORTH] (-z),
## ROAD_EAST (+x), ROAD_SOUTH (+z) and ROAD_WEST (-x). The carriageway
## (asphalt, [constant ROAD_CARRIAGEWAY_HALF_WIDTH]) runs towards each
## joined neighbour with a dashed centre line; raised pavement lines every
## side that is not joined and fills the corners. Junctions (3+ joined
## sides) have a zebra crossing on every joined arm; with
## [param mid_crossing] a straight piece has one across its middle.
## One merged mesh ([method get_road_mesh]); roads cast no shadow.
static func create_road_piece(connections: int, mid_crossing: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Road"
	root.add_child(_merged_instance(get_road_mesh(connections, mid_crossing), false))
	return root


## The merged mesh of a road piece (see [method create_road_piece]); cached:
## at most 16 masks + 2 mid-block crossing straights exist.
static func get_road_mesh(connections: int, mid_crossing: bool = false) -> Mesh:
	var key: String = "road|%d%s" % [connections, "|x" if mid_crossing else ""]
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _road_parts(connections, mid_crossing).commit()
	return _merged_mesh_cache[key]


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
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
## [param body_colour] distinguishes family members. Move, turn, scale or
## hide the returned node; it holds ONE MeshInstance3D (named
## [constant MESH_NODE_NAME]) with the merged, cached mesh of
## [method create_townsperson_mesh], so a person is one draw call.
static func create_person(body_colour: Color, hair_colour: Color = Color(0, 0, 0, 0)) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Person"
	root.add_child(_merged_instance(create_townsperson_mesh(body_colour, hair_colour), true))
	return root


## One flat ground tile covering a single cell, top surface at y = 0.
static func create_ground_tile(colour: Color = GRASS_COLOUR) -> MeshInstance3D:
	var tile: MeshInstance3D = create_box(Vector3(CELL_SIZE, GROUND_TILE_THICKNESS, CELL_SIZE), colour)
	tile.name = "GroundTile"
	tile.position.y = -GROUND_TILE_THICKNESS / 2.0
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tile


## A checkerboard ground of [param cells] cells, centred on the origin,
## top surface at y = 0, [constant GROUND_TILE_THICKNESS] deep at its
## edges. One merged mesh (the checker is in its vertex colours); it
## receives shadows but casts none.
static func create_ground(cells: Vector2i) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Ground"
	root.add_child(_merged_instance(get_ground_mesh(cells), false))
	return root


## The merged checkerboard mesh of [method create_ground] (cached per size).
static func get_ground_mesh(cells: Vector2i) -> Mesh:
	var key: String = "ground|%s" % cells
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _ground_parts(cells).commit()
	return _merged_mesh_cache[key]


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


## A MeshInstance3D named [constant MESH_NODE_NAME] showing a merged
## vertex-coloured [param mesh] (used by every create_* that merges).
static func _merged_instance(mesh: Mesh, cast_shadows: bool) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = MESH_NODE_NAME
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func _mesh_instance(mesh: Mesh, colour: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = get_material(colour)
	return instance


# --- Building styles (all add to [param parts], front facing +z) -----------------

static func _building_parts(definition: Dictionary) -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	var colour: Color = colour_from_definition(definition)
	var height: float = float(definition.get("height", DEFAULT_BUILDING_HEIGHT))
	var area: Vector2 = footprint_world_size(definition)
	match String(definition.get("style", STYLE_BLOCK)):
		STYLE_ROAD:
			_add_road_slab(parts, colour)
		STYLE_HOUSE:
			_add_house(parts, area, height, colour)
		STYLE_SHOP:
			_add_shop(parts, area, height, colour)
		STYLE_PARK:
			_add_park(parts, area, height, colour)
		STYLE_PLAZA:
			_add_plaza(parts, area, height, colour)
		STYLE_TREE:
			_add_tree(parts, Vector3.ZERO, height, colour)
		STYLE_BENCH:
			_add_bench(parts, colour)
		STYLE_FLOWERS:
			_add_flower_bed(parts, area, height, colour)
		STYLE_FOUNTAIN:
			_add_fountain(parts, Vector3.ZERO, area, height, colour)
		_:
			_add_block(parts, area, height, colour)
	if is_play_building(definition):
		_add_play_sign(parts, area, height)
	return parts


static func _add_block(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	_add_walls(parts, walls, height, colour)
	if height >= MIN_HEIGHT_FOR_ROOF:
		parts.add_box(Vector3(walls.x + ROOF_OVERHANG * 2.0, ROOF_THICKNESS, walls.y + ROOF_OVERHANG * 2.0),
			Vector3(0.0, height + ROOF_THICKNESS / 2.0, 0.0), colour.darkened(ROOF_DARKEN))
	_add_front_details(parts, walls, height)


static func _add_house(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	_add_walls(parts, walls, height, colour)
	# Ridge runs front-to-back so the gable faces the street, like a doll's house.
	var roof_size: Vector3 = Vector3(walls.x + ROOF_OVERHANG * 2.0, walls.x * PITCHED_ROOF_RATIO, walls.y + ROOF_OVERHANG * 2.0)
	parts.add_prism(roof_size, Vector3(0.0, height + roof_size.y / 2.0, 0.0), ROOF_TILE_COLOUR)
	_add_front_details(parts, walls, height)


static func _add_shop(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	_add_block(parts, area, height, colour)
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	var awning_centre: Vector3 = Vector3(0.0, minf(height * AWNING_HEIGHT_RATIO, height - AWNING_THICKNESS), walls.y / 2.0 + AWNING_DEPTH / 2.0)
	parts.add_box(Vector3(walls.x * AWNING_WIDTH_RATIO, AWNING_THICKNESS, AWNING_DEPTH), awning_centre, AWNING_COLOUR,
		Basis(Vector3.RIGHT, AWNING_TILT_RADIANS))
	parts.add_box(Vector3(walls.x * AWNING_WIDTH_RATIO, AWNING_THICKNESS * 1.5, AWNING_STRIPE_DEPTH),
		awning_centre + Vector3(0.0, -AWNING_STRIPE_DROP, AWNING_DEPTH / 2.0), colour)


static func _add_park(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	parts.add_box(Vector3(area.x * BUILDING_FOOTPRINT_FILL, height, area.y * BUILDING_FOOTPRINT_FILL), Vector3(0.0, height / 2.0, 0.0), colour)
	var path_height: float = height + MARKING_THICKNESS
	parts.add_box(Vector3(PARK_PATH_WIDTH, path_height, area.y * BUILDING_FOOTPRINT_FILL), Vector3(0.0, path_height / 2.0, 0.0), PATH_COLOUR)
	for corner: Vector2 in PARK_TREE_SPOTS:
		_add_tree(parts, Vector3(corner.x * area.x, height, corner.y * area.y), PARK_TREE_HEIGHT, TREE_COLOUR)


static func _add_plaza(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	parts.add_box(Vector3(area.x * BUILDING_FOOTPRINT_FILL, height, area.y * BUILDING_FOOTPRINT_FILL), Vector3(0.0, height / 2.0, 0.0), colour)
	_add_fountain(parts, Vector3.UP * height, Vector2.ONE * CELL_SIZE, FOUNTAIN_HEIGHT, FOUNTAIN_STONE_COLOUR)
	for corner: Vector2 in PARK_TREE_SPOTS:
		_add_tree(parts, Vector3(corner.x * area.x * PLAZA_TREE_SPREAD, height, corner.y * area.y * PLAZA_TREE_SPREAD), PARK_TREE_HEIGHT, TREE_COLOUR)


## A trunk plus round canopy standing at [param base] (canopy top at base + height).
static func _add_tree(parts: MeshParts, base: Vector3, height: float, colour: Color) -> void:
	var trunk_height: float = height * TRUNK_HEIGHT_RATIO
	parts.add_cylinder(TRUNK_RADIUS, TRUNK_RADIUS, trunk_height, base + Vector3.UP * trunk_height / 2.0, TRUNK_COLOUR, TRUNK_SEGMENTS)
	var canopy_radius: float = height * CANOPY_RADIUS_RATIO
	parts.add_sphere(canopy_radius, base + Vector3.UP * (height - canopy_radius), colour)


static func _add_bench(parts: MeshParts, colour: Color) -> void:
	parts.add_box(BENCH_SEAT_SIZE, Vector3(0.0, BENCH_SEAT_HEIGHT, 0.0), colour)
	# Back on the far (-z) side so people sit facing the front.
	parts.add_box(BENCH_BACK_SIZE, Vector3(0.0, BENCH_SEAT_HEIGHT + BENCH_BACK_SIZE.y / 2.0, -BENCH_SEAT_SIZE.z / 2.0), colour)
	for side: float in [-1.0, 1.0]:
		parts.add_box(BENCH_LEG_SIZE, Vector3(side * (BENCH_SEAT_SIZE.x / 2.0 - BENCH_LEG_SIZE.x), BENCH_LEG_SIZE.y / 2.0, 0.0), BENCH_LEG_COLOUR)


static func _add_flower_bed(parts: MeshParts, area: Vector2, height: float, colour: Color) -> void:
	parts.add_box(Vector3(area.x * FLOWER_BED_FILL, height, area.y * FLOWER_BED_FILL), Vector3(0.0, height / 2.0, 0.0), colour)
	for index: int in FLOWER_SPOTS.size():
		var spot: Vector3 = Vector3(FLOWER_SPOTS[index].x * area.x, height + FLOWER_RADIUS, FLOWER_SPOTS[index].y * area.y)
		parts.add_sphere(FLOWER_RADIUS, spot, FLOWER_COLOURS[index % FLOWER_COLOURS.size()], MeshParts.SMALL_SEGMENTS, MeshParts.SMALL_RINGS)


## A round basin with water and a spout, standing at [param base].
static func _add_fountain(parts: MeshParts, base: Vector3, area: Vector2, height: float, colour: Color) -> void:
	var radius: float = minf(area.x, area.y) * FOUNTAIN_RADIUS_RATIO
	var basin_height: float = height * FOUNTAIN_BASIN_RATIO
	parts.add_cylinder(radius, radius, basin_height, base + Vector3.UP * basin_height / 2.0, colour, BASIN_SEGMENTS)
	var water_radius: float = radius * FOUNTAIN_WATER_RATIO
	parts.add_cylinder(water_radius, water_radius, MARKING_THICKNESS, base + Vector3.UP * (basin_height + MARKING_THICKNESS / 2.0), WATER_COLOUR, BASIN_SEGMENTS)
	parts.add_box(Vector3(FOUNTAIN_SPOUT_WIDTH, height, FOUNTAIN_SPOUT_WIDTH), base + Vector3.UP * height / 2.0, colour)


## Walls box centred on the footprint.
static func _add_walls(parts: MeshParts, walls: Vector2, height: float, colour: Color) -> void:
	parts.add_box(Vector3(walls.x, height, walls.y), Vector3(0.0, height / 2.0, 0.0), colour)


## Door (centre of the front face) and a window either side when there is
## room, so the entrance side is obvious.
static func _add_front_details(parts: MeshParts, walls: Vector2, height: float) -> void:
	if height < DOOR_SIZE.y + DOOR_HEADROOM:
		return
	var front_z: float = walls.y / 2.0 + DOOR_SIZE.z / 2.0
	parts.add_box(DOOR_SIZE, Vector3(0.0, DOOR_SIZE.y / 2.0, front_z), DOOR_COLOUR)
	if walls.x < WINDOWS_MIN_WIDTH:
		return
	for side: float in [-1.0, 1.0]:
		parts.add_box(WINDOW_SIZE, Vector3(side * walls.x * WINDOW_OFFSET_RATIO, minf(height * WINDOW_HEIGHT_RATIO, height - WINDOW_SIZE.y), front_z), WINDOW_COLOUR)


static func _add_road_slab(parts: MeshParts, colour: Color) -> void:
	parts.add_box(Vector3(CELL_SIZE, ROAD_HEIGHT, CELL_SIZE), Vector3(0.0, ROAD_HEIGHT / 2.0, 0.0), colour)


## Asphalt slab, pavement (side strips + corner squares, never
## overlapping, so no z-fighting), kerb stones, centre dashes, zebras.
static func _road_parts(connections: int, mid_crossing: bool) -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	_add_road_slab(parts, ROAD_COLOUR)
	var joined: Array[bool] = []
	for index: int in ROAD_SIDE_DIRECTIONS.size():
		joined.append(connections & (1 << index) != 0)
	_add_pavement(parts, joined)
	var joined_count: int = joined.count(true)
	var marking_y: float = ROAD_HEIGHT + MARKING_THICKNESS / 2.0
	for index: int in ROAD_SIDE_DIRECTIONS.size():
		if not joined[index]:
			continue
		var direction: Vector3 = ROAD_SIDE_DIRECTIONS[index]
		if joined_count >= 3:
			_add_zebra(parts, direction, SIDEWALK_WALK_LINE, CROSSING_DEPTH)
		else:
			var dash_centre: float = MARKING_DASH_START + MARKING_DASH_LENGTH / 2.0
			parts.add_box(_along(direction, MARKING_DASH_LENGTH, MARKING_WIDTH, MARKING_THICKNESS),
				direction * dash_centre + Vector3.UP * marking_y, MARKING_COLOUR)
	if mid_crossing and joined_count == 2:
		for index: int in ROAD_SIDE_DIRECTIONS.size():
			if joined[index]:
				_add_zebra(parts, ROAD_SIDE_DIRECTIONS[index], 0.0, CROSSING_MID_DEPTH)
				break
	return parts


## Pavement of a road cell whose sides are [param joined] (N, E, S, W).
## East/west strips run the full cell length; north/south strips fill
## between them; corner squares only where neither strip covers them.
static func _add_pavement(parts: MeshParts, joined: Array[bool]) -> void:
	var half: float = CELL_SIZE / 2.0
	var inner: float = ROAD_CARRIAGEWAY_HALF_WIDTH
	var top: float = ROAD_HEIGHT + SIDEWALK_RAISE
	var y: float = ROAD_HEIGHT + SIDEWALK_RAISE / 2.0
	var east_west: Array[float] = [1.0, -1.0]
	var north_south: Array[float] = [-1.0, 1.0]
	var has_strip_x: Dictionary = {1.0: not joined[1], -1.0: not joined[3]}
	var has_strip_z: Dictionary = {-1.0: not joined[0], 1.0: not joined[2]}
	for sx: float in east_west:
		if has_strip_x[sx]:
			_add_flat(parts, Rect2(minf(sx * inner, sx * half), -half, half - inner, CELL_SIZE), y, SIDEWALK_RAISE, SIDEWALK_COLOUR)
			# Kerb stone along the carriageway edge (where asphalt meets it).
			var z_from: float = -half if joined[0] else -inner
			var z_to: float = half if joined[2] else inner
			var kerb_x: float = sx * inner if sx > 0.0 else sx * inner - KERB_WIDTH
			_add_flat(parts, Rect2(kerb_x, z_from, KERB_WIDTH, z_to - z_from), top, MARKING_THICKNESS, KERB_COLOUR)
	for sz: float in north_south:
		if has_strip_z[sz]:
			var x_from: float = -inner if has_strip_x[-1.0] else -half
			var x_to: float = inner if has_strip_x[1.0] else half
			_add_flat(parts, Rect2(x_from, minf(sz * inner, sz * half), x_to - x_from, half - inner), y, SIDEWALK_RAISE, SIDEWALK_COLOUR)
			var kerb_from: float = -half if joined[3] else -inner
			var kerb_to: float = half if joined[1] else inner
			var kerb_z: float = sz * inner if sz > 0.0 else sz * inner - KERB_WIDTH
			_add_flat(parts, Rect2(kerb_from, kerb_z, kerb_to - kerb_from, KERB_WIDTH), top, MARKING_THICKNESS, KERB_COLOUR)
	for sx: float in east_west:
		for sz: float in north_south:
			if has_strip_x[sx] or has_strip_z[sz]:
				continue
			# Both sides joined: a pavement square in the corner between two arms.
			var corner: Rect2 = Rect2(minf(sx * inner, sx * half), minf(sz * inner, sz * half), half - inner, half - inner)
			_add_flat(parts, corner, y, SIDEWALK_RAISE, SIDEWALK_COLOUR)
			var kerb_x: float = sx * inner if sx > 0.0 else sx * inner - KERB_WIDTH
			var kerb_z: float = sz * inner if sz > 0.0 else sz * inner - KERB_WIDTH
			_add_flat(parts, Rect2(kerb_x, corner.position.y, KERB_WIDTH, corner.size.y), top, MARKING_THICKNESS, KERB_COLOUR)
			_add_flat(parts, Rect2(corner.position.x, kerb_z, corner.size.x, KERB_WIDTH), top, MARKING_THICKNESS, KERB_COLOUR)


## Zebra stripes across the arm towards [param direction], centred
## [param distance] from the cell centre, [param depth] along the traffic.
static func _add_zebra(parts: MeshParts, direction: Vector3, distance: float, depth: float) -> void:
	var across: Vector3 = Vector3(-direction.z, 0.0, direction.x)
	var spacing: float = ROAD_CARRIAGEWAY_HALF_WIDTH * 2.0 / CROSSING_STRIPES
	var y: float = ROAD_HEIGHT + MARKING_THICKNESS / 2.0
	for stripe: int in CROSSING_STRIPES:
		var lateral: float = -ROAD_CARRIAGEWAY_HALF_WIDTH + spacing * (stripe + 0.5)
		parts.add_box(_along(direction, depth, CROSSING_STRIPE_WIDTH, MARKING_THICKNESS),
			direction * distance + across * lateral + Vector3.UP * y, CROSSING_COLOUR)


## Box size [param length] along [param direction] (x or z), [param width] across.
static func _along(direction: Vector3, length: float, width: float, thickness: float) -> Vector3:
	return Vector3(length, thickness, width) if absf(direction.x) > 0.0 else Vector3(width, thickness, length)


## A flat box covering [param area] (x, z in the cell), [param height]
## thick, centred at height [param y_centre].
static func _add_flat(parts: MeshParts, area: Rect2, y_centre: float, height: float, colour: Color) -> void:
	var centre: Vector2 = area.get_center()
	parts.add_box(Vector3(area.size.x, height, area.size.y), Vector3(centre.x, y_centre, centre.y), colour)


## Checkerboard top (one quad per cell) plus the four edge faces, so the
## district edge still reads as a raised slab over the outskirts.
static func _ground_parts(cells: Vector2i) -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	var half: Vector2 = Vector2(cells) * CELL_SIZE / 2.0
	for x: int in cells.x:
		for z: int in cells.y:
			var colour: Color = GRASS_COLOUR if (x + z) % 2 == 0 else GRASS_ALT_COLOUR
			var corner: Vector2 = Vector2(x, z) * CELL_SIZE - half
			parts.add_flat_quad(corner, corner + Vector2.ONE * CELL_SIZE, 0.0, colour)
	# Edge faces: paper-thin boxes along each side (their tops hide under the quads).
	const EDGE: float = 0.001
	var edge_y: float = -GROUND_TILE_THICKNESS / 2.0
	for side: float in [-1.0, 1.0]:
		parts.add_box(Vector3(half.x * 2.0, GROUND_TILE_THICKNESS, EDGE), Vector3(0.0, edge_y, side * (half.y - EDGE / 2.0)), GRASS_ALT_COLOUR)
		parts.add_box(Vector3(EDGE, GROUND_TILE_THICKNESS, half.y * 2.0), Vector3(side * (half.x - EDGE / 2.0), edge_y, 0.0), GRASS_ALT_COLOUR)
	return parts


# --- Play sign (buildings that host a mini-game) --------------------------------

## Accent-coloured trim around the roof edge (reads from above when zoomed
## out) and a sign board with a white "play" triangle standing on the
## front of the roof. Sizes from data/markers.json "sign".
static func _add_play_sign(parts: MeshParts, area: Vector2, height: float) -> void:
	var settings: Dictionary = GameData.get_table(MARKERS_TABLE).get("sign", {})
	var accent: Color = get_play_accent_colour()
	var walls: Vector2 = area * BUILDING_FOOTPRINT_FILL
	var roof_top: float = height + ROOF_THICKNESS
	var trim_height: float = _sign_value(settings, "trim_height")
	var trim_width: float = _sign_value(settings, "trim_width")
	var outer: Vector2 = walls + Vector2.ONE * ROOF_OVERHANG * 2.0
	for side: float in [-1.0, 1.0]:
		parts.add_box(Vector3(outer.x, trim_height, trim_width), Vector3(0.0, roof_top + trim_height / 2.0, side * (outer.y - trim_width) / 2.0), accent)
		parts.add_box(Vector3(trim_width, trim_height, outer.y), Vector3(side * (outer.x - trim_width) / 2.0, roof_top + trim_height / 2.0, 0.0), accent)
	var board_size: Vector3 = Vector3(
		minf(walls.x * _sign_value(settings, "board_width_ratio"), _sign_value(settings, "board_max_width")),
		_sign_value(settings, "board_height"), _sign_value(settings, "board_depth"))
	var post_height: float = _sign_value(settings, "post_height")
	var sign_base: Vector3 = Vector3(0.0, roof_top, walls.y / 2.0 - board_size.z - trim_width)
	for side: float in [-1.0, 1.0]:
		parts.add_box(Vector3(SIGN_POST_WIDTH, post_height, SIGN_POST_WIDTH),
			sign_base + Vector3(side * board_size.x * 0.35, post_height / 2.0, 0.0), accent.darkened(ROOF_DARKEN))
	var board_y: float = post_height + board_size.y / 2.0
	parts.add_box(board_size, sign_base + Vector3.UP * board_y, accent)
	# A "play" triangle pointing right, on the street side of the board.
	var emblem_colour: Color = Color.from_string(String(settings.get("emblem_colour", "")), Color.WHITE)
	parts.add_prism(Vector3(SIGN_EMBLEM_SIZE, SIGN_EMBLEM_SIZE, SIGN_EMBLEM_DEPTH),
		sign_base + Vector3(SIGN_EMBLEM_SIZE * 0.1, board_y, board_size.z / 2.0 + SIGN_EMBLEM_DEPTH / 2.0),
		emblem_colour, Basis(Vector3.BACK, -PI / 2.0))


static func _sign_value(settings: Dictionary, key: String) -> float:
	return float(settings.get(key, SIGN_DEFAULTS[key]))


# --- Ambient vehicles and townsfolk (one merged mesh each) ------------------------

## One shared material that colours meshes by their vertex colours. Every
## merged placeholder mesh (buildings, roads, ground, furniture, vehicles,
## townsfolk) uses it, so the whole town shares one material.
static func get_vertex_colour_material() -> StandardMaterial3D:
	const KEY: String = "vertex_colour"
	if not _material_cache.has(KEY):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = MATERIAL_ROUGHNESS
		_material_cache[KEY] = material
	return _material_cache[KEY]


## A small low-poly vehicle as one mesh (shared/cached per look): style
## [constant VEHICLE_CAR], [constant VEHICLE_VAN] or [constant VEHICLE_BUS],
## painted [param body_colour]. Origin on the ground at its centre, front
## facing +z. Draw it with [method get_vertex_colour_material].
static func create_vehicle_mesh(style: String, body_colour: Color) -> Mesh:
	var key: String = "vehicle_%s_%s" % [style, body_colour.to_html()]
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _vehicle_parts(style, body_colour).commit()
	return _merged_mesh_cache[key]


## Length (front to back, world units) of a vehicle style, for spacing.
static func get_vehicle_length(style: String) -> float:
	match style:
		VEHICLE_VAN:
			return 1.05
		VEHICLE_BUS:
			return 1.45
	return 0.95


## A townsperson (ambient pedestrian) as one mesh, cached per colours:
## same build as [method create_person] (legs, body, head, eyes, optional
## hair cap) but merged for speed. Origin at the feet, facing +z.
static func create_townsperson_mesh(body_colour: Color, hair_colour: Color = Color(0, 0, 0, 0)) -> Mesh:
	var key: String = "person_%s_%s" % [body_colour.to_html(), hair_colour.to_html()]
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _person_parts(body_colour, hair_colour).commit()
	return _merged_mesh_cache[key]


## Width (side to side, world units) of a vehicle style, before scaling.
static func get_vehicle_width(style: String) -> float:
	match style:
		VEHICLE_VAN, VEHICLE_BUS:
			# A bus is no wider than a van: two must pass in the two lanes.
			return 0.52
	return 0.5


## A vehicle facing +z. Front and back must be unmistakable from above at
## the city's zoom: a bonnet, a big dark sloping windscreen and pale
## headlights in front; a small rear window and red lights behind.
static func _vehicle_parts(style: String, body: Color) -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	var length: float = get_vehicle_length(style)
	var width: float = get_vehicle_width(style)
	var half: float = length / 2.0
	var roof: Color = body.lightened(VEHICLE_ROOF_LIGHTEN)
	match style:
		VEHICLE_VAN:
			parts.add_box(Vector3(width, 0.4, length * 0.7), Vector3(0.0, 0.34, -length * 0.15), body)
			parts.add_box(Vector3(width - 0.04, 0.04, length * 0.66), Vector3(0.0, 0.56, -length * 0.15), roof)
			parts.add_box(Vector3(width, 0.2, length * 0.3), Vector3(0.0, 0.24, length * 0.35), body)
			_add_windscreen(parts, width - 0.06, 0.24, Vector3(0.0, 0.41, length * 0.235), WINDSCREEN_SLOPE)
			parts.add_box(Vector3(width + 0.01, 0.13, length * 0.18), Vector3(0.0, 0.44, length * 0.06), WINDSCREEN_COLOUR)
			parts.add_box(Vector3(width * 0.5, 0.12, 0.02), Vector3(0.0, 0.44, -half), WINDSCREEN_COLOUR)
		VEHICLE_BUS:
			parts.add_box(Vector3(width, 0.5, length), Vector3(0.0, 0.37, 0.0), body)
			parts.add_box(Vector3(width + 0.01, 0.14, length * 0.76), Vector3(0.0, 0.47, -length * 0.07), GLASS_COLOUR)
			parts.add_box(Vector3(width - 0.04, 0.04, length - 0.2), Vector3(0.0, 0.64, -0.08), roof.lightened(VEHICLE_ROOF_LIGHTEN))
			# The windscreen wraps over the front edge so it reads from above.
			parts.add_box(Vector3(width - 0.05, 0.27, 0.1), Vector3(0.0, 0.505, half - 0.03), WINDSCREEN_COLOUR)
		_:
			parts.add_box(Vector3(width, 0.19, length), Vector3(0.0, 0.185, 0.0), body)
			parts.add_box(Vector3(width - 0.08, 0.17, length * 0.4), Vector3(0.0, 0.36, -length * 0.13), body)
			parts.add_box(Vector3(width - 0.1, 0.03, length * 0.36), Vector3(0.0, 0.455, -length * 0.13), roof)
			_add_windscreen(parts, width - 0.1, 0.24, Vector3(0.0, 0.345, length * 0.1), WINDSCREEN_SLOPE)
			parts.add_box(Vector3(width - 0.07, 0.1, length * 0.3), Vector3(0.0, 0.37, -length * 0.13), WINDSCREEN_COLOUR)
			parts.add_box(Vector3(width - 0.14, 0.11, 0.03), Vector3(0.0, 0.37, -length * 0.33), WINDSCREEN_COLOUR)
	for end: float in [-1.0, 1.0]:
		parts.add_box(Vector3(width - 0.02, 0.07, 0.04), Vector3(0.0, 0.12, end * half), BUMPER_COLOUR)
	var turned: Basis = Basis(Vector3.BACK, PI / 2.0)
	for side: float in [-1.0, 1.0]:
		# Lights wrap a little over the edge, so they show from above too.
		parts.add_box(Vector3(0.12, 0.08, 0.05), Vector3(side * (width / 2.0 - 0.08), 0.245, half), HEADLIGHT_COLOUR)
		parts.add_box(Vector3(0.1, 0.07, 0.03), Vector3(side * (width / 2.0 - 0.07), 0.25, -half), TAIL_LIGHT_COLOUR)
		for end: float in [-1.0, 1.0]:
			parts.add_cylinder(WHEEL_RADIUS, WHEEL_RADIUS, WHEEL_WIDTH,
				Vector3(side * (width / 2.0 - WHEEL_WIDTH / 3.0), WHEEL_RADIUS, end * length * VEHICLE_AXLE_SHARE), WHEEL_COLOUR, LOW_POLY_SEGMENTS, turned)
	return parts


## A dark pane leaning back by [param slope] radians, facing forwards and up.
static func _add_windscreen(parts: MeshParts, width: float, height: float, centre: Vector3, slope: float) -> void:
	parts.add_box(Vector3(width, height, 0.05), centre, WINDSCREEN_COLOUR, Basis(Vector3.RIGHT, -slope))


## A kerbside parking bay (see BAY_*): origin on the road's centre line in
## the middle of the bay, traffic beside it heading +z, the bay on its
## right-hand side (-x).
static func get_parking_bay_mesh() -> Mesh:
	var key: String = "parking_bay"
	if not _merged_mesh_cache.has(key):
		var parts: MeshParts = MeshParts.new()
		var inner: float = ROAD_CARRIAGEWAY_HALF_WIDTH
		var pavement_height: float = ROAD_HEIGHT + SIDEWALK_RAISE
		# Pavement carried on behind the bay, over the edge of the next cell.
		var behind: float = BAY_WALK_OUTER - CELL_SIZE / 2.0
		parts.add_box(Vector3(behind, pavement_height, BAY_WALK_LENGTH.y - BAY_WALK_LENGTH.x),
			Vector3(-CELL_SIZE / 2.0 - behind / 2.0, pavement_height / 2.0, (BAY_WALK_LENGTH.x + BAY_WALK_LENGTH.y) / 2.0), SIDEWALK_COLOUR)
		# Kerb line round it first, the paving a little smaller on top.
		parts.add_flat_shape(_bay_outline(inner - 0.005, KERB_WIDTH), BAY_HEIGHT - 0.002, KERB_COLOUR)
		parts.add_flat_shape(_bay_outline(inner - 0.005, 0.0), BAY_HEIGHT + 0.001, BAY_COLOUR)
		for end: float in [BAY_LENGTH.x + 0.12, BAY_LENGTH.y]:
			parts.add_flat_quad(Vector2(-BAY_OUTER, end - MARKING_WIDTH / 2.0), Vector2(-inner - 0.03, end), BAY_HEIGHT + 0.003, CROSSING_COLOUR)
		_merged_mesh_cache[key] = parts.commit()
	return _merged_mesh_cache[key]


## The road from the district edge into a tunnel (see TUNNEL_*): origin on
## the edge in the middle of the road, heading out of town along +z.
static func get_tunnel_road_mesh() -> Mesh:
	var key: String = "tunnel_road"
	if not _merged_mesh_cache.has(key):
		_merged_mesh_cache[key] = _tunnel_road_parts().commit()
	return _merged_mesh_cache[key]


## Corners of a bay's paving, [param grow] wider on its outer edges.
static func _bay_outline(inner: float, grow: float) -> PackedVector2Array:
	return [Vector2(-inner, BAY_MOUTH.x - grow), Vector2(-BAY_OUTER - grow, BAY_LENGTH.x - grow),
		Vector2(-BAY_OUTER - grow, BAY_LENGTH.y + grow), Vector2(-inner, BAY_MOUTH.y + grow)]


static func _tunnel_road_parts() -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	var reach: float = TUNNEL_DISTANCE + 0.1
	var inner: float = ROAD_CARRIAGEWAY_HALF_WIDTH
	parts.add_box(Vector3(CELL_SIZE, ROAD_HEIGHT * 2.0, reach), Vector3(0.0, 0.0, reach / 2.0), ROAD_COLOUR)
	for side: float in [-1.0, 1.0]:
		var pavement: float = CELL_SIZE / 2.0 - inner
		parts.add_box(Vector3(pavement, SIDEWALK_RAISE, reach), Vector3(side * (inner + pavement / 2.0), ROAD_HEIGHT + SIDEWALK_RAISE / 2.0, reach / 2.0), SIDEWALK_COLOUR)
		parts.add_box(Vector3(KERB_WIDTH, MARKING_THICKNESS, reach), Vector3(side * (inner + KERB_WIDTH / 2.0), ROAD_HEIGHT + SIDEWALK_RAISE, reach / 2.0), KERB_COLOUR)
	var dash: float = MARKING_DASH_START + MARKING_DASH_LENGTH / 2.0
	while dash < TUNNEL_DISTANCE:
		parts.add_box(Vector3(MARKING_WIDTH, MARKING_THICKNESS, MARKING_DASH_LENGTH), Vector3(0.0, ROAD_HEIGHT + MARKING_THICKNESS / 2.0, dash), MARKING_COLOUR)
		dash += CELL_SIZE / 2.0
	# A stone front with a dark opening; the hill behind hides the car.
	var wall_z: float = TUNNEL_DISTANCE + TUNNEL_WALL.z / 2.0
	parts.add_box(TUNNEL_WALL, Vector3(0.0, TUNNEL_WALL.y / 2.0, wall_z), TUNNEL_WALL_COLOUR)
	parts.add_box(Vector3(TUNNEL_WALL.x + 0.16, 0.12, TUNNEL_WALL.z + 0.12), Vector3(0.0, TUNNEL_WALL.y + 0.04, wall_z), TUNNEL_TRIM_COLOUR)
	parts.add_box(Vector3(TUNNEL_OPENING.x + 0.2, TUNNEL_OPENING.y + 0.1, 0.06), Vector3(0.0, (TUNNEL_OPENING.y + 0.1) / 2.0, TUNNEL_DISTANCE - 0.01), TUNNEL_TRIM_COLOUR)
	parts.add_box(Vector3(TUNNEL_OPENING.x, TUNNEL_OPENING.y, TUNNEL_LENGTH), Vector3(0.0, TUNNEL_OPENING.y / 2.0, TUNNEL_DISTANCE - 0.05 + TUNNEL_LENGTH / 2.0), TUNNEL_DARK_COLOUR)
	var hill_centre: Vector3 = Vector3(0.0, 0.0, TUNNEL_DISTANCE + TUNNEL_WALL.z + TUNNEL_HILL_RADII.z * TUNNEL_HILL_SETBACK)
	parts.add_sphere(1.0, hill_centre, TUNNEL_HILL_COLOUR, 16, 8, TUNNEL_HILL_RADII)
	for spot: Vector2 in [Vector2(-0.9, 0.5), Vector2(1.1, 0.0), Vector2(0.2, 1.1)]:
		_add_tree(parts, Vector3(spot.x, TUNNEL_HILL_RADII.y * 0.78, hill_centre.z + spot.y), PARK_TREE_HEIGHT, TREE_COLOUR)
	return parts


static func _person_parts(body_colour: Color, hair_colour: Color) -> MeshParts:
	var parts: MeshParts = MeshParts.new()
	for side: float in [-1.0, 1.0]:
		parts.add_box(PERSON_LEG_SIZE, Vector3(side * PERSON_LEG_SPACING, PERSON_LEG_SIZE.y / 2.0, 0.0), PERSON_LEG_COLOUR)
	parts.add_capsule(PERSON_RADIUS, PERSON_HEIGHT, Vector3.UP * (PERSON_BODY_LIFT + PERSON_HEIGHT / 2.0), body_colour)
	var head_centre: Vector3 = Vector3.UP * (PERSON_BODY_LIFT + PERSON_HEIGHT + PERSON_HEAD_RADIUS * 0.8)
	parts.add_sphere(PERSON_HEAD_RADIUS, head_centre, HEAD_COLOUR)
	if hair_colour.a > 0.0:
		parts.add_sphere(PERSON_HEAD_RADIUS, head_centre + Vector3(0.0, PERSON_HAIR_LIFT, -PERSON_HAIR_BACK_SHIFT), hair_colour,
			LOW_POLY_SEGMENTS, LOW_POLY_RINGS, PERSON_HAIR_SCALE)
	for side: float in [-1.0, 1.0]:
		parts.add_sphere(PERSON_EYE_RADIUS, head_centre + Vector3(side * PERSON_EYE_SPACING, PERSON_EYE_LIFT, PERSON_HEAD_RADIUS * 0.92),
			PERSON_EYE_COLOUR, MeshParts.SMALL_SEGMENTS, MeshParts.SMALL_RINGS)
	return parts
