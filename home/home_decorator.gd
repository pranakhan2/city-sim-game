## Decorating the home: the furniture catalogue, placing a new piece with
## a ghost preview, and selecting a placed piece to move, turn or sell it.
##
## The same touch-friendly model as the city's [BuildController]:
## - Tap a cell: the ghost jumps there (green = fits, red = doesn't).
##   Tap the ghost again or press Buy / Place to confirm - so on touch it
##   is always "tap to position, then confirm", once per tap.
## - Press on the ghost and drag to slide it around.
## - Desktop extra: with no button held the ghost follows the mouse, so a
##   single click places. R rotates, Enter confirms, Esc backs out.
## - Outside the tools, tapping a placed piece selects it (Move / Rotate /
##   Sell / Done).
## Buying spends through [code]Economy[/code]; selling refunds
## data/home.json "refund_ratio" of the cost. Every change is written to
## GameState through [HomeStore] and announced with [signal layout_changed].
class_name HomeDecorator
extends Node3D

## A tool or the catalogue opened ([param active] true) or everything closed.
signal mode_changed(active: bool)
## Furniture was bought, moved, turned or sold (refresh comfort, members).
signal layout_changed
## The comfort change to preview (need -> points; {} for none) changed.
signal preview_changed(delta: Dictionary)

enum Mode { OFF, CATALOGUE, PLACING, SELECTED }

## Ghost and highlight tints (same meaning as in the city).
const GHOST_VALID_COLOUR: Color = Color(0.3, 0.9, 0.4, 0.55)
const GHOST_INVALID_COLOUR: Color = Color(0.95, 0.25, 0.25, 0.55)
const SELECTION_COLOUR: Color = Color(1.0, 0.55, 0.15, 0.6)

## Floor highlight tiles: thickness, lift and how much of a cell they cover.
const HIGHLIGHT_THICKNESS: float = 0.03
const HIGHLIGHT_LIFT: float = 0.04
const HIGHLIGHT_FILL: float = 0.92

## Keyboard shortcuts.
const ROTATE_KEY: Key = KEY_R
const CONFIRM_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER]
const BACK_KEY: Key = KEY_ESCAPE

## Player-facing text.
const HINT_PLACE: String = "Tap where it should go, then tap it again or press Buy."
const HINT_MOVE: String = "Tap the new spot, then tap it again or press Place. Moving is free."
const HINT_SELECTED: String = "Move or turn it for free, or sell it for the amount shown."
const TEXT_BOUGHT: String = "Bought %s"
const TEXT_SOLD: String = "Sold %s"
const TEXT_MOVED: String = "Moved %s"
const TEXT_NO_ROOM_TO_TURN: String = "No room to turn it here - move it first"

var _layout: HomeLayout
var _view: HomeRoomView
var _camera_rig: CameraRig
var _menu: FurnitureMenu
var _toast: Toast
var _comfort: HomeComfort

var _mode: Mode = Mode.OFF

# Current placement.
var _item_id: String = ""
var _rotation: int = 0
var _origin: Vector2i = Vector2i.ZERO
## Origin of the item being moved (NO_CELL when buying a new one).
var _moving_origin: Vector2i = HomeLayout.NO_CELL

## The selected placed item ({} if none).
var _selected: Dictionary = {}

# Press-on-ghost drag state.
var _dragging: bool = false
var _drag_index: int = -1
var _drag_grab_offset: Vector2i = Vector2i.ZERO
var _drag_moved: bool = false

var _ghost_root: Node3D


## Wires the decorator up. Call once.
func setup(layout: HomeLayout, view: HomeRoomView, camera_rig: CameraRig, menu: FurnitureMenu, toast: Toast, comfort: HomeComfort) -> void:
	_layout = layout
	_view = view
	_camera_rig = camera_rig
	_menu = menu
	_toast = toast
	_comfort = comfort
	_ghost_root = Node3D.new()
	_ghost_root.name = "Ghost"
	add_child(_ghost_root)
	_menu.item_chosen.connect(begin_placement)
	_menu.close_requested.connect(close)
	_menu.rotate_pressed.connect(rotate_ghost)
	_menu.confirm_pressed.connect(confirm)
	_menu.cancel_pressed.connect(_back)
	_menu.move_pressed.connect(_move_selected)
	_menu.turn_pressed.connect(turn_selected)
	_menu.sell_pressed.connect(sell_selected)


## True while the catalogue, a placement or a selection is open.
func is_active() -> bool:
	return _mode != Mode.OFF


## Opens the furniture catalogue.
func open_catalogue() -> void:
	_clear_tool_state()
	_set_mode(Mode.CATALOGUE)
	_menu.show_catalogue()


## Closes every tool and panel.
func close() -> void:
	_clear_tool_state()
	_menu.hide_all()
	_set_mode(Mode.OFF)


## Starts buying [param item_id]: the ghost appears at the camera's focus.
func begin_placement(item_id: String) -> void:
	_clear_tool_state()
	_item_id = item_id
	_rotation = 0
	_set_mode(Mode.PLACING)
	_position_ghost_at_cell(_view.world_to_cell(_camera_rig.position))
	_refresh_placement()


## Selects the placed [param item] (or deselects with {}).
func select_item(item: Dictionary) -> void:
	_clear_tool_state()
	if item.is_empty():
		close()
		return
	_selected = item
	_set_mode(Mode.SELECTED)
	_add_highlight(_layout.get_item_cells(item), SELECTION_COLOUR)
	_menu.show_selection(_item_name(item["id"]), HomeStore.get_refund(item["id"]),
		_comfort.preview_remove(_layout.get_item_ids(), item["id"]), HINT_SELECTED)
	preview_changed.emit(_comfort.preview_remove(_layout.get_item_ids(), item["id"]))


## A world tap while a tool is open (placing, catalogue). Returns true if
## it was used; false lets the scene treat it as a normal tap.
func handle_tap(screen_position: Vector2) -> bool:
	match _mode:
		Mode.PLACING:
			var cell: Vector2i = _screen_to_cell(screen_position)
			if cell != HomeLayout.NO_CELL:
				_position_ghost_at_cell(cell)
				_refresh_placement()
			return true
		Mode.CATALOGUE:
			close()
			return true
	return false


## A normal world tap (after members had their chance): selects the piece
## of furniture under it, or clears the selection. Returns true if it did
## anything.
func select_at(screen_position: Vector2) -> bool:
	var item: Dictionary = _view.pick_item(_camera_rig.get_camera(), screen_position)
	if item.is_empty():
		if _mode == Mode.SELECTED:
			close()
			return true
		return false
	select_item(item)
	return true


## World point the open panel is about (ghost or selection), or INF.
func get_focus_point() -> Vector3:
	match _mode:
		Mode.PLACING:
			return _view.get_item_world_centre(_ghost_record())
		Mode.SELECTED:
			return _view.get_item_world_centre(_selected)
	return Vector3.INF


## Turns the ghost a quarter turn.
func rotate_ghost() -> void:
	if _mode != Mode.PLACING:
		return
	_rotation = CityGrid.normalize_rotation(_rotation + 1)
	_origin = _layout.clamp_origin(_item_id, _origin, _rotation)
	_refresh_placement()


## Buys (or finishes moving) what the ghost shows, if it fits.
func confirm() -> void:
	if _mode != Mode.PLACING:
		return
	if _moving_origin != HomeLayout.NO_CELL:
		_confirm_move()
	else:
		_confirm_purchase()


## Turns the selected item a quarter turn where it stands (if it fits).
func turn_selected() -> void:
	if _selected.is_empty():
		return
	var new_rotation: int = CityGrid.normalize_rotation(int(_selected["rotation"]) + 1)
	var new_origin: Vector2i = _layout.clamp_origin(_selected["id"], _selected["cell"], new_rotation)
	if not _layout.move(_selected["cell"], new_origin, new_rotation):
		_toast.show_message(TEXT_NO_ROOM_TO_TURN)
		return
	_after_layout_change()
	select_item(_layout.get_item_with_origin(new_origin))


## Sells the selected item for its refund.
func sell_selected() -> void:
	if _selected.is_empty():
		return
	var item: Dictionary = _selected
	var refund: Dictionary = HomeStore.get_refund(item["id"])
	if _layout.remove(item["cell"]).is_empty():
		return
	Economy.grant(refund)
	_after_layout_change()
	_toast.show_message(TEXT_SOLD % _item_name(item["id"]))
	close()


# --- Pointer and keys --------------------------------------------------------------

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
		if _mode == Mode.SELECTED:
			turn_selected()
		else:
			rotate_ghost()
	elif key in CONFIRM_KEYS:
		confirm()
	elif key == BACK_KEY:
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


## Desktop hover; emulated motion from touch is ignored so a tap never
## both moves and confirms.
func _on_hover(event: InputEventMouseMotion) -> void:
	if _dragging or event.button_mask != 0 or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var cell: Vector2i = _screen_to_cell(event.position)
	if cell == HomeLayout.NO_CELL or _origin_for_cell(cell) == _origin:
		return
	_position_ghost_at_cell(cell)
	_refresh_placement()


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _dragging:
			# A second finger: the player wants to pinch, not drag.
			_dragging = false
			return
		var cell: Vector2i = _screen_to_cell(event.position)
		if cell == HomeLayout.NO_CELL or not _ghost_cells().has(cell):
			return
		_dragging = true
		_drag_index = event.index
		_drag_grab_offset = cell - _origin
		_drag_moved = false
		get_viewport().set_input_as_handled()
	elif _dragging and event.index == _drag_index:
		_dragging = false
		get_viewport().set_input_as_handled()
		if not _drag_moved:
			confirm()


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index != _drag_index:
		return
	get_viewport().set_input_as_handled()
	var cell: Vector2i = _screen_to_cell(event.position)
	if cell == HomeLayout.NO_CELL:
		return
	var new_origin: Vector2i = _layout.clamp_origin(_item_id, cell - _drag_grab_offset, _rotation)
	if new_origin != _origin:
		_origin = new_origin
		_drag_moved = true
		_refresh_placement()


# --- Placement -----------------------------------------------------------------------

func _position_ghost_at_cell(cell: Vector2i) -> void:
	_origin = _origin_for_cell(cell)


## The origin that puts [param cell] roughly under the middle of the ghost.
func _origin_for_cell(cell: Vector2i) -> Vector2i:
	var footprint: Vector2i = _layout.get_footprint_size(_item_id, _rotation)
	return _layout.clamp_origin(_item_id, cell - footprint / 2, _rotation)


func _ghost_record() -> Dictionary:
	return {"id": _item_id, "cell": _origin, "rotation": _rotation}


func _ghost_cells() -> Array[Vector2i]:
	return _layout.get_footprint_cells(_item_id, _origin, _rotation)


## Why the ghost can't be confirmed right now ("" if it can).
func _placement_refusal() -> String:
	var check: CityGrid.PlacementCheck = _layout.check_placement(_item_id, _origin, _rotation, _moving_origin)
	if not check.ok:
		return check.reason
	if _moving_origin == HomeLayout.NO_CELL:
		return HomeStore.get_buy_refusal(_item_id)
	return ""


func _refresh_placement() -> void:
	if _mode != Mode.PLACING:
		return
	var refusal: String = _placement_refusal()
	_draw_ghost(GHOST_VALID_COLOUR if refusal.is_empty() else GHOST_INVALID_COLOUR)
	var moving: bool = _moving_origin != HomeLayout.NO_CELL
	var delta: Dictionary = {} if moving else _comfort.preview_add(_layout.get_item_ids(), _item_id)
	var hint: String = refusal if not refusal.is_empty() else (HINT_MOVE if moving else HINT_PLACE)
	_menu.show_placement(_item_name(_item_id), HomeStore.get_definition(_item_id).get("cost", {}), delta, hint, refusal.is_empty(), moving)
	preview_changed.emit(delta)


func _confirm_purchase() -> void:
	var refusal: String = _placement_refusal()
	if not refusal.is_empty():
		_toast.show_message(refusal)
		return
	if not Economy.spend(HomeStore.get_definition(_item_id).get("cost", {})):
		return
	_layout.add(_item_id, _origin, _rotation)
	_after_layout_change()
	_toast.show_message(TEXT_BOUGHT % _item_name(_item_id))
	open_catalogue()


func _confirm_move() -> void:
	var refusal: String = _placement_refusal()
	if not refusal.is_empty():
		_toast.show_message(refusal)
		return
	var item_id: String = _item_id
	var new_origin: Vector2i = _origin
	_layout.move(_moving_origin, _origin, _rotation)
	_clear_tool_state()
	_after_layout_change()
	_toast.show_message(TEXT_MOVED % _item_name(item_id))
	select_item(_layout.get_item_with_origin(new_origin))


func _move_selected() -> void:
	if _selected.is_empty():
		return
	var item: Dictionary = _selected
	_clear_tool_state()
	_item_id = item["id"]
	_rotation = item["rotation"]
	_origin = item["cell"]
	_moving_origin = item["cell"]
	_view.set_hidden_origin(_moving_origin)
	_set_mode(Mode.PLACING)
	_refresh_placement()


## Saves, redraws and tells the scene.
func _after_layout_change() -> void:
	HomeStore.save_layout(_layout)
	_view.set_hidden_origin(_moving_origin)
	layout_changed.emit()


# --- Shared helpers ------------------------------------------------------------------

## Esc / Cancel: one step back.
func _back() -> void:
	match _mode:
		Mode.PLACING:
			if _moving_origin != HomeLayout.NO_CELL:
				var origin: Vector2i = _moving_origin
				_clear_tool_state()
				select_item(_layout.get_item_with_origin(origin))
			else:
				open_catalogue()
		Mode.SELECTED, Mode.CATALOGUE:
			close()


func _set_mode(mode: Mode) -> void:
	var was_active: bool = is_active()
	_mode = mode
	if mode != Mode.PLACING and mode != Mode.SELECTED:
		preview_changed.emit({})
	if was_active != is_active():
		mode_changed.emit(is_active())


func _clear_tool_state() -> void:
	if _moving_origin != HomeLayout.NO_CELL:
		_moving_origin = HomeLayout.NO_CELL
		_view.set_hidden_origin(HomeLayout.NO_CELL)
	_selected = {}
	_dragging = false
	_clear_ghost()


func _screen_to_cell(screen_position: Vector2) -> Vector2i:
	var point: Vector3 = _camera_rig.screen_to_ground(screen_position)
	if point == Vector3.INF:
		return HomeLayout.NO_CELL
	var cell: Vector2i = _view.world_to_cell(point)
	return cell if _layout.is_in_room(cell) else HomeLayout.NO_CELL


func _item_name(item_id: String) -> String:
	return String(HomeStore.get_definition(item_id).get("name", item_id))


# --- Ghost drawing -------------------------------------------------------------------

func _clear_ghost() -> void:
	for child: Node in _ghost_root.get_children():
		child.queue_free()


func _draw_ghost(colour: Color) -> void:
	_clear_ghost()
	var visual: Node3D = _view.create_item_visual(_ghost_record())
	PlaceholderArt.apply_ghost_look(visual, colour)
	_ghost_root.add_child(visual)
	_add_highlight(_ghost_cells(), colour)


func _add_highlight(cells: Array[Vector2i], colour: Color) -> void:
	var cell_size: float = _view.get_cell_size()
	var tile_size: Vector3 = Vector3(cell_size * HIGHLIGHT_FILL, HIGHLIGHT_THICKNESS, cell_size * HIGHLIGHT_FILL)
	for cell: Vector2i in cells:
		if not _layout.is_in_room(cell):
			continue
		var tile: MeshInstance3D = PlaceholderArt.create_box(tile_size, colour)
		tile.material_override = PlaceholderArt.get_ghost_material(colour)
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.position = _view.cell_to_world(cell) + Vector3.UP * HIGHLIGHT_LIFT
		_ghost_root.add_child(tile)
