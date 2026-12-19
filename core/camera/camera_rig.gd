## Orbiting city camera with mouse, keyboard and touch controls.
##
## The rig node itself is the point on the ground the camera looks at; the
## Camera3D child orbits around it. Controls:
## - Touch: one-finger drag pans, two-finger pinch zooms, two-finger twist rotates.
## - Mouse: left-drag pans (via the project's "emulate touch from mouse"
##   setting, so mouse and touch share one code path), wheel zooms,
##   right- or middle-drag rotates and tilts.
## - Keyboard: WASD / arrow keys pan, Q/E rotate, +/- zoom.
## A short press-and-release without movement emits [signal tapped], which
## the city uses to select cells and buildings.
##
## Uses _unhandled_input, so presses on UI (HUD buttons) never move the camera.
class_name CameraRig
extends Node3D

## A quick tap/click on the world (not a drag). [param screen_position] is in
## viewport pixels; use [method screen_to_ground] to find the world point.
signal tapped(screen_position: Vector2)

## Closest the camera may get to the focus point.
@export var min_distance: float = 8.0

## Furthest the camera may get from the focus point.
@export var max_distance: float = 70.0

## Starting distance from the focus point.
@export var start_distance: float = 24.0

## Lowest and highest camera tilt in degrees above the ground.
@export_range(10.0, 89.0) var min_pitch_degrees: float = 30.0
@export_range(10.0, 89.0) var max_pitch_degrees: float = 75.0

## Starting tilt in degrees above the ground.
@export_range(10.0, 89.0) var start_pitch_degrees: float = 50.0

## Starting rotation around the vertical axis in degrees.
@export var start_yaw_degrees: float = 45.0

## Half-size of the area the focus point may move in (x/z, world units),
## centred on the world origin. Keeps the player from losing the city.
@export var pan_limit: Vector2 = Vector2(40.0, 40.0)

## When false the rig ignores all input (e.g. while dragging a building).
@export var input_enabled: bool = true

## Higher = snappier camera; lower = floatier.
const SMOOTHING: float = 14.0

## Zoom multiplier per mouse-wheel notch / key press.
const ZOOM_STEP: float = 1.12

## Degrees of rotation per pixel of mouse drag.
const MOUSE_ROTATE_DEGREES_PER_PIXEL: float = 0.3

## Keyboard pan speed as a fraction of the current distance per second
## (so panning feels the same at every zoom level).
const KEYBOARD_PAN_SPEED: float = 1.2

## Keyboard rotation speed in degrees per second.
const KEYBOARD_ROTATE_DEGREES_PER_SECOND: float = 90.0

## Pointer movement (pixels) above which a press counts as a drag, not a tap.
const TAP_MAX_MOVEMENT: float = 12.0

## Maximum press duration (ms) that still counts as a tap.
const TAP_MAX_MILLISECONDS: int = 400

## Keyboard bindings (physical keys, so they work on any layout).
const PAN_LEFT_KEYS: Array[Key] = [KEY_A, KEY_LEFT]
const PAN_RIGHT_KEYS: Array[Key] = [KEY_D, KEY_RIGHT]
const PAN_FORWARD_KEYS: Array[Key] = [KEY_W, KEY_UP]
const PAN_BACK_KEYS: Array[Key] = [KEY_S, KEY_DOWN]
const ROTATE_LEFT_KEYS: Array[Key] = [KEY_Q]
const ROTATE_RIGHT_KEYS: Array[Key] = [KEY_E]
const ZOOM_IN_KEYS: Array[Key] = [KEY_EQUAL, KEY_KP_ADD]
const ZOOM_OUT_KEYS: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]

## The ground plane the camera pans over and taps resolve against.
const GROUND_PLANE: Plane = Plane(Vector3.UP, 0.0)

var _camera: Camera3D

# Target values; the visible camera eases towards them every frame.
var _target_focus: Vector3
var _target_distance: float
var _target_yaw: float
var _target_pitch: float

# Current (smoothed) values.
var _distance: float
var _yaw: float
var _pitch: float

## Active touch points: finger index -> screen position.
var _touches: Dictionary = {}

# Tap detection for the first finger of a gesture.
var _press_position: Vector2
var _press_time_ms: int
var _gesture_is_tap_candidate: bool = false


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	add_child(_camera)
	_camera.make_current()
	_target_focus = position
	_target_distance = clampf(start_distance, min_distance, max_distance)
	_target_yaw = deg_to_rad(start_yaw_degrees)
	_target_pitch = deg_to_rad(clampf(start_pitch_degrees, min_pitch_degrees, max_pitch_degrees))
	_distance = _target_distance
	_yaw = _target_yaw
	_pitch = _target_pitch
	_apply_transform()


func _process(delta: float) -> void:
	if input_enabled:
		_handle_keyboard(delta)
	var weight: float = 1.0 - exp(-SMOOTHING * delta)
	position = position.lerp(_target_focus, weight)
	_distance = lerpf(_distance, _target_distance, weight)
	_yaw = lerp_angle(_yaw, _target_yaw, weight)
	_pitch = lerpf(_pitch, _target_pitch, weight)
	_apply_transform()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventScreenTouch:
		_on_screen_touch(event)
	elif event is InputEventScreenDrag:
		_on_screen_drag(event)
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion:
		_on_mouse_motion(event)
	elif event is InputEventMagnifyGesture:
		# Trackpad pinch on laptops.
		_zoom_by(1.0 / event.factor)
	elif event is InputEventPanGesture:
		# Two-finger trackpad scroll zooms, like the mouse wheel.
		_zoom_by(pow(ZOOM_STEP, event.delta.y))


# --- Public API --------------------------------------------------------------

## The camera this rig drives.
func get_camera() -> Camera3D:
	return _camera


## Where a screen point hits the ground plane (y = 0), or Vector3.INF if the
## ray misses (only possible when looking at the sky).
func screen_to_ground(screen_position: Vector2) -> Vector3:
	var origin: Vector3 = _camera.project_ray_origin(screen_position)
	var direction: Vector3 = _camera.project_ray_normal(screen_position)
	var hit: Variant = GROUND_PLANE.intersects_ray(origin, direction)
	return hit if hit is Vector3 else Vector3.INF


## Moves the focus point to [param world_position] (clamped to the pan limit).
## With [param instant] the camera jumps instead of gliding.
func focus_on(world_position: Vector3, instant: bool = false) -> void:
	_target_focus = _clamp_to_pan_limit(Vector3(world_position.x, 0.0, world_position.z))
	if instant:
		position = _target_focus
		_apply_transform()


# --- Touch (and left mouse, via touch emulation) ----------------------------

func _on_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_press_position = event.position
			_press_time_ms = Time.get_ticks_msec()
			_gesture_is_tap_candidate = true
		else:
			_gesture_is_tap_candidate = false
		return
	_touches.erase(event.index)
	if _touches.is_empty() and _gesture_is_tap_candidate:
		_gesture_is_tap_candidate = false
		var quick: bool = Time.get_ticks_msec() - _press_time_ms <= TAP_MAX_MILLISECONDS
		if quick and event.position.distance_to(_press_position) <= TAP_MAX_MOVEMENT:
			tapped.emit(event.position)


func _on_screen_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		# A drag whose press we never saw (it started on UI) - ignore it.
		return
	var previous: Vector2 = _touches[event.index]
	if event.position.distance_to(_press_position) > TAP_MAX_MOVEMENT:
		_gesture_is_tap_candidate = false
	if _touches.size() >= 2:
		_handle_two_finger_drag(event.index, previous, event.position)
	else:
		_pan_screen(previous, event.position)
	_touches[event.index] = event.position


## Pinch zoom, twist rotate and midpoint pan from one finger of a two-finger gesture.
func _handle_two_finger_drag(moving_index: int, previous: Vector2, current: Vector2) -> void:
	var other_position: Vector2 = _other_touch_position(moving_index)
	var old_span: Vector2 = previous - other_position
	var new_span: Vector2 = current - other_position
	if new_span.length() > 0.0 and old_span.length() > 0.0:
		_zoom_by(old_span.length() / new_span.length())
		_target_yaw += new_span.angle_to(old_span)
	# The midpoint moves by half of this finger's movement.
	var old_mid: Vector2 = (previous + other_position) / 2.0
	var new_mid: Vector2 = (current + other_position) / 2.0
	_pan_screen(old_mid, new_mid)


func _other_touch_position(moving_index: int) -> Vector2:
	for index: Variant in _touches:
		if index != moving_index:
			return _touches[index]
	return _touches[moving_index]


# --- Mouse (wheel and right/middle drag only) -------------------------------

func _on_mouse_button(event: InputEventMouseButton) -> void:
	if not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.0 / ZOOM_STEP)
		MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(ZOOM_STEP)


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	var rotating: bool = (event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)) != 0
	if not rotating:
		return
	_target_yaw -= deg_to_rad(event.relative.x * MOUSE_ROTATE_DEGREES_PER_PIXEL)
	_target_pitch = clampf(
		_target_pitch + deg_to_rad(event.relative.y * MOUSE_ROTATE_DEGREES_PER_PIXEL),
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees))


# --- Keyboard ----------------------------------------------------------------

func _handle_keyboard(delta: float) -> void:
	var pan_input: Vector2 = Vector2(
		_axis(PAN_LEFT_KEYS, PAN_RIGHT_KEYS),
		_axis(PAN_FORWARD_KEYS, PAN_BACK_KEYS))
	if pan_input != Vector2.ZERO:
		var step: Vector2 = pan_input.normalized() * KEYBOARD_PAN_SPEED * _target_distance * delta
		var world_step: Vector3 = Vector3(step.x, 0.0, step.y).rotated(Vector3.UP, _target_yaw)
		_target_focus = _clamp_to_pan_limit(_target_focus + world_step)
	var rotate_input: float = _axis(ROTATE_LEFT_KEYS, ROTATE_RIGHT_KEYS)
	_target_yaw += deg_to_rad(rotate_input * KEYBOARD_ROTATE_DEGREES_PER_SECOND * delta)


func _unhandled_key_input(event: InputEvent) -> void:
	if not input_enabled or not (event is InputEventKey) or not event.pressed:
		return
	var key: Key = (event as InputEventKey).physical_keycode
	if key in ZOOM_IN_KEYS:
		_zoom_by(1.0 / ZOOM_STEP)
	elif key in ZOOM_OUT_KEYS:
		_zoom_by(ZOOM_STEP)


## -1, 0 or +1 depending on which of two key groups is held.
func _axis(negative_keys: Array[Key], positive_keys: Array[Key]) -> float:
	return float(_any_key_held(positive_keys)) - float(_any_key_held(negative_keys))


func _any_key_held(keys: Array[Key]) -> bool:
	for key: Key in keys:
		if Input.is_physical_key_pressed(key):
			return true
	return false


# --- Shared movement helpers -------------------------------------------------

## "Grab" pan: the ground point under the finger stays under the finger.
func _pan_screen(from_screen: Vector2, to_screen: Vector2) -> void:
	var from_world: Vector3 = screen_to_ground(from_screen)
	var to_world: Vector3 = screen_to_ground(to_screen)
	if from_world == Vector3.INF or to_world == Vector3.INF:
		return
	_target_focus = _clamp_to_pan_limit(_target_focus + (from_world - to_world))


func _zoom_by(factor: float) -> void:
	_target_distance = clampf(_target_distance * factor, min_distance, max_distance)


func _clamp_to_pan_limit(point: Vector3) -> Vector3:
	return Vector3(
		clampf(point.x, -pan_limit.x, pan_limit.x),
		0.0,
		clampf(point.z, -pan_limit.y, pan_limit.y))


func _apply_transform() -> void:
	var offset: Vector3 = Vector3(0.0, sin(_pitch), cos(_pitch)) * _distance
	_camera.position = offset.rotated(Vector3.UP, _yaw)
	_camera.look_at(global_position, Vector3.UP)
