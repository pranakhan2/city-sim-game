## Shared end-of-round results screen for every mini-game.
##
## Dims the game and shows the score, the star rating and the rewards
## earned, with a single big Continue button. Built in code so any mini-game
## gets it for free via [MinigameBase]; no scene setup needed.
class_name MinigameResultsPanel
extends Control

## The player pressed Continue.
signal continue_pressed

## Colour of a star that was earned.
const STAR_EARNED_COLOUR: Color = Color(1.0, 0.78, 0.2)

## Colour of a star that was not earned.
const STAR_MISSING_COLOUR: Color = Color(0.45, 0.45, 0.5)

## Darkening drawn behind the panel.
const BACKDROP_COLOUR: Color = Color(0, 0, 0, 0.55)

## Font size of the star row.
const STAR_FONT_SIZE: int = 72

## Font size of the score line.
const SCORE_FONT_SIZE: int = 44

## Minimum panel width so it reads well on phones and desktops alike.
const PANEL_MIN_WIDTH: float = 460.0

## Vertical gap between rows.
const ROW_SPACING: int = 18

## Character used for each star.
const STAR_GLYPH: String = "★"

var _title_label: Label
var _score_label: Label
var _stars_label: RichTextLabel
var _rewards_label: Label
var _continue_button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	hide()


## Fills the panel from [param result] and shows it.
## [param title] is the mini-game's display name.
func show_result(result: MinigameResult, title: String) -> void:
	_title_label.text = title
	_score_label.text = "Score: %d" % result.score
	_stars_label.text = _stars_bbcode(result.stars)
	_rewards_label.text = format_rewards(result.rewards)
	show()
	_continue_button.grab_focus()


## Human-readable list of a reward dictionary, one line per entry,
## e.g. "+60 Coins". Public so other screens can reuse the wording.
static func format_rewards(rewards: Dictionary) -> String:
	if rewards.is_empty():
		return "No rewards this time"
	var lines: PackedStringArray = []
	for key: Variant in rewards:
		lines.append("+%d %s" % [int(rewards[key]), _reward_display_name(String(key))])
	return "\n".join(lines)


func _build() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = BACKDROP_COLOUR
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_MIN_WIDTH
	centre.add_child(panel)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_SPACING)
	panel.add_child(rows)

	_title_label = _make_centred_label(rows)
	_title_label.theme_type_variation = &"HeaderLarge"

	_stars_label = RichTextLabel.new()
	_stars_label.bbcode_enabled = true
	_stars_label.fit_content = true
	_stars_label.scroll_active = false
	_stars_label.add_theme_font_size_override("normal_font_size", STAR_FONT_SIZE)
	rows.add_child(_stars_label)

	_score_label = _make_centred_label(rows)
	_score_label.add_theme_font_size_override("font_size", SCORE_FONT_SIZE)

	_rewards_label = _make_centred_label(rows)

	_continue_button = Button.new()
	_continue_button.text = "Continue"
	_continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	rows.add_child(_continue_button)


func _make_centred_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _stars_bbcode(stars: int) -> String:
	var text: String = "[center]"
	for star_number: int in range(1, MinigameResult.MAX_STARS + 1):
		var colour: Color = STAR_EARNED_COLOUR if star_number <= stars else STAR_MISSING_COLOUR
		text += "[color=#%s]%s[/color]" % [colour.to_html(false), STAR_GLYPH]
	return text + "[/center]"


static func _reward_display_name(key: String) -> String:
	if key == GameData.XP_KEY:
		return "City XP"
	return String(GameData.get_resource_definition(key).get("name", key.capitalize()))
