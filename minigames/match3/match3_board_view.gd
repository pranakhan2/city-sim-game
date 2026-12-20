## Draws the Café Match board, turns pointer input into swap requests and
## animates everything [Match3Board] reports.
##
## Coordinates: pieces live on an internal layer laid out in fixed "board
## units" ([constant CELL_SIZE] per cell) which is scaled to fit this
## Control, so resizing or rotating the screen never disturbs a running tween.
## The board is centred in the Control and clipped to its own square.
##
## Input (mouse and touch, read through [MinigamePointer] so each gesture is
## handled exactly once): press a treat and drag towards a neighbour. The
## treat follows the pointer along the drag's main axis, and the swap fires
## as soon as the drag passes [constant SWIPE_THRESHOLD_CELLS] - no need to
## let go or to reach the other cell. A quick flick that is let go past
## [constant RELEASE_SWIPE_THRESHOLD_CELLS] also swaps. Anything shorter is a
## tap: tap one treat, then a neighbour (tap-tap play). The view only
## *requests* swaps via [signal swap_requested]; the game (match3.gd)
## decides and then calls the animate_* coroutines, awaiting them.
class_name Match3BoardView
extends Control

## The player asked to swap the pieces in two adjacent cells.
signal swap_requested(from_cell: Vector2i, to_cell: Vector2i)

## Any press on the board (used to reset the idle-hint timer).
signal player_interacted

## Size of one cell in board units (the layer is scaled to fit the Control).
const CELL_SIZE: float = 100.0

## Piece radius relative to the cell size.
const PIECE_RADIUS_RATIO: float = 0.38

## Drag distance (in cells, along the main axis) at which a held drag
## commits the swap straight away, while the pointer is still down.
const SWIPE_THRESHOLD_CELLS: float = 0.33

## Shorter drags still swap if the pointer is let go past this distance
## (in cells), so a fast little flick counts; below it the gesture is a tap.
const RELEASE_SWIPE_THRESHOLD_CELLS: float = 0.18

## How far (in cells) a dragged treat leans towards a board edge that has
## no neighbour, so the drag still feels "held" but clearly goes nowhere.
const EDGE_DRAG_REACH_CELLS: float = 0.1

## A dragged treat that was not swapped glides back to its cell this fast.
const DRAG_RETURN_TIME: float = 0.1

## Rounded frame drawn around the board.
const FRAME_COLOUR: Color = Color(0.55, 0.36, 0.24)

## Frame thickness (screen pixels).
const FRAME_WIDTH: float = 10.0

## Frame corner radius (screen pixels).
const FRAME_CORNER_RADIUS: int = 18

## Checkerboard cell colours (light / dark), like a café tablecloth.
const CELL_LIGHT_COLOUR: Color = Color(0.99, 0.95, 0.88)
const CELL_DARK_COLOUR: Color = Color(0.95, 0.88, 0.78)

## Highlight under the selected treat.
const SELECTION_COLOUR: Color = Color(1.0, 0.75, 0.3, 0.75)

## Score popup text colour and outline.
const POPUP_COLOUR: Color = Color(1.0, 1.0, 1.0)
const POPUP_OUTLINE_COLOUR: Color = Color(0.45, 0.22, 0.1)

## Score popup font size (board units) and outline thickness.
const POPUP_FONT_SIZE: int = 44
const POPUP_OUTLINE_SIZE: int = 12

## Banner (combo / shuffle) font size (board units).
const BANNER_FONT_SIZE: int = 80

## Banner text colour.
const BANNER_COLOUR: Color = Color(1.0, 0.86, 0.3)

# --- Animation timings (seconds) ---------------------------------------------

## Swapping two treats.
const SWAP_TIME: float = 0.16
## Each half of the bounce-back after an invalid swap.
const INVALID_SWAP_TIME: float = 0.12
## Fraction of a cell an invalid swap travels before bouncing back.
const INVALID_SWAP_REACH: float = 0.45
## Treats swelling before they pop.
const POP_GROW_TIME: float = 0.08
## Treats shrinking away.
const POP_SHRINK_TIME: float = 0.14
## Scale treats swell to before popping.
const POP_GROW_SCALE: float = 1.3
## A newly created special growing in.
const CREATE_TIME: float = 0.22
## Falling: base time plus time per cell fallen.
const FALL_BASE_TIME: float = 0.12
const FALL_TIME_PER_CELL: float = 0.05
## Landing squash and its recovery.
const LAND_SQUASH_TIME: float = 0.07
const LAND_SQUASH_SCALE: Vector2 = Vector2(1.14, 0.86)
## Pause between cascade steps so each chain reads clearly.
const STEP_GAP_TIME: float = 0.05
## Score popups rise this far (board units) over this long.
const POPUP_RISE: float = 70.0
const POPUP_TIME: float = 0.8
## Banner timings.
const BANNER_IN_TIME: float = 0.18
const BANNER_HOLD_TIME: float = 0.55
const BANNER_OUT_TIME: float = 0.25
## Shuffle: pieces fly to their new cells.
const SHUFFLE_TIME: float = 0.45
## Round-start drop-in: per-row stagger and fall time.
const INTRO_ROW_STAGGER: float = 0.04
const INTRO_FALL_TIME: float = 0.35
## Idle hint pulse.
const HINT_PULSE_TIME: float = 0.35
const HINT_PULSE_SCALE: float = 1.18
## Selected piece "lift".
const SELECTED_SCALE: float = 1.12

## When false, presses are ignored (while the game is animating). Turning
## it off mid-drag puts the dragged treat back.
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not value:
			_cancel_gesture()

var _columns: int = 0
var _rows: int = 0
## Board-sized clipping area, so treats dropping in from above stay hidden
## until they enter the board (the view itself may be taller than the board).
var _clip: Control
var _layer: Node2D
var _effects_layer: Node2D
var _nodes: Dictionary = {}  # piece id -> Match3PieceView
var _selected_cell: Vector2i = Vector2i(-1, -1)
## Turns mouse / touch events into a single press-move-release stream.
var _pointer: MinigamePointer = MinigamePointer.new()
## Cell the current gesture started on, or (-1, -1) when there is none.
var _press_cell: Vector2i = Vector2i(-1, -1)
var _press_position: Vector2 = Vector2.ZERO
## The treat being dragged (follows the pointer), or null.
var _drag_view: Match3PieceView
## Glides a let-go treat back to its cell; cut short by the next press.
var _return_tween: Tween
var _returning_view: Match3PieceView
var _returning_home: Vector2 = Vector2.ZERO
var _hint_tween: Tween
var _hint_ids: Array[int] = []
var _frame_style: StyleBoxFlat
## Bumped by [method build_from_board]; multi-stage animations stop if it
## changes under them (the round was restarted mid-animation).
var _generation: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_layer = Node2D.new()
	_clip.add_child(_layer)
	_effects_layer = Node2D.new()
	_clip.add_child(_effects_layer)
	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color.TRANSPARENT
	_frame_style.border_color = FRAME_COLOUR
	_frame_style.set_border_width_all(int(FRAME_WIDTH))
	_frame_style.set_corner_radius_all(FRAME_CORNER_RADIUS)
	resized.connect(_on_resized)


# --- Setup -------------------------------------------------------------------

## Removes all pieces and creates one view per piece on [param board], with a
## playful drop-in from above. Awaitable (returns when the drop has landed).
func build_from_board(board: Match3Board) -> void:
	_generation += 1
	_columns = board.width
	_rows = board.height
	_cancel_gesture()
	clear_selection()
	clear_hint()
	for node: Node in _layer.get_children():
		node.queue_free()
	for node: Node in _effects_layer.get_children():
		node.queue_free()
	_nodes.clear()
	_on_resized()
	var tween: Tween = _new_parallel_tween()
	for y: int in _rows:
		for x: int in _columns:
			var cell: Vector2i = Vector2i(x, y)
			var piece: Match3Board.Piece = board.get_piece(cell)
			var view: Match3PieceView = _add_piece_view(piece.id, piece.kind, piece.special, _cell_centre(cell))
			view.position.y -= float(_rows) * CELL_SIZE
			# Bottom rows land first, like pouring treats onto a tray.
			var delay: float = float(_rows - 1 - y) * INTRO_ROW_STAGGER
			tween.tween_property(view, "position", _cell_centre(cell), INTRO_FALL_TIME) \
					.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished


# --- Animations (all awaitable) ----------------------------------------------

## Slides the pieces [param id_a] (now at [param cell_b]) and [param id_b]
## (now at [param cell_a]) into their swapped places.
func animate_swap(id_a: int, id_b: int, cell_a: Vector2i, cell_b: Vector2i) -> void:
	clear_selection()
	var tween: Tween = _new_parallel_tween()
	_tween_move(tween, id_a, _cell_centre(cell_b), SWAP_TIME)
	_tween_move(tween, id_b, _cell_centre(cell_a), SWAP_TIME)
	await tween.finished


## Nudges the two pieces towards each other and bounces them back.
func animate_invalid_swap(id_a: int, id_b: int, cell_a: Vector2i, cell_b: Vector2i) -> void:
	clear_selection()
	var reach: Vector2 = Vector2(cell_b - cell_a) * CELL_SIZE * INVALID_SWAP_REACH
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	_tween_move(tween, id_a, _cell_centre(cell_a) + reach, INVALID_SWAP_TIME)
	_tween_move(tween, id_b, _cell_centre(cell_b) - reach, INVALID_SWAP_TIME)
	tween.chain()
	_tween_move(tween, id_a, _cell_centre(cell_a), INVALID_SWAP_TIME, Tween.TRANS_ELASTIC)
	_tween_move(tween, id_b, _cell_centre(cell_b), INVALID_SWAP_TIME, Tween.TRANS_ELASTIC)
	await tween.finished


## Plays one clear-fall-refill step: pops, special effects, the score popup
## ([param points]), a combo banner when [param multiplier] > 1, new
## specials, then falling and new treats dropping in.
func animate_step(step: Match3Board.StepResult, points: int, multiplier: int) -> void:
	var generation: int = _generation
	_play_activation_effects(step.activations)
	await _animate_pops(step.cleared)
	if generation != _generation:
		return
	_show_score_popup(step.cleared, points)
	if multiplier > 1:
		show_banner("Combo x%d!" % multiplier)
	if not step.created.is_empty():
		await _animate_creations(step.created)
		if generation != _generation:
			return
	await _animate_falls(step.falls, step.spawned)
	if generation != _generation:
		return
	await _wait(STEP_GAP_TIME)


## Moves every piece to its new cell after a reshuffle (kinds can change).
func animate_shuffle(moves: Array[Dictionary]) -> void:
	show_banner("No moves - shuffling!")
	var tween: Tween = _new_parallel_tween()
	for move: Dictionary in moves:
		var view: Match3PieceView = _nodes.get(move["id"])
		if view == null:
			continue
		view.kind = move["kind"]
		view.special = move["special"]
		_tween_move(tween, move["id"], _cell_centre(move["to"]), SHUFFLE_TIME, Tween.TRANS_BACK)
	await tween.finished


## Shows a big centred message that pops in, holds and fades
## (combo callouts, shuffle notice). Does not block.
func show_banner(text: String) -> void:
	var banner: Label = _make_outlined_label(text, BANNER_FONT_SIZE, BANNER_COLOUR)
	var board_size: Vector2 = Vector2(_columns, _rows) * CELL_SIZE
	banner.size = Vector2(board_size.x, BANNER_FONT_SIZE * 2.0)
	banner.position = Vector2(0.0, board_size.y / 2.0 - banner.size.y / 2.0)
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2.ZERO
	_effects_layer.add_child(banner)
	var tween: Tween = banner.create_tween()
	tween.tween_property(banner, "scale", Vector2.ONE, BANNER_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BANNER_HOLD_TIME)
	tween.tween_property(banner, "modulate:a", 0.0, BANNER_OUT_TIME)
	tween.tween_callback(banner.queue_free)


## Gently pulses the two pieces of a suggested swap until [method clear_hint].
func show_hint(id_a: int, id_b: int) -> void:
	clear_hint()
	_hint_ids = [id_a, id_b]
	_hint_tween = create_tween().set_loops()
	_hint_tween.set_parallel(true)
	for piece_id: int in _hint_ids:
		var view: Match3PieceView = _nodes.get(piece_id)
		if view != null:
			_hint_tween.tween_property(view, "scale", Vector2.ONE * HINT_PULSE_SCALE, HINT_PULSE_TIME).set_trans(Tween.TRANS_SINE)
	_hint_tween.chain()
	for piece_id: int in _hint_ids:
		var view: Match3PieceView = _nodes.get(piece_id)
		if view != null:
			_hint_tween.tween_property(view, "scale", Vector2.ONE, HINT_PULSE_TIME).set_trans(Tween.TRANS_SINE)


## Stops the hint pulse, if any.
func clear_hint() -> void:
	if _hint_tween != null:
		_hint_tween.kill()
		_hint_tween = null
	for piece_id: int in _hint_ids:
		var view: Match3PieceView = _nodes.get(piece_id)
		if view != null:
			view.scale = Vector2.ONE
	_hint_ids.clear()


## Deselects the tapped treat, if any.
func clear_selection() -> void:
	if _selected_cell != Vector2i(-1, -1):
		_set_cell_scale(_selected_cell, Vector2.ONE)
	_selected_cell = Vector2i(-1, -1)
	queue_redraw()


## Screen-space (this Control's local) centre of [param cell]; used by tests
## and tools that simulate input.
func cell_to_local(cell: Vector2i) -> Vector2:
	return _cell_centre(cell) * _layer.scale + _clip.position


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not MinigamePointer.is_pointer_event(event):
		return
	# Accept even the copies MinigamePointer ignores, so no parent reacts.
	accept_event()
	match _pointer.read(event):
		MinigamePointer.Phase.PRESS:
			_on_press(_pointer.position)
		MinigamePointer.Phase.MOVE:
			_on_drag(_pointer.position)
		MinigamePointer.Phase.RELEASE:
			_on_release(_pointer.position)
		MinigamePointer.Phase.CANCEL:
			_cancel_gesture()


func _notification(what: int) -> void:
	# A paused tree delivers no release, so a held treat would stay crooked.
	if what == NOTIFICATION_PAUSED:
		_cancel_gesture()


func _on_press(local_position: Vector2) -> void:
	player_interacted.emit()
	_reset_drag()  # the pointer itself has just started this new gesture
	if not input_enabled:
		return
	var cell: Vector2i = _local_to_cell(local_position)
	if not _is_inside(cell):
		clear_selection()
		return
	_press_cell = cell
	_press_position = local_position
	_finish_return_glide()
	_drag_view = _view_at_cell(cell)


func _on_drag(local_position: Vector2) -> void:
	if not _is_pressing() or not input_enabled:
		return
	var direction: Vector2i = _drag_direction(local_position)
	if _drag_distance_cells(local_position) >= SWIPE_THRESHOLD_CELLS and _is_inside(_press_cell + direction):
		_commit_swipe(direction)
		return
	_follow_pointer(local_position)


func _on_release(local_position: Vector2) -> void:
	if not _is_pressing() or not input_enabled:
		_cancel_gesture()
		return
	var direction: Vector2i = _drag_direction(local_position)
	if _drag_distance_cells(local_position) >= RELEASE_SWIPE_THRESHOLD_CELLS:
		if _is_inside(_press_cell + direction):
			_commit_swipe(direction)
		else:
			_cancel_gesture()  # dragged off the board edge: nothing to swap with
		return
	var cell: Vector2i = _press_cell
	_reset_drag(false)  # a tap barely moved the treat: snap, no glide
	_on_tap(cell)


## Ends the gesture and asks for the swap with the neighbour in
## [param direction]. The dragged treat is left where the finger had it, so
## the swap animation continues smoothly from there.
func _commit_swipe(direction: Vector2i) -> void:
	var from: Vector2i = _press_cell
	var view: Match3PieceView = _drag_view
	_pointer.cancel()
	_press_cell = Vector2i(-1, -1)
	_drag_view = null
	clear_selection()
	swap_requested.emit(from, from + direction)
	if input_enabled:
		# The game did not take the swap (it never ignores one while input is
		# enabled, but never leave a treat hanging off its cell).
		_settle_piece_at(view, from)


## Moves the held treat along the drag's main axis, up to the swipe
## threshold (or a small lean at a board edge), so it feels picked up.
func _follow_pointer(local_position: Vector2) -> void:
	if _drag_view == null:
		return
	var direction: Vector2i = _drag_direction(local_position)
	var reach_cells: float = SWIPE_THRESHOLD_CELLS if _is_inside(_press_cell + direction) else EDGE_DRAG_REACH_CELLS
	var distance_cells: float = _drag_distance_cells(local_position)
	var along_cells: float = minf(distance_cells, reach_cells)
	# Past the tap slop this is a real drag, which replaces any tap
	# selection; finger jitter during a tap must not clear it.
	if distance_cells >= RELEASE_SWIPE_THRESHOLD_CELLS and _selected_cell != Vector2i(-1, -1):
		clear_selection()
	_drag_view.position = _cell_centre(_press_cell) + Vector2(direction) * along_cells * CELL_SIZE


## Forgets the current gesture (ignoring the rest of its events) and puts
## the held treat back on its cell.
func _cancel_gesture() -> void:
	_pointer.cancel()
	_reset_drag()


## Drops the drag state and puts the held treat back on its cell (gliding
## when [param animate], else at once). Leaves [MinigamePointer] alone.
func _reset_drag(animate: bool = true) -> void:
	if _is_pressing():
		_settle_piece_at(_drag_view, _press_cell, animate)
	_press_cell = Vector2i(-1, -1)
	_drag_view = null


## Puts [param view] back on [param cell] (gliding when [param animate]).
func _settle_piece_at(view: Match3PieceView, cell: Vector2i, animate: bool = true) -> void:
	if view == null or not is_instance_valid(view):
		return
	var home: Vector2 = _cell_centre(cell)
	if view.position == home:
		return
	if not animate:
		view.position = home
		return
	_finish_return_glide()
	_returning_view = view
	_returning_home = home
	_return_tween = create_tween()
	_return_tween.tween_property(view, "position", home, DRAG_RETURN_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Jumps a still-gliding treat straight home, so a new gesture (or the
## next swap animation) never fights its tween.
func _finish_return_glide() -> void:
	if _return_tween != null and _return_tween.is_running():
		_return_tween.kill()
		if is_instance_valid(_returning_view):
			_returning_view.position = _returning_home
	_return_tween = null
	_returning_view = null


func _is_pressing() -> bool:
	return _press_cell != Vector2i(-1, -1)


## Neighbour direction of the drag so far: its dominant axis (ties go to
## the vertical, so a perfect diagonal still picks something stable).
func _drag_direction(local_position: Vector2) -> Vector2i:
	var moved: Vector2 = local_position - _press_position
	if absf(moved.x) > absf(moved.y):
		return Vector2i(1 if moved.x > 0.0 else -1, 0)
	return Vector2i(0, 1 if moved.y > 0.0 else -1)


## How far the drag has gone along its dominant axis, in cells.
func _drag_distance_cells(local_position: Vector2) -> float:
	var moved: Vector2 = local_position - _press_position
	var cell_pixels: float = CELL_SIZE * _layer.scale.x
	return maxf(absf(moved.x), absf(moved.y)) / cell_pixels


func _on_tap(cell: Vector2i) -> void:
	if _selected_cell == cell:
		clear_selection()
	elif _selected_cell != Vector2i(-1, -1) and Match3Board.are_adjacent(_selected_cell, cell):
		var from: Vector2i = _selected_cell
		clear_selection()
		swap_requested.emit(from, cell)
	else:
		clear_selection()
		_selected_cell = cell
		_set_cell_scale(cell, Vector2.ONE * SELECTED_SCALE)
		queue_redraw()


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	if _columns == 0:
		return
	var cell_pixels: float = CELL_SIZE * _layer.scale.x
	for y: int in _rows:
		for x: int in _columns:
			var colour: Color = CELL_LIGHT_COLOUR if (x + y) % 2 == 0 else CELL_DARK_COLOUR
			draw_rect(Rect2(_clip.position + Vector2(x, y) * cell_pixels, Vector2.ONE * cell_pixels), colour)
	if _selected_cell != Vector2i(-1, -1):
		var centre: Vector2 = cell_to_local(_selected_cell)
		draw_circle(centre, cell_pixels * 0.48, SELECTION_COLOUR)
	var board_rect: Rect2 = Rect2(_clip.position, _clip.size)
	draw_style_box(_frame_style, board_rect.grow(FRAME_WIDTH / 2.0))


func _on_resized() -> void:
	if _columns == 0 or _rows == 0:
		return
	# Leave room for the frame, keep cells square and centre the board.
	var usable: Vector2 = size - Vector2.ONE * FRAME_WIDTH * 2.0
	var scale_factor: float = maxf(0.01, minf(usable.x / (_columns * CELL_SIZE), usable.y / (_rows * CELL_SIZE)))
	var board_pixels: Vector2 = Vector2(_columns, _rows) * CELL_SIZE * scale_factor
	_clip.position = (size - board_pixels) / 2.0
	_clip.size = board_pixels
	_layer.scale = Vector2.ONE * scale_factor
	_effects_layer.scale = _layer.scale
	queue_redraw()


# --- Internals ---------------------------------------------------------------

func _cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE


func _local_to_cell(local_position: Vector2) -> Vector2i:
	var board_position: Vector2 = (local_position - _clip.position) / _layer.scale
	return Vector2i(floori(board_position.x / CELL_SIZE), floori(board_position.y / CELL_SIZE))


func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _columns and cell.y < _rows


func _piece_radius() -> float:
	return CELL_SIZE * PIECE_RADIUS_RATIO


func _add_piece_view(piece_id: int, kind: int, special: int, at: Vector2) -> Match3PieceView:
	var view: Match3PieceView = Match3PieceView.new()
	view.piece_id = piece_id
	view.radius = _piece_radius()
	view.kind = kind
	view.special = special
	view.position = at
	_layer.add_child(view)
	_nodes[piece_id] = view
	return view


func _set_cell_scale(cell: Vector2i, new_scale: Vector2) -> void:
	var view: Match3PieceView = _view_at_cell(cell)
	if view != null:
		view.scale = new_scale


## The treat whose resting place is [param cell] (views do not store their
## cell, the board does), or null. Uses the nearest view within half a cell,
## so a treat that is being dragged or nudged is still found.
func _view_at_cell(cell: Vector2i) -> Match3PieceView:
	var centre: Vector2 = _cell_centre(cell)
	var best: Match3PieceView = null
	var best_distance: float = CELL_SIZE * 0.5
	for view: Match3PieceView in _nodes.values():
		var distance: float = view.position.distance_to(centre)
		if distance < best_distance:
			best = view
			best_distance = distance
	return best


## A parallel tween with a tiny interval so awaiting it is always safe, even
## if nothing was added (an empty tween would never emit finished).
func _new_parallel_tween() -> Tween:
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_interval(0.0)
	return tween


func _tween_move(tween: Tween, piece_id: int, to: Vector2, duration: float, transition: Tween.TransitionType = Tween.TRANS_QUAD) -> void:
	var view: Match3PieceView = _nodes.get(piece_id)
	if view == null:
		return
	tween.tween_property(view, "position", to, duration).set_trans(transition).set_ease(Tween.EASE_OUT)


func _wait(seconds: float) -> void:
	# process_always = false, so waits freeze while the game is paused.
	await get_tree().create_timer(seconds, false).timeout


func _animate_pops(cleared: Array[Dictionary]) -> void:
	var tween: Tween = _new_parallel_tween()
	for record: Dictionary in cleared:
		var view: Match3PieceView = _nodes.get(record["id"])
		if view == null:
			continue
		_nodes.erase(record["id"])
		tween.tween_property(view, "scale", Vector2.ONE * POP_GROW_SCALE, POP_GROW_TIME).set_trans(Tween.TRANS_SINE)
		tween.tween_property(view, "scale", Vector2.ZERO, POP_SHRINK_TIME).set_delay(POP_GROW_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(view, "modulate:a", 0.0, POP_SHRINK_TIME).set_delay(POP_GROW_TIME)
		var burst: Match3Effect = Match3Effect.make_burst(Match3PieceView.colour_for_kind(record["kind"]), _piece_radius())
		burst.position = _cell_centre(record["cell"])
		_effects_layer.add_child(burst)
	var generation: int = _generation
	await tween.finished
	if generation == _generation:
		_free_unreferenced_pieces()


func _free_unreferenced_pieces() -> void:
	# Popped pieces were removed from _nodes; free their nodes now.
	for child: Node in _layer.get_children():
		var view: Match3PieceView = child as Match3PieceView
		if view != null and not _nodes.has(view.piece_id):
			view.queue_free()


func _play_activation_effects(activations: Array[Dictionary]) -> void:
	var board_size: Vector2 = Vector2(_columns, _rows) * CELL_SIZE
	for activation: Dictionary in activations:
		var centre: Vector2 = _cell_centre(activation["cell"])
		var effect: Match3Effect
		match int(activation["special"]):
			Match3Board.Special.LINE_ROW:
				effect = Match3Effect.make_beam(true, board_size.x, CELL_SIZE * 0.5, Color.WHITE)
				centre.x = board_size.x / 2.0
			Match3Board.Special.LINE_COLUMN:
				effect = Match3Effect.make_beam(false, board_size.y, CELL_SIZE * 0.5, Color.WHITE)
				centre.y = board_size.y / 2.0
			Match3Board.Special.AREA:
				effect = Match3Effect.make_ring(CELL_SIZE * (Match3Tuning.AREA_RADIUS + 1.0), Match3PieceView.HALO_COLOUR)
			_:
				effect = Match3Effect.make_ring(board_size.length() / 2.0, Color.WHITE)
		effect.position = centre
		_effects_layer.add_child(effect)


func _show_score_popup(cleared: Array[Dictionary], points: int) -> void:
	if cleared.is_empty() or points <= 0:
		return
	var middle: Vector2 = Vector2.ZERO
	for record: Dictionary in cleared:
		middle += _cell_centre(record["cell"])
	middle /= float(cleared.size())
	var popup: Label = _make_outlined_label("+%d" % points, POPUP_FONT_SIZE, POPUP_COLOUR)
	popup.size = Vector2(CELL_SIZE * 3.0, POPUP_FONT_SIZE * 1.5)
	popup.position = middle - popup.size / 2.0
	_effects_layer.add_child(popup)
	var tween: Tween = popup.create_tween().set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - POPUP_RISE, POPUP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_TIME * 0.5).set_delay(POPUP_TIME * 0.5)
	tween.chain().tween_callback(popup.queue_free)


func _animate_creations(created: Array[Dictionary]) -> void:
	var tween: Tween = _new_parallel_tween()
	for record: Dictionary in created:
		var view: Match3PieceView = _add_piece_view(record["id"], record["kind"], record["special"], _cell_centre(record["cell"]))
		view.scale = Vector2.ZERO
		tween.tween_property(view, "scale", Vector2.ONE, CREATE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var ring: Match3Effect = Match3Effect.make_ring(CELL_SIZE, Color.WHITE)
		ring.position = view.position
		_effects_layer.add_child(ring)
	await tween.finished


func _animate_falls(falls: Array[Dictionary], spawned: Array[Dictionary]) -> void:
	var tween: Tween = _new_parallel_tween()
	for fall: Dictionary in falls:
		var view: Match3PieceView = _nodes.get(fall["id"])
		if view != null:
			_tween_fall(tween, view, fall["to"], fall["to"].y - fall["from"].y)
	for record: Dictionary in spawned:
		var start: Vector2 = _cell_centre(Vector2i(record["cell"].x, record["start_row"]))
		var view: Match3PieceView = _add_piece_view(record["id"], record["kind"], record["special"], start)
		_tween_fall(tween, view, record["cell"], record["cell"].y - record["start_row"])
	await tween.finished


func _tween_fall(tween: Tween, view: Match3PieceView, to_cell: Vector2i, distance_cells: int) -> void:
	var fall_time: float = FALL_BASE_TIME + FALL_TIME_PER_CELL * float(distance_cells)
	tween.tween_property(view, "position", _cell_centre(to_cell), fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# A little squash on landing sells the weight of the treat.
	tween.tween_property(view, "scale", LAND_SQUASH_SCALE, LAND_SQUASH_TIME).set_delay(fall_time)
	tween.tween_property(view, "scale", Vector2.ONE, LAND_SQUASH_TIME).set_delay(fall_time + LAND_SQUASH_TIME)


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
