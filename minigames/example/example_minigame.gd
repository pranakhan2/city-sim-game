## "Tap Rush" - a tiny template mini-game showing how to use MinigameBase.
##
## Tap the big button as often as you can in ten seconds. It is NOT
## registered in data/minigames.json (so it pays the default reward profile);
## copy this folder as a starting point for a real mini-game. The city's
## debug panel opens it through SceneRouter to exercise the full loop.
extends MinigameBase

## Scores for 1, 2 and 3 stars.
const STAR_THRESHOLDS: Array[int] = [0, 300, 500]

## Size of the tap target (points).
const TAP_BUTTON_SIZE: Vector2 = Vector2(180.0, 180.0)

## Warm paper colour behind the game.
const BACKGROUND_COLOUR: Color = Color(0.93, 0.89, 0.8)

var _rules: TapRushRules = TapRushRules.new()
var _readout: Label
var _tap_button: Button


func _ready() -> void:
	_build_ui()


func _process(delta: float) -> void:
	if not is_round_active:
		return
	_rules.advance(delta)
	_update_readout()
	if _rules.is_over():
		finish(_rules.score)


func _start_game() -> void:
	_rules.reset()
	_tap_button.disabled = false
	_update_readout()


func _stop_game() -> void:
	_tap_button.disabled = true


func get_star_thresholds() -> Array[int]:
	return STAR_THRESHOLDS


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND_COLOUR
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var column: VBoxContainer = UiKit.column()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(column)

	_readout = UiKit.centred("", &"HeaderMedium")
	column.add_child(_readout)

	_tap_button = UiKit.button("TAP!", &"PlayButton")
	_tap_button.custom_minimum_size = UiStyle.size(TAP_BUTTON_SIZE)
	_tap_button.pressed.connect(_on_tap)
	column.add_child(_tap_button)


func _on_tap() -> void:
	_rules.register_tap()
	_update_readout()


func _update_readout() -> void:
	_readout.text = "Time %.1f   Score %d" % [_rules.time_left, _rules.score]
