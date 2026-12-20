## Gives a button a little life: it grows slightly while hovered or focused
## (keyboard / gamepad) and squashes when pressed. Static helper:
## [code]ButtonJuice.attach(my_button)[/code].
##
## Only the button's [member Control.scale] changes (about its centre), so
## containers keep laying it out normally and the hit area never moves.
## Sounds are not handled here: AudioManager already plays a tap for every button.
class_name ButtonJuice
extends RefCounted

## Scale while hovered / focused, while held down, and resting.
const HOVER_SCALE: float = 1.04
const PRESSED_SCALE: float = 0.96
const REST_SCALE: float = 1.0
## Seconds each scale change takes.
const SECONDS: float = 0.12

## Metadata key holding the running tween, so a new change replaces it.
const TWEEN_META: StringName = &"_juice_tween"


## Adds the hover / focus / press scale animation to [param button].
static func attach(button: BaseButton) -> void:
	button.resized.connect(_centre_pivot.bind(button))
	_centre_pivot(button)
	button.mouse_entered.connect(_animate.bind(button, HOVER_SCALE))
	button.focus_entered.connect(_animate.bind(button, HOVER_SCALE))
	button.mouse_exited.connect(_settle.bind(button))
	button.focus_exited.connect(_settle.bind(button))
	button.button_down.connect(_animate.bind(button, PRESSED_SCALE))
	button.button_up.connect(_settle.bind(button))


static func _centre_pivot(button: BaseButton) -> void:
	button.pivot_offset = button.size / 2.0


## Back to the resting size: a little larger while still hovered or focused.
static func _settle(button: BaseButton) -> void:
	var lifted: bool = not button.disabled and (button.is_hovered() or button.has_focus())
	_animate(button, HOVER_SCALE if lifted else REST_SCALE)


static func _animate(button: BaseButton, target: float) -> void:
	if not button.is_inside_tree():
		return
	if button.has_meta(TWEEN_META):
		var previous: Tween = button.get_meta(TWEEN_META) as Tween
		if previous != null and previous.is_valid():
			previous.kill()
	var tween: Tween = button.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2.ONE * target, SECONDS)
	button.set_meta(TWEEN_META, tween)
