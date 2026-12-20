## Draws the home interior: the room shell, every placed furniture piece
## and the family members who are at home. Also answers "what is under
## this tap?" for furniture and members.
##
## A view only: it never changes the [HomeLayout]; [HomeScene] calls
## [method redraw_furniture] after changes. All meshes come from
## PlaceholderArt. Geometry: the room is centred on the world origin, cell
## (0, 0) is the north-west corner, +x = east, +y (grid) = +z (world).
class_name HomeRoomView
extends Node3D

## Wall height in world units.
const WALL_HEIGHT: float = 2.6

## Members are drawn at this size (the city enlarges characters to read at
## a distance; indoors they are closer to true size).
const CHARACTER_SCALE: float = 1.15

## Smallest tap radius around a member, in pixels (touch friendly), and how
## much of their on-screen height counts.
const MIN_PICK_RADIUS_PIXELS: float = 40.0
const PICK_RADIUS_HEIGHT_RATIO: float = 0.6

## Furniture shorter than this still gets a tap box this tall, so rugs
## can be picked.
const MIN_PICK_HEIGHT: float = 0.3

var _layout: HomeLayout
var _cell_size: float = 1.0
var _furniture_root: Node3D
var _members_root: Node3D
## Origin of an item not to draw (it is being moved; the ghost shows it).
var _hidden_origin: Vector2i = HomeLayout.NO_CELL
## Member id -> figure node.
var _figures: Dictionary = {}


## Builds the room for [param layout] with [param cell_size]-unit cells.
func setup(layout: HomeLayout, cell_size: float) -> void:
	_layout = layout
	_cell_size = cell_size
	add_child(PlaceholderArt.create_room(layout.size, cell_size, WALL_HEIGHT))
	_furniture_root = Node3D.new()
	_furniture_root.name = "Furniture"
	add_child(_furniture_root)
	_members_root = Node3D.new()
	_members_root.name = "Members"
	add_child(_members_root)
	redraw_furniture()


# --- Geometry --------------------------------------------------------------------------

## World position of the centre of [param cell] on the floor.
func cell_to_world(cell: Vector2i) -> Vector3:
	var half: Vector2 = Vector2(_layout.size) / 2.0
	return Vector3(cell.x + 0.5 - half.x, 0.0, cell.y + 0.5 - half.y) * _cell_size


## The cell under [param world_position] (may be outside the room).
func world_to_cell(world_position: Vector3) -> Vector2i:
	var half: Vector2 = Vector2(_layout.size) / 2.0
	return Vector2i(floori(world_position.x / _cell_size + half.x), floori(world_position.z / _cell_size + half.y))


## World centre of a footprint (item record shape) on the floor.
func get_item_world_centre(item: Dictionary) -> Vector3:
	var footprint: Vector2i = _layout.get_footprint_size(item["id"], item["rotation"])
	var corner: Vector3 = cell_to_world(item["cell"]) - Vector3(0.5, 0.0, 0.5) * _cell_size
	return corner + Vector3(footprint.x, 0.0, footprint.y) * _cell_size / 2.0


## Half the room's floor size in world units (x, z).
func get_half_extent() -> Vector2:
	return Vector2(_layout.size) * _cell_size / 2.0


## World units per cell.
func get_cell_size() -> float:
	return _cell_size


# --- Furniture -------------------------------------------------------------------------

## Rebuilds every furniture visual from the layout.
func redraw_furniture() -> void:
	for child: Node in _furniture_root.get_children():
		child.queue_free()
	for item: Dictionary in _layout.get_items():
		if item["cell"] == _hidden_origin:
			continue
		_furniture_root.add_child(create_item_visual(item))


## A positioned, rotated visual for [param item] (also used for ghosts).
func create_item_visual(item: Dictionary) -> Node3D:
	var visual: Node3D = PlaceholderArt.create_furniture(_layout.get_definition(item["id"]), _cell_size)
	visual.position = get_item_world_centre(item)
	visual.rotation.y = CityView.building_rotation_radians(item["rotation"])
	return visual


## Hides the item at [param origin] while it is moved; NO_CELL shows all.
func set_hidden_origin(origin: Vector2i) -> void:
	_hidden_origin = origin
	redraw_furniture()


## The furniture item a ray from [param camera] through [param screen_position]
## hits first (using each item's footprint box and height), or {}. Tall
## pieces can be tapped anywhere on them, not just at their base.
func pick_item(camera: Camera3D, screen_position: Vector2) -> Dictionary:
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	var best: Dictionary = {}
	var best_distance: float = INF
	for item: Dictionary in _layout.get_items():
		var hit: Variant = _item_box(item).intersects_ray(origin, direction)
		if hit is Vector3:
			var distance: float = origin.distance_to(hit)
			if distance < best_distance:
				best_distance = distance
				best = item
	return best


func _item_box(item: Dictionary) -> AABB:
	var footprint: Vector2i = _layout.get_footprint_size(item["id"], item["rotation"])
	var height: float = maxf(float(_layout.get_definition(item["id"]).get("height", MIN_PICK_HEIGHT)), MIN_PICK_HEIGHT)
	var size: Vector3 = Vector3(footprint.x * _cell_size, height, footprint.y * _cell_size)
	var centre: Vector3 = get_item_world_centre(item)
	return AABB(centre - Vector3(size.x / 2.0, 0.0, size.z / 2.0), size)


# --- Members ---------------------------------------------------------------------------

## Shows the residents at home. Each entry: {"member": Resident,
## "cell": Vector2i, "facing": Vector3 (world direction they look),
## "scale": float (life-stage size, default 1), "hair": Color (shown hair,
## e.g. an elder's grey; default the resident's own)}.
func show_members(entries: Array[Dictionary]) -> void:
	for child: Node in _members_root.get_children():
		child.queue_free()
	_figures.clear()
	for entry: Dictionary in entries:
		var member: Resident = entry["member"]
		var figure: Node3D = PlaceholderArt.create_person(member.colour, entry.get("hair", member.hair_colour))
		figure.name = "Member_" + member.id
		figure.scale = Vector3.ONE * CHARACTER_SCALE * float(entry.get("scale", 1.0))
		figure.position = cell_to_world(entry["cell"])
		var facing: Vector3 = entry.get("facing", Vector3.BACK)
		figure.rotation.y = atan2(facing.x, facing.z)
		_members_root.add_child(figure)
		_figures[member.id] = figure


## World position of a member's figure (feet), or Vector3.INF.
func get_member_position(member_id: String) -> Vector3:
	var figure: Node3D = _figures.get(member_id)
	return figure.position if figure != null else Vector3.INF


## Id of the member drawn nearest [param screen_position] within tap
## range, or "".
func pick_member(camera: Camera3D, screen_position: Vector2) -> String:
	var best: String = ""
	var best_distance: float = INF
	for member_id: Variant in _figures:
		var figure: Node3D = _figures[member_id]
		var height: float = PlaceholderArt.PERSON_TOTAL_HEIGHT * figure.scale.y
		var middle: Vector3 = figure.position + Vector3.UP * height / 2.0
		if camera.is_position_behind(middle):
			continue
		var centre: Vector2 = camera.unproject_position(middle)
		var on_screen_height: float = camera.unproject_position(figure.position).distance_to(camera.unproject_position(figure.position + Vector3.UP * height))
		var radius: float = maxf(MIN_PICK_RADIUS_PIXELS, on_screen_height * PICK_RADIUS_HEIGHT_RATIO)
		var distance: float = centre.distance_to(screen_position)
		if distance <= radius and distance < best_distance:
			best_distance = distance
			best = String(member_id)
	return best
