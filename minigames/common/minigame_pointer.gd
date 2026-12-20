## Turns the raw GUI events a mini-game board receives into one clean
## press / move / release stream for a single finger or mouse.
##
## Why this exists: every pointer gesture reaches a Control several times.
## - A touch arrives as a real [InputEventScreenTouch] / [InputEventScreenDrag]
##   AND as an emulated mouse copy (Input "emulate mouse from touch").
## - A mouse click arrives as a real mouse event AND as an emulated touch
##   copy (this project turns on "emulate touch from mouse").
## - In the web export Godot reads mouse motion from the browser's
##   [code]pointermove[/code], which also fires for fingers - so on a phone a
##   drag also produces "real" (non-emulated) mouse motion at the finger.
## - Some browsers send compatibility mouse events shortly after a tap.
##
## The rule used here: only real (non-emulated) events count, and once a
## gesture has started, only events from the pointer that started it count.
## A touch gesture follows its own finger's ScreenDrag events (ignoring the
## pointermove copies and any second finger); a mouse gesture follows mouse
## motion. Emulated copies carry [constant InputEvent.DEVICE_ID_EMULATION],
## which is how they are told apart - so this works whatever the project's
## emulation settings are. Feed every event from [method Control._gui_input]
## to [method read] and act on the returned [enum Phase]; positions are in
## the Control's local space, like the events themselves.
class_name MinigamePointer
extends RefCounted

## What a fed event meant for the current gesture.
enum Phase {
	NONE,  ## Not relevant (an emulated copy, another finger, a hover...).
	PRESS,  ## A gesture started at [member position].
	MOVE,  ## The gesture's pointer moved to [member position].
	RELEASE,  ## The gesture ended normally at [member position].
	CANCEL,  ## The system cancelled the gesture; do not treat it as a tap.
}

## Pointer id used for the mouse (touch ids are finger indices, >= 0).
const MOUSE_POINTER: int = -1

## Pointer id meaning "no gesture in progress".
const NO_POINTER: int = -2

## Real mouse presses this soon after a touch are ignored: they are the
## browser's compatibility copy of that touch, not a second gesture.
const TOUCH_MOUSE_GUARD_MSEC: int = 700

## Local position of the latest PRESS / MOVE / RELEASE.
var position: Vector2 = Vector2.ZERO

var _active_pointer: int = NO_POINTER
var _last_touch_msec: int = -TOUCH_MOUSE_GUARD_MSEC


## True between a PRESS and its RELEASE / CANCEL.
func is_active() -> bool:
	return _active_pointer != NO_POINTER


## Forgets the current gesture (e.g. the game paused or the board reset);
## the rest of that gesture's events are then ignored.
func cancel() -> void:
	_active_pointer = NO_POINTER


## Classifies [param event]; see [enum Phase]. Updates [member position].
func read(event: InputEvent) -> Phase:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return Phase.NONE
	if event is InputEventScreenTouch:
		return _read_touch(event as InputEventScreenTouch)
	if event is InputEventScreenDrag:
		return _read_drag(event as InputEventScreenDrag)
	if event is InputEventMouseButton:
		return _read_mouse_button(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		return _read_mouse_motion(event as InputEventMouseMotion)
	return Phase.NONE


## True for the kinds of events [method read] looks at, so the caller can
## accept them (stop them reaching parent Controls) even when ignored.
static func is_pointer_event(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton or event is InputEventMouseMotion


func _read_touch(touch: InputEventScreenTouch) -> Phase:
	_last_touch_msec = Time.get_ticks_msec()
	if touch.pressed:
		# A second finger while one is down is ignored; the same finger id
		# pressing again means we missed its release, so start afresh.
		if is_active() and _active_pointer != touch.index:
			return Phase.NONE
		_active_pointer = touch.index
		position = touch.position
		return Phase.PRESS
	if _active_pointer != touch.index:
		return Phase.NONE
	_active_pointer = NO_POINTER
	position = touch.position
	return Phase.CANCEL if touch.canceled else Phase.RELEASE


func _read_drag(drag: InputEventScreenDrag) -> Phase:
	_last_touch_msec = Time.get_ticks_msec()
	if _active_pointer != drag.index:
		return Phase.NONE
	position = drag.position
	return Phase.MOVE


func _read_mouse_button(button: InputEventMouseButton) -> Phase:
	if button.button_index != MOUSE_BUTTON_LEFT:
		return Phase.NONE
	if button.pressed:
		var touched_recently: bool = Time.get_ticks_msec() - _last_touch_msec < TOUCH_MOUSE_GUARD_MSEC
		if touched_recently or (is_active() and _active_pointer != MOUSE_POINTER):
			return Phase.NONE
		_active_pointer = MOUSE_POINTER
		position = button.position
		return Phase.PRESS
	if _active_pointer != MOUSE_POINTER:
		return Phase.NONE
	_active_pointer = NO_POINTER
	position = button.position
	return Phase.RELEASE


func _read_mouse_motion(motion: InputEventMouseMotion) -> Phase:
	if _active_pointer != MOUSE_POINTER:
		return Phase.NONE  # hover, or a finger's pointermove copy on the web
	position = motion.position
	if motion.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
		# The button was let go where we could not see it (outside the
		# browser window / iframe): end the gesture here.
		_active_pointer = NO_POINTER
		return Phase.RELEASE
	return Phase.MOVE
