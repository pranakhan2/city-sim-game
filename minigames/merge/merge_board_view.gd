## Draws the Tinker Bench workbench, turns pointer input into drag / tap
## requests and animates what the game tells it happened.
##
## Coordinates: items live on an internal layer laid out in fixed "board
## units" ([constant CELL_SIZE] per cell) which is scaled to fit this
## Control, so resizing or rotating the screen never disturbs a tween. There
## is no clipping: a dragged item can leave the bench (to reach the order
## cards) and is drawn above everything else while held.
##
## Input (mouse and touch): press an item and drag it - it follows the
## pointer, the cell under the pointer lights up (green = they will merge),
## and letting go reports [signal item_dropped]. A press that never moves is
## a tap ([signal cell_tapped]) for tap-tap play. Only mouse events are
## handled: a touch also arrives as an emulated mouse event, so handling
## both would act twice. Godot keeps sending motion/release to the control
## that got the press, so a drag continues even outside the bench.
##
## The view never changes rules itself: merge.gd asks [MergeBoard], then calls
## the apply_* methods here. They update the cell -> item mapping at once and
## animate in the background, so the player never waits for an animation.
class_name MergeBoardView
extends Control

## The player dropped the item from [param from_cell] at [param global_point]
## (canvas coordinates; may be over a cell, an order card or nowhere).
signal item_dropped(from_cell: Vector2i, global_point: Vector2)

## While dragging, the pointer moved (used to light up matching order cards).
signal drag_moved(from_cell: Vector2i, global_point: Vector2)

## A drag ended (dropped or cancelled); order highlights can be cleared.
signal drag_finished

## A press and release without dragging on [param cell]
## ([constant MergeBoard.NO_CELL] when on the bench frame, not a cell).
signal cell_tapped(cell: Vector2i)

## Any press on the bench (resets the idle-hint timer).
signal player_interacted

## Size of one cell in board units (the layer is scaled to fit the Control).
const CELL_SIZE: float = 100.0

## Item drawing half-size relative to the cell size.
const ITEM_RADIUS_RATIO: float = 0.4

## Pointer travel (in cells) before a press becomes a drag.
const DRAG_THRESHOLD_CELLS: float = 0.12

## Wooden bench frame around the cells (board units).
const BENCH_BORDER: float = 18.0

## Corner rounding of the bench and of each cell slot (screen pixels).
const BENCH_CORNER_RADIUS: int = 22
const SLOT_CORNER_RADIUS: int = 12

## Gap around each slot inside its cell, as a fraction of the cell.
const SLOT_INSET_RATIO: float = 0.05

## Bench colours.
const BENCH_COLOUR: Color = Color(0.72, 0.5, 0.3)
const BENCH_EDGE_COLOUR: Color = Color(0.5, 0.33, 0.18)
const SLOT_COLOUR: Color = Color(0.93, 0.84, 0.7)
const SLOT_ALT_COLOUR: Color = Color(0.9, 0.8, 0.65)

## Highlight colours: selected item, merge target, plain move/swap target.
const SELECTION_COLOUR: Color = Color(0.94, 0.89, 0.26, 0.9)
const MERGE_TARGET_COLOUR: Color = Color(0.0, 0.62, 0.45, 0.55)
const MOVE_TARGET_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.5)

## Outline width of the selection ring (board units).
const SELECTION_RING_WIDTH: float = 8.0

## Score popup and banner text.
const POPUP_COLOUR: Color = Color(1.0, 1.0, 1.0)
const POPUP_OUTLINE_COLOUR: Color = Color(0.35, 0.2, 0.1)
const POPUP_FONT_SIZE: int = 40
const POPUP_OUTLINE_SIZE: int = 10
const BANNER_FONT_SIZE: int = 64
const BANNER_COLOUR: Color = Color(1.0, 0.86, 0.3)

## Draw order of a held item (above order cards and HUD).
const DRAG_Z_INDEX: int = 100

## Draw order of popups and banners (above held items too).
const EFFECTS_Z_INDEX: int = 110

# --- Animation timings (seconds) and sizes -----------------------------------

## Held item lift.
const LIFT_SCALE: float = 1.18
const LIFT_TIME: float = 0.08
## Snapping into a cell after a move or a refused drop.
const SNAP_TIME: float = 0.14
## Sliding onto the merge partner, then the pop of the new item.
const MERGE_SLIDE_TIME: float = 0.1
const MERGE_POP_SCALE: float = 1.35
const MERGE_POP_TIME: float = 0.1
const MERGE_SETTLE_TIME: float = 0.18
## Flying to an order card and shrinking into it.
const DELIVER_FLY_TIME: float = 0.3
const DELIVER_END_SCALE: float = 0.3
## A masterpiece rising off the bench.
const SHIP_DELAY: float = 0.35
const SHIP_RISE: float = 160.0
const SHIP_TIME: float = 0.6
## A new part flying out of the crate.
const SPAWN_FLY_TIME: float = 0.28
const SPAWN_START_SCALE: float = 0.4
## Round-start pop-in, staggered per item.
const INTRO_POP_TIME: float = 0.25
const INTRO_STAGGER: float = 0.05
## Popups rise this far (board units) over this long.
const POPUP_RISE: float = 60.0
const POPUP_TIME: float = 0.8
## Banner timings.
const BANNER_IN_TIME: float = 0.18
const BANNER_HOLD_TIME: float = 0.7
const BANNER_OUT_TIME: float = 0.25
## Idle hint pulse.
const HINT_PULSE_SCALE: float = 1.15
const HINT_PULSE_TIME: float = 0.35

## When false, presses are ignored (before the round starts / after it ends).
var input_enabled: bool = true

var _board: MergeBoard
var _layer: Node2D
var _effects_layer: Node2D
var _views: Dictionary = {}  # Vector2i cell -> MergeItemView
var _selected_cell: Vector2i = MergeBoard.NO_CELL
var _press_cell: Vector2i = MergeBoard.NO_CELL
var _press_position: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _hover_cell: Vector2i = MergeBoard.NO_CELL
var _hint_cells: Array[Vector2i] = []
var _bench_style: StyleBoxFlat
var _slot_style: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layer = Node2D.new()
	add_child(_layer)
	_effects_layer = Node2D.new()
	_effects_layer.z_index = EFFECTS_Z_INDEX
	add_child(_effects_layer)
	_bench_style = StyleBoxFlat.new()
	_bench_style.bg_color = BENCH_COLOUR
	_bench_style.border_color = BENCH_EDGE_COLOUR
	_bench_style.set_border_width_all(int(BENCH_BORDER / 3.0))
	_bench_style.set_corner_radius_all(BENCH_CORNER_RADIUS)
	_slot_style = StyleBoxFlat.new()
	_slot_style.set_corner_radius_all(SLOT_CORNER_RADIUS)
	resized.connect(_on_resized)


# --- Setup -------------------------------------------------------------------

## Shows a fresh [param board] (round start): removes all items and pops
## in one view per item on the bench.
func build_from_board(board: MergeBoard) -> void:
	_board = board
	cancel_drag()
	clear_selection()
	clear_hint()
	for node: Node in _layer.get_children():
		node.queue_free()
	for node: Node in _effects_layer.get_children():
		node.queue_free()
	_views.clear()
	_on_resized()
	var order: int = 0
	for cell: Vector2i in board.all_cells():
		var tier: int = board.get_tier(cell)
		if tier == MergeBoard.EMPTY:
			continue
		var view: MergeItemView = _add_view(cell, tier, _cell_centre(cell))
		view.scale = Vector2.ZERO
		view.new_scale_tween().tween_property(view, "scale", Vector2.ONE, INTRO_POP_TIME) \
				.set_delay(INTRO_STAGGER * float(order)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		order += 1


# --- What happened (called by merge.gd after applying the rules) -------------

## The item at [param from] merged into [param to], which now holds
## [param new_tier] worth [param points].
func apply_merge(from: Vector2i, to: Vector2i, new_tier: int, points: int) -> void:
	var source: MergeItemView = _take_view(from)
	var target: MergeItemView = _views.get(to)
	var destination: Vector2 = _cell_centre(to)
	if source != null:
		var slide: Tween = source.move_to(destination, MERGE_SLIDE_TIME)
		slide.tween_callback(source.queue_free)
	if target == null:
		target = _add_view(to, new_tier, destination)
	target.stop_moving()
	target.position = destination
	var pop: Tween = target.new_scale_tween()
	pop.tween_interval(MERGE_SLIDE_TIME)
	pop.tween_callback(func() -> void:
		target.tier = new_tier
		_spawn_burst(destination, new_tier)
		if points > 0:
			show_popup(destination, "+%d" % points)
	)
	pop.tween_property(target, "scale", Vector2.ONE * MERGE_POP_SCALE, MERGE_POP_TIME).set_trans(Tween.TRANS_SINE)
	pop.tween_property(target, "scale", Vector2.ONE, MERGE_SETTLE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The item at [param from] moved to [param to]; whatever was in [param to]
## (if anything) swapped into [param from].
func apply_move(from: Vector2i, to: Vector2i) -> void:
	var moving: MergeItemView = _take_view(from)
	var displaced: MergeItemView = _take_view(to)
	if moving != null:
		_views[to] = moving
		_settle(moving, to)
	if displaced != null:
		_views[from] = displaced
		_settle(displaced, from)


## A drop that changed nothing: the held item glides back to [param cell].
func snap_back(cell: Vector2i) -> void:
	var view: MergeItemView = _views.get(cell)
	if view != null:
		_settle(view, cell)


## The item at [param cell] was delivered to the order card centred on
## [param target_global] for [param points].
func apply_delivery(cell: Vector2i, target_global: Vector2, points: int) -> void:
	var view: MergeItemView = _take_view(cell)
	var destination: Vector2 = _global_to_layer(target_global)
	show_popup(destination, "+%d" % points)
	if view == null:
		return
	_end_lift(view)
	var fly: Tween = view.move_to(destination, DELIVER_FLY_TIME, Tween.TRANS_CUBIC)
	view.new_scale_tween().tween_property(view, "scale", Vector2.ONE * DELIVER_END_SCALE, DELIVER_FLY_TIME)
	fly.tween_callback(func() -> void:
		_spawn_burst(destination, view.tier)
		view.queue_free()
	)


## The top-tier item at [param cell] ships as a masterpiece worth [param points].
func apply_ship(cell: Vector2i, points: int) -> void:
	var view: MergeItemView = _take_view(cell)
	if view == null:
		return
	var start: Vector2 = _cell_centre(cell)
	var rise: Tween = view.create_tween()
	rise.tween_interval(SHIP_DELAY)
	rise.tween_callback(func() -> void:
		show_banner("Masterpiece!")
		show_popup(start, "+%d" % points)
	)
	rise.set_parallel(true)
	rise.tween_property(view, "position:y", start.y - SHIP_RISE, SHIP_TIME).set_delay(SHIP_DELAY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rise.tween_property(view, "modulate:a", 0.0, SHIP_TIME).set_delay(SHIP_DELAY)
	rise.chain().tween_callback(view.queue_free)


## A new part of [param tier] landed in [param cell], flying out of the crate
## at [param from_global].
func add_spawned(cell: Vector2i, tier: int, from_global: Vector2) -> void:
	var view: MergeItemView = _add_view(cell, tier, _global_to_layer(from_global))
	view.scale = Vector2.ONE * SPAWN_START_SCALE
	view.move_to(_cell_centre(cell), SPAWN_FLY_TIME, Tween.TRANS_BACK)
	view.new_scale_tween().tween_property(view, "scale", Vector2.ONE, SPAWN_FLY_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Selection, hints, messages ----------------------------------------------

## Marks [param cell] as selected (tap-tap play).
func set_selected(cell: Vector2i) -> void:
	_selected_cell = cell
	queue_redraw()


## The selected cell, or [constant MergeBoard.NO_CELL].
func get_selected() -> Vector2i:
	return _selected_cell


## Clears the tap selection.
func clear_selection() -> void:
	_selected_cell = MergeBoard.NO_CELL
	queue_redraw()


## Gently pulses the items in [param cells] until [method clear_hint].
func show_hint(cells: Array[Vector2i]) -> void:
	clear_hint()
	for cell: Vector2i in cells:
		var view: MergeItemView = _views.get(cell)
		if view == null:
			continue
		_hint_cells.append(cell)
		var pulse: Tween = view.new_scale_tween().set_loops()
		pulse.tween_property(view, "scale", Vector2.ONE * HINT_PULSE_SCALE, HINT_PULSE_TIME).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(view, "scale", Vector2.ONE, HINT_PULSE_TIME).set_trans(Tween.TRANS_SINE)


## Stops the hint pulse, if any.
func clear_hint() -> void:
	for cell: Vector2i in _hint_cells:
		var view: MergeItemView = _views.get(cell)
		if view != null and not (_dragging and cell == _press_cell):
			view.new_scale_tween().tween_property(view, "scale", Vector2.ONE, HINT_PULSE_TIME / 2.0)
	_hint_cells.clear()


## A "+points" label rising from [param layer_position] (board units).
func show_popup(layer_position: Vector2, text: String) -> void:
	var popup: Label = _make_outlined_label(text, POPUP_FONT_SIZE, POPUP_COLOUR)
	popup.size = Vector2(CELL_SIZE * 2.0, POPUP_FONT_SIZE * 1.5)
	popup.position = layer_position - popup.size / 2.0
	_effects_layer.add_child(popup)
	var tween: Tween = popup.create_tween().set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - POPUP_RISE, POPUP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_TIME * 0.5).set_delay(POPUP_TIME * 0.5)
	tween.chain().tween_callback(popup.queue_free)


## A big centred message that pops in, holds and fades. Does not block.
func show_banner(text: String) -> void:
	if _board == null:
		return
	var board_size: Vector2 = _board_units_size()
	var banner: Label = _make_outlined_label(text, BANNER_FONT_SIZE, BANNER_COLOUR)
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.size = Vector2(board_size.x, BANNER_FONT_SIZE * 3.0)
	banner.position = Vector2(0.0, board_size.y / 2.0 - banner.size.y / 2.0)
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2.ZERO
	_effects_layer.add_child(banner)
	var tween: Tween = banner.create_tween()
	tween.tween_property(banner, "scale", Vector2.ONE, BANNER_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BANNER_HOLD_TIME)
	tween.tween_property(banner, "modulate:a", 0.0, BANNER_OUT_TIME)
	tween.tween_callback(banner.queue_free)


# --- Drag control and coordinates --------------------------------------------

## True while the player holds an item.
func is_dragging() -> bool:
	return _dragging


## Drops whatever is held back into its cell (round ended mid-drag).
func cancel_drag() -> void:
	var was_dragging: bool = _dragging
	_dragging = false
	_hover_cell = MergeBoard.NO_CELL
	if was_dragging:
		snap_back(_press_cell)
		drag_finished.emit()
	_press_cell = MergeBoard.NO_CELL
	queue_redraw()


## The cell under [param global_point], or [constant MergeBoard.NO_CELL].
func global_to_cell(global_point: Vector2) -> Vector2i:
	var cell: Vector2i = _layer_to_cell(_global_to_layer(global_point))
	return cell if _is_inside(cell) else MergeBoard.NO_CELL


## Centre of [param cell] in this Control's local coordinates (used by tools
## that simulate input).
func cell_to_local(cell: Vector2i) -> Vector2:
	return _layer.position + _cell_centre(cell) * _layer.scale


## Centre of [param cell] in canvas coordinates (used to point hints).
func cell_to_global(cell: Vector2i) -> Vector2:
	return get_global_transform() * cell_to_local(cell)


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_on_press(button.position)
		else:
			_on_release(button.position)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _press_cell != MergeBoard.NO_CELL:
		_on_drag(motion.position)
		accept_event()


func _on_press(local_position: Vector2) -> void:
	player_interacted.emit()
	if _dragging:
		return  # a second press while holding (multi-touch) is ignored
	_press_cell = MergeBoard.NO_CELL
	if not input_enabled or _board == null:
		return
	_press_cell = _layer_to_cell(_local_to_layer(local_position))
	_press_position = local_position
	if not _is_inside(_press_cell):
		_press_cell = MergeBoard.NO_CELL
		cell_tapped.emit(MergeBoard.NO_CELL)


func _on_drag(local_position: Vector2) -> void:
	if not input_enabled:
		return
	if not _dragging:
		var threshold: float = DRAG_THRESHOLD_CELLS * CELL_SIZE * _layer.scale.x
		if local_position.distance_to(_press_position) < threshold or not _views.has(_press_cell):
			return
		_start_drag()
	var view: MergeItemView = _views.get(_press_cell)
	var layer_point: Vector2 = _local_to_layer(local_position)
	if view != null:
		view.position = layer_point + _drag_offset
	var hovered: Vector2i = _layer_to_cell(layer_point)
	hovered = hovered if _is_inside(hovered) and hovered != _press_cell else MergeBoard.NO_CELL
	if hovered != _hover_cell:
		_hover_cell = hovered
		queue_redraw()
	drag_moved.emit(_press_cell, get_global_transform() * local_position)


func _on_release(local_position: Vector2) -> void:
	var cell: Vector2i = _press_cell
	_press_cell = MergeBoard.NO_CELL
	if cell == MergeBoard.NO_CELL:
		return
	if _dragging:
		_dragging = false
		_hover_cell = MergeBoard.NO_CELL
		var view: MergeItemView = _views.get(cell)
		if view != null:
			_end_lift(view)
		queue_redraw()
		drag_finished.emit()
		item_dropped.emit(cell, get_global_transform() * local_position)
	elif input_enabled and _layer_to_cell(_local_to_layer(local_position)) == cell:
		# A press that slid off its cell without becoming a drag is ignored.
		cell_tapped.emit(cell)


func _start_drag() -> void:
	_dragging = true
	clear_selection()
	clear_hint()
	var view: MergeItemView = _views[_press_cell]
	view.stop_moving()
	view.z_index = DRAG_Z_INDEX
	view.lifted = true
	view.new_scale_tween().tween_property(view, "scale", Vector2.ONE * LIFT_SCALE, LIFT_TIME)
	_drag_offset = view.position - _local_to_layer(_press_position)


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	if _board == null:
		return
	var cell_pixels: float = CELL_SIZE * _layer.scale.x
	var board_rect: Rect2 = Rect2(_layer.position, _board_units_size() * _layer.scale.x)
	draw_style_box(_bench_style, board_rect.grow(BENCH_BORDER * _layer.scale.x))
	var inset: float = cell_pixels * SLOT_INSET_RATIO
	for cell: Vector2i in _board.all_cells():
		var slot: Rect2 = Rect2(_layer.position + Vector2(cell) * cell_pixels, Vector2.ONE * cell_pixels).grow(-inset)
		_slot_style.bg_color = _slot_colour(cell)
		draw_style_box(_slot_style, slot)
	if _selected_cell != MergeBoard.NO_CELL:
		draw_arc(cell_to_local(_selected_cell), cell_pixels * 0.44, 0.0, TAU, MergeItemArt.ROUND_SEGMENTS, SELECTION_COLOUR, SELECTION_RING_WIDTH * _layer.scale.x, true)


func _slot_colour(cell: Vector2i) -> Color:
	if _dragging and cell == _hover_cell:
		return SLOT_COLOUR.blend(MERGE_TARGET_COLOUR if _board.can_merge(_press_cell, cell) else MOVE_TARGET_COLOUR)
	return SLOT_COLOUR if (cell.x + cell.y) % 2 == 0 else SLOT_ALT_COLOUR


func _on_resized() -> void:
	if _board == null:
		return
	# Leave room for the bench frame, keep cells square and centre the bench.
	var units: Vector2 = _board_units_size() + Vector2.ONE * BENCH_BORDER * 2.0
	var scale_factor: float = maxf(0.01, minf(size.x / units.x, size.y / units.y))
	_layer.scale = Vector2.ONE * scale_factor
	_layer.position = (size - _board_units_size() * scale_factor) / 2.0
	_effects_layer.scale = _layer.scale
	_effects_layer.position = _layer.position
	queue_redraw()


# --- Internals ---------------------------------------------------------------

func _board_units_size() -> Vector2:
	return Vector2(_board.width, _board.height) * CELL_SIZE


func _cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE


func _local_to_layer(local_position: Vector2) -> Vector2:
	return (local_position - _layer.position) / _layer.scale


func _global_to_layer(global_point: Vector2) -> Vector2:
	return _local_to_layer(get_global_transform().affine_inverse() * global_point)


func _layer_to_cell(layer_point: Vector2) -> Vector2i:
	return Vector2i(floori(layer_point.x / CELL_SIZE), floori(layer_point.y / CELL_SIZE))


func _is_inside(cell: Vector2i) -> bool:
	return _board != null and _board.is_inside(cell)


func _add_view(cell: Vector2i, tier: int, at: Vector2) -> MergeItemView:
	var view: MergeItemView = MergeItemView.new()
	view.radius = CELL_SIZE * ITEM_RADIUS_RATIO
	view.tier = tier
	view.position = at
	_layer.add_child(view)
	_views[cell] = view
	return view


## Removes and returns the view in [param cell] (null if none).
func _take_view(cell: Vector2i) -> MergeItemView:
	var view: MergeItemView = _views.get(cell)
	_views.erase(cell)
	return view


## Glides [param view] into [param cell] and puts it down.
func _settle(view: MergeItemView, cell: Vector2i) -> void:
	_end_lift(view)
	view.move_to(_cell_centre(cell), SNAP_TIME, Tween.TRANS_BACK)
	view.new_scale_tween().tween_property(view, "scale", Vector2.ONE, SNAP_TIME)


func _end_lift(view: MergeItemView) -> void:
	view.lifted = false
	view.z_index = 0


func _spawn_burst(layer_position: Vector2, tier: int) -> void:
	var burst: MergeEffect = MergeEffect.make_burst(MergeItemArt.colour_for_tier(tier), CELL_SIZE * ITEM_RADIUS_RATIO)
	burst.position = layer_position
	_effects_layer.add_child(burst)


func _make_outlined_label(text: String, font_size: int, colour: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", POPUP_OUTLINE_COLOUR)
	label.add_theme_constant_override("outline_size", POPUP_OUTLINE_SIZE)
	return label
