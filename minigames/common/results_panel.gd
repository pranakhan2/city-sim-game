## Shared end-of-round results screen for every mini-game.
##
## A [PaperDialog] with the score, the star rating and the rewards
## earned as tiles, with a single big Continue button. Built in code so any mini-game
## gets it for free via [MinigameBase]; no scene setup needed.
class_name MinigameResultsPanel
extends Control

## The player pressed Continue.
signal continue_pressed

## Points: panel width, the side stars and the bigger middle one, reward
## icons, and how close things in one group sit.
const PANEL_WIDTH: float = 300.0
const STAR_SIZE: float = 58.0
const MIDDLE_STAR_SIZE: float = 80.0
const REWARD_ICON_SIZE: float = 28.0
const GROUP_GAP: float = -4.0
const TILE_PADDING: Vector2 = Vector2(5.0, 6.0)
## Stars pop in one after another.
const STAR_POP_SECONDS: float = 0.35
const STAR_POP_STAGGER: float = 0.15

const XP_ICON: String = "sparkle"
const NO_REWARDS_TEXT: String = "No rewards this time"

var _dialog: PaperDialog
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
	_dialog.set_title(title)
	_score_label.text = Hud.format_amount(result.score)
	_show_stars(result.stars)
	_show_rewards(result.rewards)
	show()
	UiKit.focus(_continue_button)


## Human-readable list of a reward dictionary, one line per entry,
## e.g. "+60 Coins". Public so other screens can reuse the wording.
static func format_rewards(rewards: Dictionary) -> String:
	if rewards.is_empty():
		return NO_REWARDS_TEXT
	var lines: PackedStringArray = []
	for key: Variant in rewards:
		lines.append("+%d %s" % [int(rewards[key]), _reward_display_name(String(key))])
	return "\n".join(lines)


func _build() -> void:
	_dialog = PaperDialog.new("", PANEL_WIDTH)
	add_child(_dialog)
	_stars_row = UiKit.row(0.0)
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dialog.body.add_child(_stars_row)
	var score_box: VBoxContainer = UiKit.column(GROUP_GAP)
	_dialog.body.add_child(score_box)
	score_box.add_child(UiKit.centred("Score", &"Overline"))
	_score_label = UiKit.centred("", &"BigNumber")
	score_box.add_child(_score_label)
	_rewards_row = UiKit.row(UiStyle.TIGHT_GAP)
	_dialog.body.add_child(_rewards_row)
	_continue_button = UiKit.button("Continue", &"AccentButton")
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	_dialog.footer.add_child(_continue_button)


## Three stars, the middle one larger and higher; earned ones pop in.
func _show_stars(earned: int) -> void:
	UiKit.clear(_stars_row)
	for number: int in range(1, MinigameResult.MAX_STARS + 1):
		var points: float = MIDDLE_STAR_SIZE if number == 2 else STAR_SIZE
		var star: TextureRect = UiIcons.create_rect("star" if number <= earned else "star_off", points)
		star.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if number == 2 else Control.SIZE_SHRINK_END
		_stars_row.add_child(star)
		if number <= earned:
			star.pivot_offset = star.custom_minimum_size / 2.0
			star.scale = Vector2.ZERO
			star.create_tween().tween_property(star, ^"scale", Vector2.ONE, STAR_POP_SECONDS) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(number * STAR_POP_STAGGER)


## One tile per reward: icon, amount, name.
func _show_rewards(rewards: Dictionary) -> void:
	UiKit.clear(_rewards_row)
	if rewards.is_empty():
		var nothing: Label = UiKit.centred(NO_REWARDS_TEXT, &"Caption")
		nothing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rewards_row.add_child(nothing)
	for key: Variant in rewards:
		var tile: PanelContainer = PanelContainer.new()
		var box: StyleBoxFlat = ThemeBuilder.flat(UiStyle.SURFACE_ALT, UiStyle.INSET_RADIUS)
		ThemeBuilder.set_padding(box, TILE_PADDING)
		tile.add_theme_stylebox_override(&"panel", box)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rewards_row.add_child(tile)
		var column: VBoxContainer = UiKit.column(0.0)
		tile.add_child(column)
		column.add_child(UiIcons.create_rect(XP_ICON if String(key) == GameData.XP_KEY else String(key), REWARD_ICON_SIZE))
		column.add_child(UiKit.centred("+%d" % int(rewards[key]), &"Number"))
		column.add_child(UiKit.centred(_reward_display_name(String(key)), &"Caption"))


static func _reward_display_name(key: String) -> String:
	if key == GameData.XP_KEY:
		return "City XP"
	return String(GameData.get_resource_definition(key).get("name", key.capitalize()))
