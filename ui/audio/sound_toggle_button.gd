## The speaker button: shows at a glance whether sound is on and switches
## all sound off / on (AudioManager.set_muted; the volume sliders keep
## their values). Sits on the main menu and next to the HUD's Menu button.
## Its own tap plays no sound (it would be odd when switching sound off).
class_name SoundToggleButton
extends Button

## Square size: at least the 48 px touch target.
const BUTTON_SIZE: Vector2 = Vector2(56, 56)
## Glyph size as a share of the button's smaller side.
const ICON_SHARE: float = 0.62
const TOOLTIP_ON: String = "Sound is on - tap to mute"
const TOOLTIP_OFF: String = "Sound is off - tap to turn it on"


func _ready() -> void:
	custom_minimum_size = BUTTON_SIZE
	focus_mode = Control.FOCUS_NONE
	set_meta(&"sfx", "")
	pressed.connect(_on_pressed)
	AudioManager.muted_changed.connect(_on_muted_changed)
	_refresh()


func _draw() -> void:
	var colour: Color = get_theme_color(&"font_color")
	SpeakerIcon.draw(self, size * 0.5, minf(size.x, size.y) * ICON_SHARE, colour, not AudioManager.is_muted())


func _on_pressed() -> void:
	AudioManager.set_muted(not AudioManager.is_muted())
	# Turning sound on is itself a tap, so this is also a chance to resume
	# a browser audio context that is still locked.
	WebAudio.try_unlock()
	if not AudioManager.is_muted():
		AudioManager.play(AudioManager.ID_TAP)


func _on_muted_changed(_muted: bool) -> void:
	_refresh()


func _refresh() -> void:
	tooltip_text = TOOLTIP_OFF if AudioManager.is_muted() else TOOLTIP_ON
	queue_redraw()
