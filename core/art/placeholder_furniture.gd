## Procedural placeholder furniture and room shells for the home interior
## (static). Reached through [method PlaceholderArt.create_furniture] /
## [method PlaceholderArt.create_room]; kept in its own file because it is
## a lot of small shapes.
##
## Each piece is built from boxes, cylinders and spheres inside its
## footprint (width x depth in world units) and height, so it scales with
## the data, and baked into ONE vertex-coloured mesh ([MeshParts], cached
## per look) - one draw call per piece, one for the whole room shell. Origin at the footprint centre on the floor; the front (where
## you sit, open the door, watch the screen) faces +z. Silhouettes are kept
## distinct so items read at a glance: a bed has a pillow and headboard, a
## sofa arms and a back, a fridge is tall with a handle, and so on.
class_name PlaceholderFurniture
extends RefCounted

## Values of a furniture definition's "style" (data/furniture.json).
const STYLE_CHAIR: String = "chair"
const STYLE_ARMCHAIR: String = "armchair"
const STYLE_SOFA: String = "sofa"
const STYLE_BED: String = "bed"
const STYLE_BUNK_BED: String = "bunk_bed"
const STYLE_TABLE: String = "table"
const STYLE_FRIDGE: String = "fridge"
const STYLE_STOVE: String = "stove"
const STYLE_COUNTER: String = "counter"
const STYLE_SCREEN: String = "screen"
const STYLE_BOOKSHELF: String = "bookshelf"
const STYLE_GAME_TABLE: String = "game_table"
const STYLE_PIANO: String = "piano"
const STYLE_LAMP: String = "lamp"
const STYLE_RUG: String = "rug"
const STYLE_SIDE_TABLE: String = "side_table"
const STYLE_PLANT: String = "plant"
const STYLE_FERN: String = "fern"

## Share of the footprint a piece fills, leaving a little floor around it.
const FILL: float = 0.88

## Default height when a definition has none.
const DEFAULT_HEIGHT: float = 0.8

## Shared accent colours.
const WOOD_COLOUR: Color = Color(0.55, 0.38, 0.24)
const DARK_COLOUR: Color = Color(0.2, 0.21, 0.24)
const METAL_COLOUR: Color = Color(0.7, 0.72, 0.75)
const LINEN_COLOUR: Color = Color(0.97, 0.96, 0.92)
const SCREEN_GLOW_COLOUR: Color = Color(0.45, 0.75, 0.95)
const POT_COLOUR: Color = Color(0.78, 0.45, 0.3)
const LEAF_COLOUR: Color = Color(0.3, 0.62, 0.32)
const BURNER_COLOUR: Color = Color(0.15, 0.15, 0.16)
const BOOK_COLOURS: Array[Color] = [Color(0.8, 0.3, 0.3), Color(0.3, 0.5, 0.8), Color(0.9, 0.75, 0.3), Color(0.4, 0.65, 0.4)]
const KEY_COLOUR: Color = Color(0.96, 0.96, 0.94)

## Seats (chair, armchair, sofa): seat height and thickness, back and arm
## sizes as shares of the piece.
const SEAT_HEIGHT_RATIO: float = 0.5
const SEAT_THICKNESS_RATIO: float = 0.18
const BACK_DEPTH_RATIO: float = 0.22
const ARM_WIDTH: float = 0.14
const ARM_HEIGHT_RATIO: float = 0.72
const CHAIR_LEG_SIZE: float = 0.06

## Beds: frame and mattress heights, headboard and pillow proportions.
const BED_FRAME_HEIGHT_RATIO: float = 0.45
const MATTRESS_THICKNESS_RATIO: float = 0.25
const HEADBOARD_DEPTH: float = 0.08
const PILLOW_DEPTH_RATIO: float = 0.16
const PILLOW_THICKNESS: float = 0.1
const BLANKET_DEPTH_RATIO: float = 0.55
const BUNK_POST_SIZE: float = 0.07

## Tables: top thickness and leg size.
const TABLE_TOP_THICKNESS: float = 0.06
const TABLE_LEG_SIZE: float = 0.07

## Kitchen: fridge door split and handle, stove burners, counter top.
const FRIDGE_SPLIT_RATIO: float = 0.62
const HANDLE_SIZE: Vector3 = Vector3(0.04, 0.3, 0.04)
const BURNER_RADIUS_RATIO: float = 0.16
const BURNER_HEIGHT: float = 0.02
const OVEN_WINDOW_RATIO: Vector2 = Vector2(0.6, 0.35)
const COUNTER_TOP_THICKNESS: float = 0.05

## Screen on a low stand.
const SCREEN_STAND_HEIGHT_RATIO: float = 0.35
const SCREEN_THICKNESS: float = 0.06
const SCREEN_BEZEL: float = 0.05

## Bookshelf: shelf count and book proportions.
const SHELF_COUNT: int = 4
const SHELF_THICKNESS: float = 0.04
const BOOKS_PER_SHELF: int = 5
const BOOK_FILL_RATIO: float = 0.7

## Game table: round top with a checkered board.
const GAME_BOARD_RATIO: float = 0.55
const GAME_BOARD_SQUARES: int = 4

## Piano: keyboard shelf.
const PIANO_KEYBOARD_HEIGHT_RATIO: float = 0.55
const PIANO_KEYBOARD_DEPTH: float = 0.22

## Lamp: base, pole and shade.
const LAMP_BASE_RADIUS: float = 0.16
const LAMP_POLE_RADIUS: float = 0.025
const LAMP_SHADE_HEIGHT_RATIO: float = 0.25
const LAMP_SHADE_RADII: Vector2 = Vector2(0.12, 0.22)

## Rug: a flat disc.
const RUG_THICKNESS: float = 0.03
const RUG_BORDER_RATIO: float = 0.8

## Plants: pot size and leaf balls.
const POT_HEIGHT_RATIO: float = 0.35
const POT_RADIUS: float = 0.17
const PLANT_LEAF_RADIUS_RATIO: float = 0.3
const FERN_FROND_COUNT: int = 5
const FERN_FROND_SIZE: Vector3 = Vector3(0.12, 0.5, 0.04)
const FERN_FROND_TILT: float = 0.55

## Room shell: floor boards, walls, skirting and a window.
const FLOOR_THICKNESS: float = 0.08
const FLOOR_COLOUR: Color = Color(0.72, 0.53, 0.36)
const FLOOR_ALT_COLOUR: Color = Color(0.67, 0.49, 0.33)
const WALL_THICKNESS: float = 0.12
const WALL_COLOUR: Color = Color(0.93, 0.85, 0.74)
const WALL_SIDE_COLOUR: Color = Color(0.86, 0.78, 0.7)
const SKIRTING_HEIGHT: float = 0.1
const SKIRTING_COLOUR: Color = Color(0.62, 0.45, 0.32)
const WINDOW_SIZE: Vector2 = Vector2(1.4, 0.9)
const WINDOW_SILL_HEIGHT: float = 1.0
const WINDOW_GLASS_COLOUR: Color = Color(0.7, 0.86, 0.96)
const WINDOW_FRAME_COLOUR: Color = Color(1.0, 1.0, 1.0)
const WINDOW_FRAME_WIDTH: float = 0.06

## Baked meshes by look (furniture pieces and room shells).
static var _mesh_cache: Dictionary = {}


## A placeholder piece for [param definition] (data/furniture.json entry),
## with footprint cells of [param cell_size] world units.
static func create(definition: Dictionary, cell_size: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(definition.get("id", "Furniture")).to_pascal_case()
	var key: String = "furniture|%s|%s|%s|%s|%s|%s" % [definition.get("id", ""), definition.get("style", ""),
		definition.get("colour", ""), definition.get("height", ""), definition.get("footprint", ""), cell_size]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = _piece_parts(definition, cell_size).commit()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = PlaceholderArt.MESH_NODE_NAME
	instance.mesh = _mesh_cache[key]
	# A rug lies flat on the floor: its shadow would be invisible.
	if String(definition.get("style", "")) == STYLE_RUG:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return root


static func _piece_parts(definition: Dictionary, cell_size: float) -> MeshParts:
	var root: MeshParts = MeshParts.new()
	var footprint: Array = definition.get("footprint", [1, 1])
	var size: Vector3 = Vector3(float(footprint[0]) * cell_size * FILL, float(definition.get("height", DEFAULT_HEIGHT)), float(footprint[1]) * cell_size * FILL)
	var colour: Color = PlaceholderArt.colour_from_definition(definition)
	match String(definition.get("style", "")):
		STYLE_CHAIR:
			_add_chair(root, size, colour)
		STYLE_ARMCHAIR:
			_add_sofa(root, size, colour)
		STYLE_SOFA:
			_add_sofa(root, size, colour)
		STYLE_BED:
			_add_bed(root, size, colour, 0.0)
		STYLE_BUNK_BED:
			_add_bunk_bed(root, size, colour)
		STYLE_TABLE:
			_add_table(root, size, colour)
		STYLE_FRIDGE:
			_add_fridge(root, size, colour)
		STYLE_STOVE:
			_add_stove(root, size, colour)
		STYLE_COUNTER:
			_add_counter(root, size, colour)
		STYLE_SCREEN:
			_add_screen(root, size, colour)
		STYLE_BOOKSHELF:
			_add_bookshelf(root, size, colour)
		STYLE_GAME_TABLE:
			_add_game_table(root, size, colour)
		STYLE_PIANO:
			_add_piano(root, size, colour)
		STYLE_LAMP:
			_add_lamp(root, size, colour)
		STYLE_RUG:
			_add_rug(root, size, colour)
		STYLE_SIDE_TABLE:
			_add_table(root, size, colour)
		STYLE_PLANT:
			_add_plant(root, size, colour)
		STYLE_FERN:
			_add_fern(root, size, colour)
		_:
			_box(root, size, Vector3(0.0, size.y / 2.0, 0.0), colour)
	return root


## A room of [param cells] floor cells ([param cell_size] world units
## each), centred on the origin with the floor top at y = 0, plus walls
## [param wall_height] tall along the north (-z) and west (-x) edges so a
## camera looking from the south-east sees inside.
static func create_room(cells: Vector2i, cell_size: float, wall_height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Room"
	var key: String = "room|%s|%s|%s" % [cells, cell_size, wall_height]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = _room_parts(cells, cell_size, wall_height).commit()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = PlaceholderArt.MESH_NODE_NAME
	instance.mesh = _mesh_cache[key]
	root.add_child(instance)
	return root


static func _room_parts(cells: Vector2i, cell_size: float, wall_height: float) -> MeshParts:
	var root: MeshParts = MeshParts.new()
	var half: Vector3 = Vector3(cells.x, 0.0, cells.y) * cell_size / 2.0
	for x: int in cells.x:
		for z: int in cells.y:
			var colour: Color = FLOOR_COLOUR if (x + z) % 2 == 0 else FLOOR_ALT_COLOUR
			_box(root, Vector3(cell_size, FLOOR_THICKNESS, cell_size), Vector3(x + 0.5, 0.0, z + 0.5) * cell_size - half + Vector3.DOWN * FLOOR_THICKNESS / 2.0, colour)
	var width: float = cells.x * cell_size
	var depth: float = cells.y * cell_size
	# North wall (runs along x), with a window in the middle.
	_box(root, Vector3(width + WALL_THICKNESS, wall_height, WALL_THICKNESS), Vector3(-WALL_THICKNESS / 2.0, wall_height / 2.0, -half.z - WALL_THICKNESS / 2.0), WALL_COLOUR)
	_box(root, Vector3(width, SKIRTING_HEIGHT, WALL_THICKNESS / 2.0), Vector3(0.0, SKIRTING_HEIGHT / 2.0, -half.z + WALL_THICKNESS / 4.0), SKIRTING_COLOUR)
	_add_window(root, Vector3(width * 0.15, WINDOW_SILL_HEIGHT + WINDOW_SIZE.y / 2.0, -half.z + 0.01), false)
	# West wall (runs along z), slightly shaded so the corner reads.
	_box(root, Vector3(WALL_THICKNESS, wall_height, depth), Vector3(-half.x - WALL_THICKNESS / 2.0, wall_height / 2.0, 0.0), WALL_SIDE_COLOUR)
	_box(root, Vector3(WALL_THICKNESS / 2.0, SKIRTING_HEIGHT, depth), Vector3(-half.x + WALL_THICKNESS / 4.0, SKIRTING_HEIGHT / 2.0, 0.0), SKIRTING_COLOUR)
	_add_window(root, Vector3(-half.x + 0.01, WINDOW_SILL_HEIGHT + WINDOW_SIZE.y / 2.0, 0.0), true)
	return root


# --- Pieces -------------------------------------------------------------------------

static func _add_chair(root: MeshParts, size: Vector3, colour: Color) -> void:
	var seat_y: float = size.y * SEAT_HEIGHT_RATIO
	var seat_size: Vector3 = Vector3(size.x * 0.7, size.y * SEAT_THICKNESS_RATIO * 0.5, size.z * 0.7)
	_box(root, seat_size, Vector3(0.0, seat_y, 0.0), colour)
	_box(root, Vector3(seat_size.x, size.y - seat_y, CHAIR_LEG_SIZE), Vector3(0.0, (size.y + seat_y) / 2.0, -seat_size.z / 2.0), colour)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot: Vector3 = Vector3(corner.x * (seat_size.x / 2.0 - CHAIR_LEG_SIZE), seat_y / 2.0, corner.y * (seat_size.z / 2.0 - CHAIR_LEG_SIZE))
		_box(root, Vector3(CHAIR_LEG_SIZE, seat_y, CHAIR_LEG_SIZE), spot, colour.darkened(0.25))


## Armchairs and sofas: a padded seat, a back along -z and an arm each side.
static func _add_sofa(root: MeshParts, size: Vector3, colour: Color) -> void:
	var seat_top: float = size.y * SEAT_HEIGHT_RATIO
	var back_depth: float = size.z * BACK_DEPTH_RATIO
	_box(root, Vector3(size.x, seat_top, size.z), Vector3(0.0, seat_top / 2.0, 0.0), colour)
	_box(root, Vector3(size.x, size.y - seat_top, back_depth), Vector3(0.0, (size.y + seat_top) / 2.0, -(size.z - back_depth) / 2.0), colour.darkened(0.12))
	var arm_height: float = size.y * ARM_HEIGHT_RATIO
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(ARM_WIDTH, arm_height, size.z), Vector3(side * (size.x - ARM_WIDTH) / 2.0, arm_height / 2.0, 0.0), colour.darkened(0.2))
	# Cushion line so wide sofas read as several seats.
	_box(root, Vector3(size.x - ARM_WIDTH * 2.0, SEAT_THICKNESS_RATIO * size.y * 0.3, size.z - back_depth), Vector3(0.0, seat_top + 0.01, back_depth / 2.0), colour.lightened(0.12))


## A bed with its headboard at -z: frame, mattress, pillow and a blanket
## over the foot end. [param lift] raises it (the top bunk).
static func _add_bed(root: MeshParts, size: Vector3, colour: Color, lift: float) -> void:
	var bed_height: float = minf(size.y, DEFAULT_HEIGHT)
	var frame_height: float = bed_height * BED_FRAME_HEIGHT_RATIO
	var mattress_thickness: float = bed_height * MATTRESS_THICKNESS_RATIO
	_box(root, Vector3(size.x, frame_height, size.z), Vector3(0.0, lift + frame_height / 2.0, 0.0), WOOD_COLOUR)
	var mattress_y: float = lift + frame_height + mattress_thickness / 2.0
	_box(root, Vector3(size.x * 0.94, mattress_thickness, size.z * 0.96), Vector3(0.0, mattress_y, 0.0), LINEN_COLOUR)
	if lift == 0.0:
		_box(root, Vector3(size.x, bed_height, HEADBOARD_DEPTH), Vector3(0.0, bed_height / 2.0, -(size.z - HEADBOARD_DEPTH) / 2.0), WOOD_COLOUR.darkened(0.15))
	var top: float = mattress_y + mattress_thickness / 2.0
	var pillow_depth: float = size.z * PILLOW_DEPTH_RATIO
	_box(root, Vector3(size.x * 0.75, PILLOW_THICKNESS, pillow_depth), Vector3(0.0, top + PILLOW_THICKNESS / 2.0, -size.z / 2.0 + HEADBOARD_DEPTH + pillow_depth / 2.0 + 0.03), LINEN_COLOUR.darkened(0.05))
	var blanket_depth: float = size.z * BLANKET_DEPTH_RATIO
	_box(root, Vector3(size.x * 0.98, PILLOW_THICKNESS * 0.5, blanket_depth), Vector3(0.0, top + PILLOW_THICKNESS * 0.25, size.z / 2.0 - blanket_depth / 2.0), colour)


static func _add_bunk_bed(root: MeshParts, size: Vector3, colour: Color) -> void:
	_add_bed(root, size, colour, 0.0)
	_add_bed(root, size, colour.darkened(0.15), size.y * 0.55)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot: Vector3 = Vector3(corner.x * (size.x - BUNK_POST_SIZE) / 2.0, size.y / 2.0, corner.y * (size.z - BUNK_POST_SIZE) / 2.0)
		_box(root, Vector3(BUNK_POST_SIZE, size.y, BUNK_POST_SIZE), spot, WOOD_COLOUR.darkened(0.1))


static func _add_table(root: MeshParts, size: Vector3, colour: Color) -> void:
	_box(root, Vector3(size.x, TABLE_TOP_THICKNESS, size.z), Vector3(0.0, size.y - TABLE_TOP_THICKNESS / 2.0, 0.0), colour)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot: Vector3 = Vector3(corner.x * (size.x / 2.0 - TABLE_LEG_SIZE), (size.y - TABLE_TOP_THICKNESS) / 2.0, corner.y * (size.z / 2.0 - TABLE_LEG_SIZE))
		_box(root, Vector3(TABLE_LEG_SIZE, size.y - TABLE_TOP_THICKNESS, TABLE_LEG_SIZE), spot, colour.darkened(0.2))


static func _add_fridge(root: MeshParts, size: Vector3, colour: Color) -> void:
	var body: Vector3 = Vector3(size.x * 0.8, size.y, size.z * 0.8)
	_box(root, body, Vector3(0.0, size.y / 2.0, 0.0), colour)
	var split_y: float = size.y * FRIDGE_SPLIT_RATIO
	_box(root, Vector3(body.x * 0.96, 0.02, 0.02), Vector3(0.0, split_y, body.z / 2.0 + 0.01), METAL_COLOUR.darkened(0.3))
	for handle_y: float in [split_y + HANDLE_SIZE.y * 0.8, split_y - HANDLE_SIZE.y * 0.8]:
		_box(root, HANDLE_SIZE, Vector3(body.x * 0.35, handle_y, body.z / 2.0 + HANDLE_SIZE.z), METAL_COLOUR.darkened(0.2))


static func _add_stove(root: MeshParts, size: Vector3, colour: Color) -> void:
	var body: Vector3 = Vector3(size.x * 0.9, size.y, size.z * 0.85)
	_box(root, body, Vector3(0.0, size.y / 2.0, 0.0), colour)
	var burner_radius: float = minf(body.x, body.z) * BURNER_RADIUS_RATIO
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_cylinder(root, burner_radius, BURNER_HEIGHT, Vector3(corner.x * body.x / 4.0, size.y + BURNER_HEIGHT / 2.0, corner.y * body.z / 4.0), BURNER_COLOUR)
	_box(root, Vector3(body.x * OVEN_WINDOW_RATIO.x, size.y * OVEN_WINDOW_RATIO.y, 0.02), Vector3(0.0, size.y * 0.4, body.z / 2.0 + 0.01), DARK_COLOUR)


static func _add_counter(root: MeshParts, size: Vector3, colour: Color) -> void:
	var body: Vector3 = Vector3(size.x, size.y - COUNTER_TOP_THICKNESS, size.z * 0.85)
	_box(root, body, Vector3(0.0, body.y / 2.0, 0.0), WOOD_COLOUR.lightened(0.2))
	_box(root, Vector3(size.x, COUNTER_TOP_THICKNESS, size.z), Vector3(0.0, size.y - COUNTER_TOP_THICKNESS / 2.0, 0.0), colour)
	# Cupboard doors.
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(size.x * 0.42, body.y * 0.75, 0.02), Vector3(side * size.x * 0.24, body.y / 2.0, body.z / 2.0 + 0.01), WOOD_COLOUR.lightened(0.35))


static func _add_screen(root: MeshParts, size: Vector3, colour: Color) -> void:
	var stand_height: float = size.y * SCREEN_STAND_HEIGHT_RATIO
	_box(root, Vector3(size.x, stand_height, size.z * 0.6), Vector3(0.0, stand_height / 2.0, -size.z * 0.15), WOOD_COLOUR)
	var panel_height: float = size.y - stand_height
	var panel_z: float = -size.z * 0.15
	_box(root, Vector3(size.x * 0.9, panel_height, SCREEN_THICKNESS), Vector3(0.0, stand_height + panel_height / 2.0, panel_z), colour)
	_box(root, Vector3(size.x * 0.9 - SCREEN_BEZEL * 2.0, panel_height - SCREEN_BEZEL * 2.0, 0.01), Vector3(0.0, stand_height + panel_height / 2.0, panel_z + SCREEN_THICKNESS / 2.0 + 0.005), SCREEN_GLOW_COLOUR)


static func _add_bookshelf(root: MeshParts, size: Vector3, colour: Color) -> void:
	var depth: float = size.z * 0.6
	var back_z: float = -size.z / 2.0 + depth / 2.0
	_box(root, Vector3(size.x, size.y, SHELF_THICKNESS), Vector3(0.0, size.y / 2.0, back_z - depth / 2.0), colour.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(SHELF_THICKNESS, size.y, depth), Vector3(side * (size.x - SHELF_THICKNESS) / 2.0, size.y / 2.0, back_z), colour)
	var gap: float = size.y / float(SHELF_COUNT)
	var book_width: float = (size.x - SHELF_THICKNESS * 2.0) / float(BOOKS_PER_SHELF + 1)
	for shelf: int in SHELF_COUNT + 1:
		_box(root, Vector3(size.x, SHELF_THICKNESS, depth), Vector3(0.0, shelf * gap + SHELF_THICKNESS / 2.0 - (SHELF_THICKNESS if shelf == SHELF_COUNT else 0.0), back_z), colour)
		if shelf == SHELF_COUNT:
			continue
		for book: int in BOOKS_PER_SHELF:
			var book_height: float = gap * BOOK_FILL_RATIO * (0.8 + 0.2 * float((book + shelf) % 3) / 2.0)
			var x: float = -size.x / 2.0 + SHELF_THICKNESS + book_width * (book + 0.75)
			_box(root, Vector3(book_width * 0.85, book_height, depth * 0.8), Vector3(x, shelf * gap + SHELF_THICKNESS + book_height / 2.0, back_z), BOOK_COLOURS[(book + shelf) % BOOK_COLOURS.size()])


static func _add_game_table(root: MeshParts, size: Vector3, colour: Color) -> void:
	var radius: float = minf(size.x, size.z) / 2.0
	_cylinder(root, radius, TABLE_TOP_THICKNESS, Vector3(0.0, size.y - TABLE_TOP_THICKNESS / 2.0, 0.0), WOOD_COLOUR)
	_cylinder(root, TABLE_LEG_SIZE, size.y - TABLE_TOP_THICKNESS, Vector3(0.0, (size.y - TABLE_TOP_THICKNESS) / 2.0, 0.0), WOOD_COLOUR.darkened(0.2))
	var board: float = radius * 2.0 * GAME_BOARD_RATIO
	var square: float = board / float(GAME_BOARD_SQUARES)
	for row: int in GAME_BOARD_SQUARES:
		for column: int in GAME_BOARD_SQUARES:
			var tint: Color = colour if (row + column) % 2 == 0 else LINEN_COLOUR
			var spot: Vector3 = Vector3(-board / 2.0 + square * (column + 0.5), size.y + 0.01, -board / 2.0 + square * (row + 0.5))
			_box(root, Vector3(square, 0.02, square), spot, tint)


static func _add_piano(root: MeshParts, size: Vector3, colour: Color) -> void:
	var body_depth: float = size.z * 0.55
	var body_z: float = -size.z / 2.0 + body_depth / 2.0
	_box(root, Vector3(size.x, size.y, body_depth), Vector3(0.0, size.y / 2.0, body_z), colour)
	var keys_y: float = size.y * PIANO_KEYBOARD_HEIGHT_RATIO
	var keys_z: float = body_z + body_depth / 2.0 + PIANO_KEYBOARD_DEPTH / 2.0
	_box(root, Vector3(size.x * 0.9, 0.05, PIANO_KEYBOARD_DEPTH), Vector3(0.0, keys_y, keys_z), colour)
	_box(root, Vector3(size.x * 0.86, 0.02, PIANO_KEYBOARD_DEPTH * 0.7), Vector3(0.0, keys_y + 0.035, keys_z + PIANO_KEYBOARD_DEPTH * 0.1), KEY_COLOUR)
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(TABLE_LEG_SIZE, keys_y, TABLE_LEG_SIZE), Vector3(side * size.x * 0.42, keys_y / 2.0, keys_z), colour)


static func _add_lamp(root: MeshParts, size: Vector3, colour: Color) -> void:
	_cylinder(root, LAMP_BASE_RADIUS, 0.04, Vector3(0.0, 0.02, 0.0), DARK_COLOUR)
	var shade_height: float = size.y * LAMP_SHADE_HEIGHT_RATIO
	_cylinder(root, LAMP_POLE_RADIUS, size.y - shade_height, Vector3(0.0, (size.y - shade_height) / 2.0, 0.0), DARK_COLOUR)
	root.add_cylinder(LAMP_SHADE_RADII.x, LAMP_SHADE_RADII.y, shade_height, Vector3(0.0, size.y - shade_height / 2.0, 0.0), colour)


static func _add_rug(root: MeshParts, size: Vector3, colour: Color) -> void:
	var radius: float = minf(size.x, size.z) / 2.0
	_cylinder(root, radius, RUG_THICKNESS, Vector3(0.0, RUG_THICKNESS / 2.0, 0.0), colour)
	_cylinder(root, radius * RUG_BORDER_RATIO, RUG_THICKNESS, Vector3(0.0, RUG_THICKNESS / 2.0 + 0.005, 0.0), colour.lightened(0.25))


static func _add_plant(root: MeshParts, size: Vector3, colour: Color) -> void:
	var pot_height: float = size.y * POT_HEIGHT_RATIO
	_cylinder(root, POT_RADIUS, pot_height, Vector3(0.0, pot_height / 2.0, 0.0), POT_COLOUR)
	var leaf_radius: float = size.y * PLANT_LEAF_RADIUS_RATIO
	root.add_sphere(leaf_radius, Vector3(0.0, size.y - leaf_radius, 0.0), colour)


static func _add_fern(root: MeshParts, size: Vector3, colour: Color) -> void:
	var pot_height: float = size.y * POT_HEIGHT_RATIO * 0.7
	_cylinder(root, POT_RADIUS, pot_height, Vector3(0.0, pot_height / 2.0, 0.0), POT_COLOUR.darkened(0.15))
	var frond_length: float = size.y - pot_height
	var frond_size: Vector3 = Vector3(FERN_FROND_SIZE.x, frond_length, FERN_FROND_SIZE.z)
	for index: int in FERN_FROND_COUNT:
		# Each frond leans out from the top of the pot, turned around it.
		var lean: Basis = Basis.from_euler(Vector3(FERN_FROND_TILT, TAU * index / FERN_FROND_COUNT, 0.0))
		var centre: Vector3 = Vector3.UP * pot_height + lean * (Vector3.UP * frond_length / 2.0)
		root.add_box(frond_size, centre, colour if index % 2 == 0 else LEAF_COLOUR, lean)
	_box(root, Vector3(FERN_FROND_SIZE.x, frond_length, FERN_FROND_SIZE.z), Vector3(0.0, pot_height + frond_length / 2.0, 0.0), colour)


## A window on a wall: glass with a white frame. [param on_west_wall]
## turns it to lie along z.
static func _add_window(root: MeshParts, centre: Vector3, on_west_wall: bool) -> void:
	var holder: MeshParts = MeshParts.new()
	_box(holder, Vector3(WINDOW_SIZE.x + WINDOW_FRAME_WIDTH * 2.0, WINDOW_SIZE.y + WINDOW_FRAME_WIDTH * 2.0, 0.02), Vector3.ZERO, WINDOW_FRAME_COLOUR)
	_box(holder, Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.03), Vector3(0.0, 0.0, 0.005), WINDOW_GLASS_COLOUR)
	_box(holder, Vector3(WINDOW_FRAME_WIDTH, WINDOW_SIZE.y, 0.04), Vector3(0.0, 0.0, 0.01), WINDOW_FRAME_COLOUR)
	_box(holder, Vector3(WINDOW_SIZE.x, WINDOW_FRAME_WIDTH, 0.04), Vector3(0.0, 0.0, 0.01), WINDOW_FRAME_COLOUR)
	var turn: Basis = Basis(Vector3.UP, PI / 2.0) if on_west_wall else Basis()
	root.add_parts(holder, Transform3D(turn, centre))


# --- Primitives ---------------------------------------------------------------------

static func _box(parts: MeshParts, size: Vector3, centre: Vector3, colour: Color) -> void:
	parts.add_box(size, centre, colour)


static func _cylinder(parts: MeshParts, radius: float, height: float, centre: Vector3, colour: Color) -> void:
	parts.add_cylinder(radius, radius, height, centre, colour)
