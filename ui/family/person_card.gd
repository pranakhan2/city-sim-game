## Card shown when the player taps a neighbour (or picks one in the
## People panel): who they are, how close they are to the household
## member doing the socialising, what the next step is, and the
## interaction choices (Say hello, Chat, Gift, Hang out, Date, and the
## milestone button such as "Ask Sam on a date").
##
## Display only: [FamilyController] fills it with [method show_person] (a
## dictionary, see there) and reacts to its signals. Every button acts
## once per refresh: pressing one disables the row until the controller
## refreshes the card, so a double tap can never spend twice. Sits at the
## bottom like the member card (same layer; never shown together).
class_name PersonCard
extends CanvasLayer

## "Say hello" (walk over and meet) was pressed.
signal hello_pressed
## An interaction button was pressed ([param interaction_id] from data).
signal interaction_pressed(interaction_id: String)
## The milestone button ("Ask Sam on a date") was pressed.
signal step_pressed
## "With: Maya" was pressed (switch who in the household is socialising).
signal actor_pressed
## Follow / Stop following was pressed.
signal follow_pressed
## The card was closed.
signal closed

## Same layer as the member card and building info card.
const CARD_LAYER: int = 11

## Layout in points: widest the card gets, portrait, stage name column,
## relationship bar and the gap between lines.
const MAX_WIDTH: float = 560.0
const PORTRAIT_SIZE: float = 54.0
const BAR_WIDTH: float = 60.0
const LINE_GAP: float = 1.0

const CLOSE_TEXT: String = "Close"
const HELLO_TEXT: String = "Say hello"
const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"
const ACTOR_TOOLTIP: String = "Who is doing the talking - tap to switch"

var _sheet: BottomSheet
var _panel: PanelContainer
var _portrait: TextureRect
var _title: Label
var _subtitle: Label
var _trait: Label
var _actor_button: Button
var _stage: PanelContainer
var _hearts: HBoxContainer
var _bar: ProgressBar
var _hint: Label
var _missing: VBoxContainer
var _buttons: HFlowContainer
var _follow_button: Button


func _ready() -> void:
	layer = CARD_LAYER
	_build()
	hide()


## Shows (or refreshes) the card. [param data] keys:
## [codeblock]
## "title", "subtitle", "trait", "portrait": Texture2D, "closeness": hearts 0..5, "actor_text", "actor_switchable": bool,
## "stage_name", "progress": 0..1, "hint", "missing": PackedStringArray,
## "hello": bool, "hello_enabled": bool,
## "interactions": [{"id", "name", "icon", "cost": Dictionary, "enabled": bool, "note"}],
## "action": String ("" = none), "action_enabled": bool, "following": bool
## [/codeblock]
func show_person(data: Dictionary) -> void:
	_title.text = String(data.get("title", ""))
	_subtitle.text = String(data.get("subtitle", ""))
	_trait.text = String(data.get("trait", ""))
	_portrait.texture = data.get("portrait")
	_actor_button.text = String(data.get("actor_text", ""))
	# With one grown-up there is nobody to switch to.
	_actor_button.visible = bool(data.get("actor_switchable", false))
	var closeness: int = int(data.get("closeness", 0))
	UiKit.set_tag(_stage, String(data.get("stage_name", "")), UiStyle.HEART if closeness > 0 else UiStyle.PRIMARY)
	UiKit.clear(_hearts)
	_hearts.add_child(UiKit.hearts(closeness))
	_bar.value = float(data.get("progress", 0.0))
	_hint.text = String(data.get("hint", ""))
	var missing: PackedStringArray = data.get("missing", PackedStringArray())
	UiKit.clear(_missing)
	_missing.visible = not missing.is_empty()
	for line: String in missing:
		_missing.add_child(UiKit.missing_line(line))
	_fill_buttons(data)
	show()


## Hides the card and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the card covers at the bottom (0 when hidden).
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


## Presses the button called [param text] (tools / tests).
func press_button(text: String) -> bool:
	for button: Button in _buttons.get_children():
		if button.tooltip_text == text and not button.disabled:
			button.pressed.emit()
			return true
	return false


func _fill_buttons(data: Dictionary) -> void:
	UiKit.clear(_buttons)
	if bool(data.get("hello", false)):
		_add_button(HELLO_TEXT, "chat", hello_pressed.emit, bool(data.get("hello_enabled", true)), &"AccentButton")
	for interaction: Dictionary in data.get("interactions", []):
		_add_button(String(interaction.get("name", "")), String(interaction.get("icon", "")),
			interaction_pressed.emit.bind(String(interaction.get("id", ""))), bool(interaction.get("enabled", true)), &"",
			interaction.get("cost", {}), String(interaction.get("note", "")))
	var action: String = String(data.get("action", ""))
	if not action.is_empty():
		_add_button(action, "heart", step_pressed.emit, bool(data.get("action_enabled", false)), &"AccentButton")
	var following: bool = bool(data.get("following", false))
	_follow_button.tooltip_text = STOP_FOLLOW_TEXT if following else FOLLOW_TEXT
	_follow_button.set_pressed_no_signal(following)


func _add_button(text: String, icon_name: String, on_pressed: Callable, enabled: bool, variation: StringName, cost: Dictionary = {}, note: String = "") -> void:
	var button: Button = UiKit.cost_button(text, icon_name, cost, note, variation)
	UiKit.set_cost_button_enabled(button, enabled)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void:
		_lock_buttons()
		on_pressed.call())
	_buttons.add_child(button)


## One press per refresh: the controller redraws the card afterwards.
func _lock_buttons() -> void:
	for button: Button in _buttons.get_children():
		button.disabled = true


func _build() -> void:
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_panel = PanelContainer.new()
	_sheet.add_panel(_panel, func() -> float: return UiStyle.px(MAX_WIDTH))
	var column: VBoxContainer = UiKit.column()
	_panel.add_child(column)
	_build_header(column)
	_trait = UiKit.paragraph("", &"Caption")
	column.add_child(_trait)
	var stage_row: HBoxContainer = UiKit.row()
	column.add_child(stage_row)
	_stage = UiKit.tag("")
	stage_row.add_child(_stage)
	_hearts = UiKit.row(0.0)
	stage_row.add_child(_hearts)
	_bar = UiKit.progress_bar(BAR_WIDTH, UiStyle.HEART)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.add_child(_bar)
	_actor_button = UiKit.button("")
	_actor_button.tooltip_text = ACTOR_TOOLTIP
	_actor_button.pressed.connect(actor_pressed.emit)
	stage_row.add_child(_actor_button)
	_hint = UiKit.paragraph("")
	column.add_child(_hint)
	_missing = UiKit.column(LINE_GAP)
	column.add_child(_missing)
	_buttons = HFlowContainer.new()
	column.add_child(_buttons)


func _build_header(parent: Control) -> void:
	var header: HBoxContainer = UiKit.row()
	parent.add_child(header)
	_portrait = UiKit.portrait(null, PORTRAIT_SIZE)
	header.add_child(_portrait)
	var words: VBoxContainer = UiKit.column(LINE_GAP)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(words)
	_title = UiKit.ellipsis("", &"HeaderMedium")
	words.add_child(_title)
	_subtitle = UiKit.ellipsis("", &"Caption")
	words.add_child(_subtitle)
	_follow_button = UiKit.icon_button("follow", FOLLOW_TEXT, &"TabButton")
	_follow_button.toggle_mode = true
	_follow_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_follow_button.pressed.connect(follow_pressed.emit)
	header.add_child(_follow_button)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)
