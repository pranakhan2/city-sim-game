## Build mode for the city: catalogue, placing a building with a ghost
## preview, painting roads, and the bulldoze / move tool.
##
## Owns the 3D ghost and highlight nodes (its children) and drives the
## [BuildMenu] panels; all map changes go through [CityMap].
##
## Pointer rules (identical for mouse and touch, because the project
## emulates touch from the mouse):
## - Tap a cell: the ghost jumps there. Tap the ghost again (or press Place)
##   to build - so on touch it is always tap to position, then confirm.
## - Press on the ghost and drag: moves a building ghost, or for roads draws
##   a straight line that is built on release (quick repeated placement).
## - A press anywhere else pans the camera as usual.
## - Desktop extra: with no button held, the ghost follows the mouse, so a
##   single click places.
## Keys: R rotates, Enter places, Esc backs out.
## Roads and decorations stay selected after placing; other buildings go
## back to the catalogue.
class_name BuildController
extends Node3D

## Build mode was entered ([param active] true) or left.
signal mode_changed(active: bool)

## A building is being moved (its origin), or [constant CityGrid.NO_CELL]
## when the move ends; the view hides the original meanwhile.
signal moving_building_changed(origin: Vector2i)

enum Mode { OFF, CATALOGUE, PLACING, BULLDOZE }

## Ghost tints: fine, fine but not working yet (no road), and not allowed.
const GHOST_VALID_COLOUR: Color = Color(0.3, 0.9, 0.4, 0.55)
const GHOST_WARNING_COLOUR: Color = Color(1.0, 0.8, 0.2, 0.55)
const GHOST_INVALID_COLOUR: Color = Color(0.95, 0.25, 0.25, 0.55)

## Colour of the footprint highlight on a building picked for bulldozing.
const SELECTION_COLOUR: Color = Color(1.0, 0.55, 0.15, 0.6)

## Footprint highlight tiles: thickness, height above ground, and how much
## of a cell they cover (a small gap shows the grid).
const HIGHLIGHT_THICKNESS: float = 0.04
const HIGHLIGHT_LIFT: float = 0.08
const HIGHLIGHT_FILL: float = 0.92

## Ghost road pieces float a little so they don't z-fight real roads.
const GHOST_ROAD_LIFT: float = 0.03

## Categories that stay selected after placing, for quick repeats.
const STAY_IN_MODE_CATEGORIES: Array[String] = ["road", "decor"]

## Keyboard shortcuts.
const ROTATE_KEY: Key = KEY_R
const CONFIRM_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER]
const BACK_KEY: Key = KEY_ESCAPE

## Player-facing hints.
const HINT_ROAD: String = "Tap a cell, then tap it again or press Place. Drag from the highlighted cell to draw a line."
const HINT_BUILDING: String = "Tap where it should go, then tap it again or press Place. The door faces the front."
const HINT_MOVING: String = "Tap the new spot, then tap it again or press Place. Moving is free."
const HINT_NEEDS_ROAD: String = "Fine here, but it only opens once a road touches it."
const HINT_BULLDOZE: String = "Tap a building to move or remove it."
const HINT_SELECTED: String = "Move it for free, or remove it and get back the amount shown."
const TEXT_ROAD_COUNT: String = "%s x%d"
const TEXT_REMOVED: String = "Removed %s"
const TEXT_MOVED: String = "Moved %s"

var _city_map: CityMap
var _camera_rig: CameraRig
var _menu: BuildMenu
var _toast: Toast

var _mode: Mode = Mode.OFF

# Current placement.
var _building_id: String = ""
var _rotation: int = 0
var _origin: Vector2i = Vector2i.ZERO
var _road_line: Array[Vector2i] = []
var _moving_origin: Vector2i = CityGrid.NO_CELL

# Bulldoze selection ({} if none).
var _selected: Dictionary = {}

# Press-on-ghost drag state.
var _dragging: bool = false
var _drag_index: int = -1
var _drag_anchor: Vector2i = Vector2i.ZERO
var _drag_grab_offset: Vector2i = Vector2i.ZERO
var _drag_moved: bool = false

var _ghost_root: Node3D


## Wires the controller to the map, camera, menu and toast. Call once.
func setup(city_map: CityMap, camera_rig: CameraRig, menu: BuildMenu, toast: Toast) -> void:
	_city_map = city_map
	_camera_rig = camera_rig
	_menu = menu
	_toast = toast
	_ghost_root = Node3D.new()
	_ghost_root.name = "Ghost"
	add_child(_ghost_root)
	_menu.building_chosen.connect(begin_placement)
	_menu.bulldoze_chosen.connect(begin_bulldoze)
	_menu.close_requested.connect(close)
	_menu.rotate_pressed.connect(rotate_ghost)
	_menu.confirm_pressed.connect(confirm)
	_menu.cancel_pressed.connect(_back)
	_menu.move_pressed.connect(_move_selected)
	_menu.remove_pressed.connect(_remove_selected)
	_menu.deselect_pressed.connect(_select_building.bind({}))
	_city_map.map_changed.connect(_on_map_changed)


## True while any build tool or the catalogue is open.
func is_active() -> bool:
	return _mode != Mode.OFF


## Opens the building catalogue.
func open_catalogue() -> void:
	_clear_tool_state()
	_set_mode(Mode.CATALOGUE)
	_menu.show_catalogue()


## Leaves build mode entirely.
func close() -> void:
	_clear_tool_state()
	_menu.hide_all()
	_set_mode(Mode.OFF)


## Starts placing [param building_id], with the ghost in the middle of the view.
func begin_placement(building_id: String) -> void:
	_clear_tool_state()
	_building_id = building_id
	_rotation = 0
	_set_mode(Mode.PLACING)
	_position_ghost_at_cell(_screen_centre_cell())
	_refresh_placement()


## Starts the bulldoze / move tool.
func begin_bulldoze() -> void:
	_clear_tool_state()
	_set_mode(Mode.BULLDOZE)
	_select_building({})


## Handles a tap on the world (from CameraRig.tapped). Returns true if
## build mode used it, false if the caller may treat it as a normal tap.
func handle_tap(screen_position: Vector2) -> bool:
	match _mode:
		Mode.PLACING:
			var cell: Vector2i = _screen_to_cell(screen_position)
			if cell != CityGrid.NO_CELL:
				_position_ghost_at_cell(cell)
				_refresh_placement()
			return true
		Mode.BULLDOZE:
			_select_building(_building_at_screen(screen_position))
			return true
		Mode.CATALOGUE:
			# Tapping the world while browsing closes the catalogue.
			close()
			return true
	return false


## World point the build panel is about - the ghost while placing, the
## selected building while bulldozing - or Vector3.INF. The city keeps it
## visible above the bottom panel.
func get_focus_point() -> Vector3:
	match _mode:
		Mode.PLACING:
			if _is_placing_road():
				return _city_map.cell_to_world(_road_line[_road_line.size() - 1]) if not _road_line.is_empty() else Vector3.INF
			return _city_map.get_building_world_centre(_ghost_record())
		Mode.BULLDOZE:
			if not _selected.is_empty():
				return _city_map.get_building_world_centre(_selected)
	return Vector3.INF


## Names what [method get_focus_point] is about without its position:
## "ghost" while placing (it may move about), the selected building's
## origin while bulldozing, "" otherwise.
func get_focus_subject() -> String:
	match _mode:
		Mode.PLACING:
			return "ghost"
		Mode.BULLDOZE:
			if not _selected.is_empty():
				return str(_selected["cell"])
	return ""


## Turns the ghost a quarter turn (no-op for roads).
func rotate_ghost() -> void:
	if _mode != Mode.PLACING or _is_placing_road():
		return
	_rotation = CityGrid.normalize_rotation(_rotation + 1)
	# Keep the footprint inside the district after it changes shape.
	_origin = _clamp_origin(_origin)
	_refresh_placement()


## Builds (or finishes moving) what the ghost shows, if allowed.
func confirm() -> void:
	if _mode != Mode.PLACING:
		return
	if _is_placing_road():
		_confirm_roads()
	elif _moving_origin != CityGrid.NO_CELL:
		_confirm_move()
	else:
		_confirm_building()


# --- Pointer input ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _mode != Mode.PLACING:
		return
	if event is InputEventMouseMotion:
		_on_hover(event as InputEventMouseMotion)
	elif event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag and _dragging:
		_on_drag(event as InputEventScreenDrag)


func _unhandled_key_input(event: InputEvent) -> void:
	if _mode == Mode.OFF or not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	var key: Key = (event as InputEventKey).keycode
	if key == ROTATE_KEY:
		rotate_ghost()
	elif key in CONFIRM_KEYS:
		confirm()
	elif key == BACK_KEY:
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


## Desktop hover: the ghost follows a mouse with no button held. Touch
## screens send emulated mouse motion too; those are ignored so a tap never
## both moves and confirms.
func _on_hover(event: InputEventMouseMotion) -> void:
	if _dragging or event.button_mask != 0 or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var cell: Vector2i = _screen_to_cell(event.position)
	if cell == CityGrid.NO_CELL or _hover_cell_matches(cell):
		return
	_position_ghost_at_cell(cell)
	_refresh_placement()


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _dragging:
			# A second finger: the player wants to pinch/rotate, not draw.
			_dragging = false
			return
		var cell: Vector2i = _screen_to_cell(event.position)
		if cell == CityGrid.NO_CELL or not _ghost_covers(cell):
			return
		_dragging = true
		_drag_index = event.index
		_drag_anchor = cell
		_drag_grab_offset = cell - _origin
		_drag_moved = false
		get_viewport().set_input_as_handled()
	elif _dragging and event.index == _drag_index:
		_dragging = false
		get_viewport().set_input_as_handled()
		# A tap on the ghost confirms; a finished road stroke builds at once.
		if not _drag_moved or _is_placing_road():
			confirm()


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index != _drag_index:
		return
	get_viewport().set_input_as_handled()
	var cell: Vector2i = _screen_to_cell(event.position)
	if cell == CityGrid.NO_CELL:
		return
	if _is_placing_road():
		var line: Array[Vector2i] = _road_line_between(_drag_anchor, cell)
		if line != _road_line:
			_road_line = line
			_drag_moved = true
			_refresh_placement()
	else:
		var new_origin: Vector2i = _clamp_origin(cell - _drag_grab_offset)
		if new_origin != _origin:
			_origin = new_origin
			_drag_moved = true
			_refresh_placement()


# --- Placement ---------------------------------------------------------------------

## True when painting new roads (moving an existing road piece works like
## moving any other building).
func _is_placing_road() -> bool:
	return _moving_origin == CityGrid.NO_CELL and _city_map.get_grid().is_road_building(_building_id)


## Puts the ghost so [param cell] is (roughly) under the middle of it.
func _position_ghost_at_cell(cell: Vector2i) -> void:
	if _is_placing_road():
		_road_line = [_clamp_origin(cell)]
		_origin = _road_line[0]
		return
	var footprint: Vector2i = _city_map.get_grid().get_footprint_size(_building_id, _rotation)
	_origin = _clamp_origin(cell - footprint / 2)


func _hover_cell_matches(cell: Vector2i) -> bool:
	if _is_placing_road():
		return _road_line.size() == 1 and _road_line[0] == cell
	var footprint: Vector2i = _city_map.get_grid().get_footprint_size(_building_id, _rotation)
	return _clamp_origin(cell - footprint / 2) == _origin


func _ghost_covers(cell: Vector2i) -> bool:
	if _is_placing_road():
		return _road_line.has(cell)
	return _city_map.get_grid().get_footprint_cells(_building_id, _origin, _rotation).has(cell)


## Keeps a footprint at [param origin] inside the district.
func _clamp_origin(origin: Vector2i) -> Vector2i:
	var footprint: Vector2i = _city_map.get_grid().get_footprint_size(_building_id, _rotation)
	var limit: Vector2i = _city_map.get_district_size() - footprint
	return Vector2i(clampi(origin.x, 0, maxi(limit.x, 0)), clampi(origin.y, 0, maxi(limit.y, 0)))


## Straight line of cells from [param from_cell] towards [param to_cell]
## along whichever axis the pointer moved further.
static func _road_line_between(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var delta: Vector2i = to_cell - from_cell
	var step: Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
	var length: int = maxi(absi(delta.x), absi(delta.y))
	var line: Array[Vector2i] = []
	for index: int in length + 1:
		line.append(from_cell + step * index)
	return line


func _placement_check() -> CityGrid.PlacementCheck:
	if _moving_origin != CityGrid.NO_CELL:
		return _city_map.can_move(_moving_origin, _origin, _rotation)
	return _city_map.can_place(_building_id, _origin, _rotation)


func _ghost_record() -> Dictionary:
	return {"id": _building_id, "cell": _origin, "rotation": _rotation}


## True if the ghost spot is allowed but the building would have no road.
func _ghost_lacks_road() -> bool:
	var record: Dictionary = _ghost_record()
	var grid: CityGrid = _city_map.get_grid()
	return grid.needs_road(record) and grid.get_entrance_cell(record) == CityGrid.NO_CELL


## Recomputes validity, redraws the ghost and updates the placement bar.
func _refresh_placement() -> void:
	if _mode != Mode.PLACING:
		return
	var name_text: String = String(GameData.get_building(_building_id).get("name", _building_id))
	var cost: Dictionary = {} if _moving_origin != CityGrid.NO_CELL else _city_map.get_cost(_building_id)
	if _is_placing_road():
		var valid_count: int = _draw_road_ghost()
		var title: String = TEXT_ROAD_COUNT % [name_text, _road_line.size()] if _road_line.size() > 1 else name_text
		var road_hint: String = HINT_ROAD
		if valid_count == 0:
			road_hint = _city_map.can_place(_building_id, _road_line[0]).reason
		_menu.show_placement(title, cost, maxi(valid_count, 1), road_hint, valid_count > 0, false)
		return
	var check: CityGrid.PlacementCheck = _placement_check()
	var lacks_road: bool = check.ok and _ghost_lacks_road()
	var colour: Color = GHOST_INVALID_COLOUR
	if check.ok:
		colour = GHOST_WARNING_COLOUR if lacks_road else GHOST_VALID_COLOUR
	_draw_building_ghost(colour)
	var hint: String = HINT_MOVING if _moving_origin != CityGrid.NO_CELL else HINT_BUILDING
	if not check.ok:
		hint = check.reason
	elif lacks_road:
		hint = HINT_NEEDS_ROAD
	_menu.show_placement(name_text, cost, 1, hint, check.ok, true)


func _confirm_roads() -> void:
	var placed: int = 0
	var first_refusal: String = ""
	for cell: Vector2i in _road_line:
		var check: CityGrid.PlacementCheck = _city_map.can_place(_building_id, cell)
		if check.ok and _city_map.place(_building_id, cell):
			placed += 1
		elif first_refusal.is_empty() and check.reason != CityGrid.REASON_OCCUPIED:
			first_refusal = check.reason
	if placed == 0 and not first_refusal.is_empty():
		_toast.show_message(first_refusal)
	# Continue from the end of the stroke so the next one joins up.
	_road_line = [_road_line[_road_line.size() - 1]]
	_origin = _road_line[0]
	_refresh_placement()


func _confirm_building() -> void:
	var check: CityGrid.PlacementCheck = _city_map.can_place(_building_id, _origin, _rotation)
	if not check.ok:
		_toast.show_message(check.reason)
		return
	if not _city_map.place(_building_id, _origin, _rotation):
		return
	var category: String = String(GameData.get_building(_building_id).get("category", ""))
	if category in STAY_IN_MODE_CATEGORIES:
		_refresh_placement()
	else:
		open_catalogue()


func _confirm_move() -> void:
	var check: CityGrid.PlacementCheck = _city_map.can_move(_moving_origin, _origin, _rotation)
	if not check.ok:
		_toast.show_message(check.reason)
		return
	var name_text: String = String(GameData.get_building(_building_id).get("name", _building_id))
	_city_map.move_building(_moving_origin, _origin, _rotation)
	_toast.show_message(TEXT_MOVED % name_text)
	begin_bulldoze()


# --- Bulldoze / move ---------------------------------------------------------------

func _select_building(building: Dictionary) -> void:
	_selected = building
	_clear_ghost()
	if building.is_empty():
		_menu.show_bulldoze("", HINT_BULLDOZE, {}, false, false)
		return
	_add_footprint_highlight(_city_map.get_grid().get_building_cells(building), SELECTION_COLOUR)
	var refusal: String = _city_map.get_remove_refusal(building)
	var title: String = String(_city_map.get_definition(building).get("name", building["id"]))
	_menu.show_bulldoze(title, refusal if not refusal.is_empty() else HINT_SELECTED, _city_map.get_refund(building), true, refusal.is_empty())


func _move_selected() -> void:
	if _selected.is_empty():
		return
	var building: Dictionary = _selected
	_clear_tool_state()
	_building_id = building["id"]
	_rotation = building["rotation"]
	_origin = building["cell"]
	_moving_origin = building["cell"]
	moving_building_changed.emit(_moving_origin)
	_set_mode(Mode.PLACING)
	_refresh_placement()


func _remove_selected() -> void:
	if _selected.is_empty():
		return
	var name_text: String = String(_city_map.get_definition(_selected).get("name", _selected["id"]))
	var cell: Vector2i = _selected["cell"]
	if _city_map.remove(cell):
		_toast.show_message(TEXT_REMOVED % name_text)
	_select_building({})


# --- Shared helpers ------------------------------------------------------------------

## Esc / Cancel: one step back (placing -> catalogue or bulldoze, etc.).
func _back() -> void:
	match _mode:
		Mode.PLACING:
			if _moving_origin != CityGrid.NO_CELL:
				begin_bulldoze()
			else:
				open_catalogue()
		Mode.BULLDOZE:
			if _selected.is_empty():
				open_catalogue()
			else:
				_select_building({})
		Mode.CATALOGUE:
			close()


func _set_mode(mode: Mode) -> void:
	var was_active: bool = is_active()
	_mode = mode
	if was_active != is_active():
		mode_changed.emit(is_active())


func _clear_tool_state() -> void:
	if _moving_origin != CityGrid.NO_CELL:
		_moving_origin = CityGrid.NO_CELL
		moving_building_changed.emit(CityGrid.NO_CELL)
	_selected = {}
	_dragging = false
	_road_line.clear()
	_clear_ghost()


func _on_map_changed() -> void:
	# Affordability and neighbours may have changed; keep the preview honest.
	if _mode == Mode.PLACING:
		_refresh_placement()


func _screen_to_cell(screen_position: Vector2) -> Vector2i:
	var point: Vector3 = _camera_rig.screen_to_ground(screen_position)
	if point == Vector3.INF:
		return CityGrid.NO_CELL
	var cell: Vector2i = _city_map.world_to_cell(point)
	return cell if _city_map.is_in_bounds(cell) else CityGrid.NO_CELL


## The building drawn under [param screen_position]: tall buildings by
## their box (see [method CityMap.pick_building]), roads by the ground cell.
func _building_at_screen(screen_position: Vector2) -> Dictionary:
	var camera: Camera3D = _camera_rig.get_camera()
	var building: Dictionary = _city_map.pick_building(
		camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))
	if not building.is_empty():
		return building
	var cell: Vector2i = _screen_to_cell(screen_position)
	return _city_map.get_building_at(cell) if cell != CityGrid.NO_CELL else {}


## The cell at the camera's focus point: the middle of the part of the
## screen not covered by the bottom panel.
func _screen_centre_cell() -> Vector2i:
	var cell: Vector2i = _city_map.world_to_cell(_camera_rig.position)
	return cell if _city_map.is_in_bounds(cell) else _city_map.get_district_size() / 2


# --- Ghost drawing -------------------------------------------------------------------

func _clear_ghost() -> void:
	for child: Node in _ghost_root.get_children():
		child.queue_free()


func _draw_building_ghost(colour: Color) -> void:
	_clear_ghost()
	var visual: Node3D = PlaceholderArt.create_building(_building_id)
	PlaceholderArt.apply_ghost_look(visual, colour)
	visual.position = _city_map.get_building_world_centre(_ghost_record())
	visual.rotation.y = CityView.building_rotation_radians(_rotation)
	_ghost_root.add_child(visual)
	_add_footprint_highlight(_city_map.get_grid().get_footprint_cells(_building_id, _origin, _rotation), colour)


## Draws one ghost road piece per cell of the line; returns how many cells
## can actually be built (free and affordable, in order).
func _draw_road_ghost() -> int:
	_clear_ghost()
	var unit_cost: Dictionary = _city_map.get_cost(_building_id)
	var budget: Dictionary = GameState.resources.duplicate()
	var valid_count: int = 0
	for cell: Vector2i in _road_line:
		var buildable: bool = _city_map.get_grid().check_placement(_building_id, cell, 0).ok and _city_map.is_unlocked(_building_id)
		if buildable and _spend_from_budget(budget, unit_cost):
			valid_count += 1
		else:
			buildable = false
		var colour: Color = GHOST_VALID_COLOUR if buildable else GHOST_INVALID_COLOUR
		var piece: Node3D = PlaceholderArt.create_road_piece(0)
		PlaceholderArt.apply_ghost_look(piece, colour)
		piece.position = _city_map.cell_to_world(cell) + Vector3.UP * GHOST_ROAD_LIFT
		_ghost_root.add_child(piece)
		_add_footprint_highlight([cell], colour)
	return valid_count


## Deducts [param cost] from [param budget] if it covers it.
static func _spend_from_budget(budget: Dictionary, cost: Dictionary) -> bool:
	for resource_id: Variant in cost:
		if int(budget.get(resource_id, 0)) < int(cost[resource_id]):
			return false
	for resource_id: Variant in cost:
		budget[resource_id] = int(budget[resource_id]) - int(cost[resource_id])
	return true


func _add_footprint_highlight(cells: Array[Vector2i], colour: Color) -> void:
	var tile_size: Vector3 = Vector3(PlaceholderArt.CELL_SIZE * HIGHLIGHT_FILL, HIGHLIGHT_THICKNESS, PlaceholderArt.CELL_SIZE * HIGHLIGHT_FILL)
	for cell: Vector2i in cells:
		var tile: MeshInstance3D = PlaceholderArt.create_box(tile_size, colour)
		tile.material_override = PlaceholderArt.get_ghost_material(colour)
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.position = _city_map.cell_to_world(cell) + Vector3.UP * HIGHLIGHT_LIFT
		_ghost_root.add_child(tile)
