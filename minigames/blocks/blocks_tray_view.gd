## The tray of pieces waiting to be placed in "Foundation Fit", and where
## dragging starts.
##
## Slots are laid out in a row when the tray is wider than tall (portrait)
## and in a column otherwise (landscape). Each whole slot is a touch target.
## Pieces that no longer fit anywhere are drawn greyed out.
##
## Input (mouse and touch): only mouse events are handled. A touch arrives
## both as a touch event and as an emulated mouse event, and a mouse click
## also creates an emulated touch (project setting), so reacting to the
## mouse copy alone means every gesture is handled exactly once. Once a
## press starts on this Control, Godot keeps sending it the motion and the
## release even when the pointer leaves it, which is what dragging onto the
## board relies on. Positions in the signals are global (canvas) pixels.
class_name BlocksTrayView
extends Control

## The player picked up the piece in [param slot] at [param global_position].
signal drag_started(slot: int, global_position: Vector2)

## The pointer moved while dragging.
signal drag_moved(global_position: Vector2)

## The pointer was released at [param global_position] while dragging.
signal drag_released(global_position: Vector2)

## A drag was abandoned without a release (the game was paused mid-drag).
signal drag_cancelled

## Tray backing colour (a timber pallet).
const PALLET_COLOUR: Color = Color(0.7, 0.52, 0.32)

## Darker colour of the pallet slats and edges.
const PALLET_EDGE_COLOUR: Color = Color(0.5, 0.35, 0.2)

## Width of the pallet's edge in pixels.
const PALLET_EDGE_WIDTH: int = 4

## Pallet corner radius in pixels.
const PALLET_CORNER_RADIUS: int = 18

## Gap between slots and around the tray, in pixels.
const SLOT_GAP: float = 12.0

## Slot background (a shallow recess on the pallet).
const SLOT_COLOUR: Color = Color(0.62, 0.45, 0.27)

## Slot corner radius in pixels.
const SLOT_CORNER_RADIUS: int = 12

## Space kept around a piece inside its slot, in cells.
const SLOT_PADDING_CELLS: float = 0.6

## Tray cells are never bigger than this share of a board cell, so tray
## pieces always read as "smaller than when placed".
const MAX_CELL_SHARE_OF_BOARD: float = 0.62

## Pieces pop in this long after a new tray is dealt, staggered per slot.
const DEAL_TIME: float = 0.28
const DEAL_STAGGER: float = 0.08

## When false, presses are ignored (round over).
var input_enabled: bool = true

## Size of a board cell in local pixels, used to cap the tray cell size.
var board_cell_pixels: float = 64.0:
	set(value):
		board_cell_pixels = value
		queue_redraw()

var _tray: Array[BlocksPiece] = []
var _usable: Array[bool] = []
## Slots whose piece is currently being dragged or flying back (not drawn).
var _hidden_slots: Dictionary = {}
## Per-slot 0..1 scale for the deal pop-in.
var _appear: Array[float] = []
var _dragging_slot: int = -1
var _pallet_style: StyleBoxFlat
var _slot_style: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pallet_style = _make_style(PALLET_COLOUR, PALLET_CORNER_RADIUS)
	_pallet_style.border_color = PALLET_EDGE_COLOUR
	_pallet_style.set_border_width_all(PALLET_EDGE_WIDTH)
	_slot_style = _make_style(SLOT_COLOUR, SLOT_CORNER_RADIUS)
	resized.connect(queue_redraw)


# --- Public API ------------------------------------------------------------------

## Shows [param tray] ([BlocksPiece] or null per slot). [param usable] says
## which pieces still fit; [param animate] pops the pieces in (new deal).
func set_tray(tray: Array[BlocksPiece], usable: Array[bool], animate: bool) -> void:
	_tray = tray.duplicate()
	_usable = usable.duplicate()
	_appear.resize(_tray.size())
	_appear.fill(1.0)
	if animate:
		_play_deal()
	queue_redraw()


## Refreshes which pieces are greyed out.
func set_usable(usable: Array[bool]) -> void:
	_usable = usable.duplicate()
	queue_redraw()


## Hides or shows the piece in [param slot] (it is drawn by the drag sprite meanwhile).
func set_slot_hidden(slot: int, hidden: bool) -> void:
	if hidden:
		_hidden_slots[slot] = true
	else:
		_hidden_slots.erase(slot)
	queue_redraw()


## Ends any drag in progress without a release (e.g. the round stopped).
func cancel_drag() -> void:
	if _dragging_slot != -1:
		_dragging_slot = -1
		drag_cancelled.emit()


## Size of a cell of the piece in [param slot] in global (canvas) pixels.
func get_global_cell_pixels(slot: int) -> float:
	return _cell_pixels(slot) * get_global_transform().get_scale().x


## Global position of the centre of the piece in [param slot].
func slot_centre_global(slot: int) -> Vector2:
	return get_global_transform() * _slot_rect(slot).get_center()


## Index of the slot under [param global_position], or -1.
func slot_at_global(global_position: Vector2) -> int:
	var local: Vector2 = get_global_transform().affine_inverse() * global_position
	for slot: int in _tray.size():
		if _slot_rect(slot).has_point(local):
			return slot
	return -1


# --- Input -------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_on_press(button.global_position)
		elif _dragging_slot != -1:
			_dragging_slot = -1
			drag_released.emit(button.global_position)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging_slot != -1:
		drag_moved.emit(motion.global_position)
		accept_event()


func _notification(what: int) -> void:
	# A paused tree delivers no release, so a drag would get stuck in mid-air.
	if what == NOTIFICATION_PAUSED:
		cancel_drag()


func _on_press(global_position: Vector2) -> void:
	if not input_enabled or _dragging_slot != -1:
		return
	var slot: int = slot_at_global(global_position)
	if slot == -1 or _tray[slot] == null or _hidden_slots.has(slot):
		return
	_dragging_slot = slot
	drag_started.emit(slot, global_position)


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	draw_style_box(_pallet_style, Rect2(Vector2.ZERO, size))
	for slot: int in _tray.size():
		var rect: Rect2 = _slot_rect(slot)
		draw_style_box(_slot_style, rect)
		var piece: BlocksPiece = _tray[slot]
		if piece == null or _hidden_slots.has(slot) or _appear[slot] <= 0.0:
			continue
		var usable: bool = slot < _usable.size() and _usable[slot]
		var cell: float = _cell_pixels(slot)
		var piece_size: Vector2 = BlocksPieceSprite.pixel_size(piece, cell)
		# Scale around the slot centre for the deal pop-in, then reset.
		draw_set_transform(rect.get_center(), 0.0, Vector2.ONE * _appear[slot])
		BlocksPieceSprite.draw_piece(self, piece, -piece_size / 2.0, cell, usable)
		draw_set_transform(Vector2.ZERO)


# --- Layout ------------------------------------------------------------------------

func _slot_count() -> int:
	return maxi(1, BlocksTuning.TRAY_SIZE)


## Slots run along the longer side of the tray.
func _is_row_layout() -> bool:
	return size.x >= size.y


func _slot_rect(slot: int) -> Rect2:
	var count: int = _slot_count()
	var inner: Rect2 = Rect2(Vector2.ONE * SLOT_GAP, size - Vector2.ONE * SLOT_GAP * 2.0)
	if _is_row_layout():
		var width: float = (inner.size.x - SLOT_GAP * float(count - 1)) / float(count)
		return Rect2(inner.position + Vector2((width + SLOT_GAP) * float(slot), 0.0), Vector2(width, inner.size.y))
	var height: float = (inner.size.y - SLOT_GAP * float(count - 1)) / float(count)
	return Rect2(inner.position + Vector2(0.0, (height + SLOT_GAP) * float(slot)), Vector2(inner.size.x, height))


## Cell size for the piece in [param slot]: as big as the slot allows, but
## never more than a share of a board cell, so small pieces stay readable
## and only the longest pieces shrink a little to fit.
func _cell_pixels(slot: int) -> float:
	var rect: Rect2 = _slot_rect(slot)
	var extent: Vector2 = Vector2.ONE
	if slot < _tray.size() and _tray[slot] != null:
		extent = Vector2(_tray[slot].extent)
	var room: Vector2 = rect.size / (extent + Vector2.ONE * SLOT_PADDING_CELLS)
	return maxf(1.0, minf(minf(room.x, room.y), board_cell_pixels * MAX_CELL_SHARE_OF_BOARD))


func _play_deal() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	for slot: int in _appear.size():
		_appear[slot] = 0.0
		tween.tween_method(_set_appear.bind(slot), 0.0, 1.0, DEAL_TIME) \
				.set_delay(DEAL_STAGGER * float(slot)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_appear(value: float, slot: int) -> void:
	if slot < _appear.size():
		_appear[slot] = value
		queue_redraw()


static func _make_style(colour: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	return style
