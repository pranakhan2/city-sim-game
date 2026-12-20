## Debug panel tab "Time": game speed (pause, 1x-20x) and frame stepping.
##
## Speed is Engine.time_scale: process delta, timers, tweens and physics
## scale with it; sounds keep their normal pitch (Godot does not resample
## audio for time_scale), music crossfades and mini-game countdown ticks
## just happen sooner. The debug panel itself ignores the scale.
class_name DebugTimeSection
extends RefCounted

const TITLE: String = "Time"
const ORDER: int = 20

const SPEED_TEXT: String = "Game speed: %s"
const PAUSED_TEXT: String = "paused"
const SPEED_LABEL: String = "%sx"
const PAUSE_BUTTON: String = "Pause"
const STEP_TEXT: String = "Step one frame (while paused)"
const NOTE_TEXT: String = "Speed uses Engine.time_scale: game logic, timers and animations scale; sounds keep their pitch. While paused, scene fades still run so navigation never gets stuck."


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)


static func _build(container: VBoxContainer) -> void:
	DebugPanel.add_live_label(container, func() -> String:
		var speed: float = DebugMode.get_game_speed()
		return SPEED_TEXT % (PAUSED_TEXT if speed == 0.0 else SPEED_LABEL % _format(speed)))
	var buttons: Array = []
	for speed: float in DebugMode.SPEEDS:
		var text: String = PAUSE_BUTTON if speed == 0.0 else SPEED_LABEL % _format(speed)
		buttons.append([text, DebugMode.set_game_speed.bind(speed)])
	container.add_child(DebugPanel.make_button_row(buttons))
	container.add_child(DebugPanel.make_button(STEP_TEXT, DebugMode.step_frame))
	var note: Label = DebugPanel.make_label(NOTE_TEXT)
	note.modulate.a = 0.7
	container.add_child(note)


static func _format(speed: float) -> String:
	return str(roundi(speed)) if is_equal_approx(speed, roundf(speed)) else str(speed)
