## Smoke tests for Café Match pointer input (Match3BoardView + MinigamePointer).
##
## Events go through [method Input.parse_input_event], i.e. the same path as
## real devices: a mouse press also creates an emulated touch (project
## setting) and a touch also creates an emulated mouse event, so these tests
## also check that each gesture produces exactly one swap request.
extends TestCase

## Fixed seed so the board is the same every run.
const SEED: int = 4242

## Where the board view sits on screen, and its size (screen pixels).
const VIEW_POSITION: Vector2 = Vector2(80.0, 60.0)
const VIEW_SIZE: Vector2 = Vector2(560.0, 560.0)

## Pixels per motion event: real mice and fingers report tiny steps.
const STEP_PIXELS: float = 2.0

## Finger index used for touch gestures.
const FINGER: int = 0

var _view: Match3BoardView
var _swaps: Array[Array] = []


## Puts a fresh board on screen and waits for its drop-in to land
## (before_each cannot await, so every test starts with this).
func _make_board() -> void:
	_swaps.clear()
	_view = Match3BoardView.new()
	_view.position = VIEW_POSITION
	_view.size = VIEW_SIZE
	_view.swap_requested.connect(func(from: Vector2i, to: Vector2i) -> void: _swaps.append([from, to]))
	(Engine.get_main_loop() as SceneTree).root.add_child(_view)
	var board: Match3Board = Match3Board.new(8, 8, 6, SEED)
	board.generate()
	await _view.build_from_board(board)


func after_each() -> void:
	if _view != null:
		_view.queue_free()


func test_mouse_drag_swaps_before_release() -> void:
	await _make_board()
	var start: Vector2 = _screen(Vector2i(3, 3))
	_mouse_button(start, true)
	_mouse_path(start, start + Vector2(_cell_pixels() * 0.5, 0.0))
	assert_eq(_swaps, [[Vector2i(3, 3), Vector2i(4, 3)]], "swap fires mid-drag, once")
	_mouse_button(start + Vector2(_cell_pixels() * 0.5, 0.0), false)
	assert_eq(_swaps.size(), 1, "release adds nothing")


func test_touch_drag_swaps_once() -> void:
	await _make_board()
	var start: Vector2 = _screen(Vector2i(2, 5))
	var finish: Vector2 = start + Vector2(_cell_pixels() * 0.1, -_cell_pixels() * 0.6)  # mostly up
	_touch(start, true)
	var steps: int = ceili(start.distance_to(finish) / STEP_PIXELS)
	for step: int in range(1, steps + 1):
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = FINGER
		drag.position = start.lerp(finish, float(step) / float(steps))
		_send(drag)
	_touch(finish, false)
	assert_eq(_swaps, [[Vector2i(2, 5), Vector2i(2, 4)]], "one swap, dominant axis")


func test_quick_flick_swaps_on_release() -> void:
	await _make_board()
	var start: Vector2 = _screen(Vector2i(4, 4))
	_mouse_button(start, true)
	_mouse_button(start + Vector2(0.0, _cell_pixels() * 0.25), false)  # no motion seen
	assert_eq(_swaps, [[Vector2i(4, 4), Vector2i(4, 5)]], "flick")


func test_drag_off_board_edge_does_nothing() -> void:
	await _make_board()
	var start: Vector2 = _screen(Vector2i(0, 2))
	_mouse_button(start, true)
	var outside: Vector2 = start - Vector2(_cell_pixels() * 1.5, 0.0)
	_mouse_path(start, outside)
	_mouse_button(outside, false)
	assert_true(_swaps.is_empty(), "no neighbour to the left of column 0")


func test_tap_tap_and_drag_from_selected_piece() -> void:
	await _make_board()
	_tap(_screen(Vector2i(1, 1)))
	_tap(_screen(Vector2i(1, 1)) + Vector2(1.0, 1.0))  # finger jitter still taps
	assert_true(_swaps.is_empty(), "tapping the selected treat deselects it")
	_tap(_screen(Vector2i(1, 1)))
	_tap(_screen(Vector2i(2, 1)))
	assert_eq(_swaps, [[Vector2i(1, 1), Vector2i(2, 1)]], "tap-tap swap")
	_swaps.clear()
	_tap(_screen(Vector2i(5, 5)))
	var start: Vector2 = _screen(Vector2i(5, 5))
	_mouse_button(start, true)
	_mouse_path(start, start + Vector2(-_cell_pixels() * 0.5, 0.0))
	_mouse_button(start + Vector2(-_cell_pixels() * 0.5, 0.0), false)
	assert_eq(_swaps, [[Vector2i(5, 5), Vector2i(4, 5)]], "drag starting on the selected treat")


# --- Helpers ---------------------------------------------------------------------

func _cell_pixels() -> float:
	return _screen(Vector2i(1, 0)).x - _screen(Vector2i(0, 0)).x


func _screen(cell: Vector2i) -> Vector2:
	var to_screen: Transform2D = _view.get_viewport().get_final_transform() * _view.get_global_transform_with_canvas()
	return to_screen * _view.cell_to_local(cell)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = pressed
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	button.position = at
	button.global_position = at
	_send(button)


## Moves the held mouse from [param from] to [param to] in tiny steps.
func _mouse_path(from: Vector2, to: Vector2) -> void:
	var steps: int = maxi(1, ceili(from.distance_to(to) / STEP_PIXELS))
	var previous: Vector2 = from
	for step: int in range(1, steps + 1):
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = from.lerp(to, float(step) / float(steps))
		motion.global_position = motion.position
		motion.relative = motion.position - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		previous = motion.position
		_send(motion)


func _touch(at: Vector2, pressed: bool) -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = FINGER
	touch.pressed = pressed
	touch.position = at
	_send(touch)


func _tap(at: Vector2) -> void:
	_mouse_button(at, true)
	_mouse_button(at, false)
