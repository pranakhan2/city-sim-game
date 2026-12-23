## Web only: a small "Tap to enable sound" chip at the bottom centre of the screen,
## shown when the player has already tapped but the browser still has not
## started audio (some browsers / in-app web views refuse the first tries).
## Tapping it is itself a fresh gesture: the page's audio helper resumes
## audio inside that very tap (see [WebAudio]), and the chip also asks
## again from game code. It hides itself as soon as audio runs, and never
## shows on desktop or mobile builds. Created by AudioManager.
class_name SoundUnlockChip
extends Button

const CHIP_TEXT: String = "Tap to enable sound"
## Seconds between checks of the browser's audio state.
const CHECK_SECONDS: float = 0.5
## Give the browser this long after the first tap before showing the chip.
const GRACE_SECONDS: float = 1.0
## Gap above the bottom edge, in points (bottom centre keeps the HUD readable).
const BOTTOM_MARGIN: float = 22.0

var _check_left: float = CHECK_SECONDS
var _not_running_for: float = 0.0


func _ready() -> void:
	text = CHIP_TEXT
	visible = false
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"PlayButton"
	icon = UiIcons.get_icon("mute")
	custom_minimum_size.y = UiStyle.touch()
	set_meta(&"sfx", "")
	pressed.connect(_on_pressed)
	resized.connect(_place)
	get_viewport().size_changed.connect(_place)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_place.call_deferred()


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	# Before the first tap, a locked browser is expected (nothing to fix yet).
	var stuck: bool = AudioManager.is_unlocked() and not WebAudio.is_running()
	_not_running_for = _not_running_for + CHECK_SECONDS if stuck else 0.0
	var show_chip: bool = _not_running_for >= GRACE_SECONDS
	if show_chip != visible:
		visible = show_chip
		_place()


func _place() -> void:
	reset_size()
	var screen: Vector2 = get_viewport_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	position = Vector2((screen.x - size.x) * 0.5,
		screen.y - float(insets.get("bottom", 0)) - UiStyle.px(BOTTOM_MARGIN) - size.y)


func _on_pressed() -> void:
	WebAudio.try_unlock()
	_not_running_for = 0.0
	visible = false
