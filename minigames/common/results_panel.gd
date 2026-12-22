## Shared end-of-round results screen for every mini-game.
##
## Dims the game and shows the score, the star rating and the rewards
## earned, with a single big Continue button. Built in code so any mini-game
## gets it for free via [MinigameBase]; no scene setup needed.
class_name MinigameResultsPanel
extends Control

## The player pressed Continue.
signal continue_pressed

## Size of the side stars; the middle one is bigger and sits higher.
const STAR_POINTS: float = 60.0
const MIDDLE_STAR_POINTS: float = 82.0
const PANEL_WIDTH: float = 330.0

var _title_holder: MarginContainer
var _score_label: Label
var _stars_row: HBoxContainer
var _rewards_row: HBoxContainer
var _continue_button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	hide()


## Fills the panel from [param result] and shows it.
## [param title] is the mini-game's display name.
func show_result(result: MinigameResult, title: String) -> void:
	_replace_children(_title_holder, [UiKit.title_plate(title)])
	_score_label.text = Hud.format_amount(result.score)
	_show_stars(result.stars)
	_show_rewards(result.rewards)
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
	backdrop.color = UiStyle.colour("dim")
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"DialogPanel"
	panel.custom_minimum_size.x = PANEL_WIDTH
	centre.add_child(panel)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	_title_holder = MarginContainer.new()
	rows.add_child(_title_holder)
	_stars_row = HBoxContainer.new()
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.add_theme_constant_override(&"separation", 0)
	rows.add_child(_stars_row)
	var score_box: VBoxContainer = VBoxContainer.new()
	score_box.add_theme_constant_override(&"separation", -4)
	rows.add_child(score_box)
	var caption: Label = UiKit.label("Score", &"Overline")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(caption)
	_score_label = UiKit.label("", &"Number")
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override(&"font_size", UiStyle.text_size("big_number"))
	score_box.add_child(_score_label)
	_rewards_row = HBoxContainer.new()
	rows.add_child(_rewards_row)
	_continue_button = Button.new()
	_continue_button.theme_type_variation = &"AccentButton"
	_continue_button.text = "Continue"
	_continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	rows.add_child(_continue_button)


## Three stars, the middle one larger, like a medal rosette.
func _show_stars(stars: int) -> void:
	var made: Array[Node] = []
	for star_number: int in range(1, MinigameResult.MAX_STARS + 1):
		var points: float = MIDDLE_STAR_POINTS if star_number == 2 else STAR_POINTS
		var star: TextureRect = UiIcons.create_rect("star" if star_number <= stars else "star_off", points)
		if star_number != 2:
			star.size_flags_vertical = Control.SIZE_SHRINK_END
		made.append(star)
	_replace_children(_stars_row, made)


## One tile per reward: icon over amount.
func _show_rewards(rewards: Dictionary) -> void:
	var made: Array[Node] = []
	for key: Variant in rewards:
		var tile: PanelContainer = PanelContainer.new()
		tile.theme_type_variation = &"InsetPanel"
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column: VBoxContainer = VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 0)
		tile.add_child(column)
		column.add_child(UiIcons.create_rect("sparkle" if String(key) == GameData.XP_KEY else String(key), 30))
		var amount: Label = UiKit.label("+%d" % int(rewards[key]), &"Number")
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(amount)
		var caption: Label = UiKit.label(_reward_display_name(String(key)), &"Caption")
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(caption)
		made.append(tile)
	_replace_children(_rewards_row, made)


func _replace_children(parent: Node, children: Array[Node]) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	for child: Node in children:
		parent.add_child(child)


static func _reward_display_name(key: String) -> String:
	if key == GameData.XP_KEY:
		return "City XP"
	return String(GameData.get_resource_definition(key).get("name", key.capitalize()))
