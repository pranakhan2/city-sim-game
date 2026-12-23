## Card shown when the player taps a household resident: name, pronouns,
## trait, life stage and age (with a bar through the stage), mood, what
## they are doing, their needs beside the people they are close to (with
## People, Grow the family and Move to their own place), and care actions
## bought with supplies.
##
## Display only: [FamilyController] fills it in and reacts to its signals.
## It has a second, slim "send" mode with just a prompt and Cancel, used
## while the player picks a building to send the member to.
## Sits at the bottom of the screen like the building info card (same
## layer; the city never shows both at once).
class_name MemberCard
extends CanvasLayer

## Follow / Stop following was pressed.
signal follow_pressed
## "Send to..." was pressed.
signal send_pressed
## A care action button was pressed ([param action_id] from needs.json).
signal care_pressed(action_id: String)
## Cancel was pressed in send mode.
signal send_cancelled
## The card was closed (Close button or [method close]).
signal closed
## "People" was pressed.
signal people_pressed
## "Grow the family" was pressed.
signal child_pressed
## "Move to their own place" was pressed (second tap confirms).
signal move_out_pressed

## Same layer as the building info card.
const CARD_LAYER: int = 11

## Layout in points: widest the card gets, portraits, the relationships
## column beside the needs, the bar through the life stage, and gaps.
const MAX_WIDTH: float = 700.0
const PORTRAIT_SIZE: float = 54.0
const PERSON_PORTRAIT_SIZE: float = 30.0
const LIFE_COLUMN_WIDTH: float = 284.0
const AGE_BAR_SIZE: Vector2 = Vector2(56.0, 8.0)
const COLUMN_GAP: float = 14.0
const ROW_GAP: float = 6.0
const LINE_GAP: float = 1.0
## Most relationships listed (People has them all), and fewer where the
## card would otherwise hide too much of the town.
const MAX_PEOPLE: int = 3
const COMPACT_PEOPLE: int = 2
## Need meters side by side on a screen too short for a column of five.
const SHORT_NEED_COLUMNS: int = 2

const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"
const SEND_TEXT: String = "Send to..."
const CLOSE_TEXT: String = "Close"
const CANCEL_TEXT: String = "Cancel"
const NEEDS_TITLE: String = "Needs"
const LIFE_TITLE: String = "Close to"
const PEOPLE_TEXT: String = "People"
const CHILD_TEXT: String = "Grow the family"
const MOVE_OUT_TEXT: String = "Move to own place"
const MOVE_OUT_CONFIRM_TEXT: String = "Tap again to move out"

var _sheet: BottomSheet
var _panel: PanelContainer
var _details: VBoxContainer
var _send_row: HBoxContainer
var _send_label: Label
var _portrait: TextureRect
var _title: Label
var _mood: PanelContainer
var _life_label: Label
var _age_bar: ProgressBar
var _activity: Label
## The trait line: under the header, or - on wide screens - in a strip
## below the needs.
var _trait: Label
var _trait_inset: PanelContainer
var _follow_button: Button
## Needs beside (wide screens) or above (upright ones) the relationships.
var _columns: BoxContainer
var _need_grid: GridContainer
var _life_box: VBoxContainer
var _people_rows: VBoxContainer
var _life_lines: Label
var _people_button: Button
var _child_button: Button
var _move_out_button: Button
var _care_flow: HFlowContainer
var _send_button: Button
## Need id -> NeedMeter.
var _meters: Dictionary = {}
## Action id -> {"button": Button, "cost": Dictionary}.
var _care_buttons: Dictionary = {}
var _actions_enabled: bool = true


func _ready() -> void:
	layer = CARD_LAYER
	_build()
	get_viewport().size_changed.connect(_fit_to_screen)
	EventBus.resources_changed.connect(_refresh_affordability.unbind(1))
	hide()


# --- Public API ----------------------------------------------------------------------

## Sets up the need meters (once). [param needs] holds {"id", "name", "colour"} per need.
func set_need_rows(needs: Array[Dictionary]) -> void:
	UiKit.clear(_need_grid)
	_meters.clear()
	for need: Dictionary in needs:
		var need_id: String = String(need.get("id", ""))
		var meter: NeedMeter = NeedMeter.new(need_id, String(need.get("name", need_id)), need.get("colour", Color.GRAY))
		_need_grid.add_child(meter)
		_meters[need_id] = meter


## Sets up the action row (once, before showing): the care buttons for
## [param actions] (needs.json care actions), then Send to.
func set_care_actions(actions: Array[Dictionary]) -> void:
	UiKit.clear(_care_flow)
	_care_buttons.clear()
	for action: Dictionary in actions:
		var action_id: String = String(action.get("id", ""))
		var cost: Dictionary = action.get("cost", {})
		var button: Button = UiKit.cost_button(String(action.get("name", action_id)), action_id, cost)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(care_pressed.emit.bind(action_id))
		_care_flow.add_child(button)
		_care_buttons[action_id] = {"button": button, "cost": cost}
	_send_button = UiKit.action_button(SEND_TEXT, "send", &"AccentButton")
	_send_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_button.pressed.connect(send_pressed.emit)
	_care_flow.add_child(_send_button)
	_refresh_affordability()


## Shows the card for one member (details mode).
func show_member(title: String, trait_text: String, portrait: Texture2D) -> void:
	_title.text = title
	_trait.text = trait_text
	(_trait_inset.get_child(0) as Label).text = trait_text
	_portrait.texture = portrait
	_move_out_button.text = MOVE_OUT_TEXT
	_details.visible = true
	_send_row.visible = false
	_fit_to_screen()
	_refresh_affordability()
	show()


## Updates the live parts: mood, activity and meters ([param needs]: id ->
## value). Needs below [param low_threshold] turn red.
func update_status(mood: String, activity: String, needs: Dictionary, low_threshold: float) -> void:
	var worst: float = NeedsLogic.MAX_VALUE
	for need_id: Variant in _meters:
		var value: float = float(needs.get(need_id, 0.0))
		worst = minf(worst, value)
		(_meters[need_id] as NeedMeter).set_value(value, value < low_threshold)
	UiKit.set_tag(_mood, mood, UiStyle.PRIMARY if worst < low_threshold else UiStyle.POSITIVE)
	_activity.text = activity


## Shows the life line ("Adult, 34 - she/her") and the bar through the
## stage ([param progress] 0..1).
func set_life(text: String, progress: float) -> void:
	_life_label.text = text
	_age_bar.value = progress


## The people they are closest to, closest first
## (see [method HouseholdPresenter.relationship_rows]).
func set_relationships(rows: Array[Dictionary]) -> void:
	UiKit.clear(_people_rows)
	for person: Dictionary in rows.slice(0, MAX_PEOPLE):
		var row: HBoxContainer = UiKit.row()
		_people_rows.add_child(row)
		row.add_child(UiKit.portrait(person["portrait"], PERSON_PORTRAIT_SIZE))
		var words: VBoxContainer = UiKit.column(0.0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(UiKit.ellipsis(String(person["name"]), &"SmallStrong"))
		words.add_child(UiKit.label(String(person["stage"]), &"Caption"))
		row.add_child(UiKit.hearts(int(person["closeness"])))
	_people_rows.visible = not rows.is_empty()
	_fit_people()


## Fills the family part: [param lines] (parents, children, or that they
## know nobody yet), whether "Grow the family" and "Move to own place" are
## offered, and whether "People" is (grown-ups only).
func set_life_details(lines: PackedStringArray, show_child: bool, show_move_out: bool, show_people: bool) -> void:
	_life_lines.text = "\n".join(lines)
	_life_lines.visible = not lines.is_empty()
	_child_button.visible = show_child
	_move_out_button.visible = show_move_out
	_people_button.visible = show_people
	_life_box.visible = _people_rows.visible or _life_lines.visible or show_child or show_move_out or show_people
	if not show_move_out:
		_move_out_button.text = MOVE_OUT_TEXT


## Switches the Follow button's meaning and look.
func set_following(following: bool) -> void:
	_follow_button.tooltip_text = STOP_FOLLOW_TEXT if following else FOLLOW_TEXT
	_follow_button.set_pressed_no_signal(following)


## Shows or hides Follow and Send to (the home interior has neither; its
## card keeps the care actions). Call after [method set_care_actions].
func set_city_actions_visible(shown: bool) -> void:
	_follow_button.visible = shown
	if _send_button != null:
		_send_button.visible = shown


## Enables or disables the action buttons (e.g. in build mode).
func set_actions_enabled(enabled: bool) -> void:
	_actions_enabled = enabled
	if _send_button != null:
		UiKit.set_cost_button_enabled(_send_button, enabled)
	_refresh_affordability()


## Slim mode: only [param prompt] ("Tap a building for Ada to visit") and Cancel.
func show_send_prompt(prompt: String) -> void:
	_send_label.text = prompt
	_details.visible = false
	_send_row.visible = true
	show()


## True while the slim "pick a building" prompt is showing.
func is_in_send_mode() -> bool:
	return visible and _send_row.visible


## Hides the card and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the card covers at the bottom of the screen (0 when
## hidden), so the camera can keep what it is about visible above it.
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


# --- Layout --------------------------------------------------------------------------

func _build() -> void:
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_panel = PanelContainer.new()
	_sheet.add_panel(_panel, func() -> float: return UiStyle.px(MAX_WIDTH))
	var column: VBoxContainer = UiKit.column()
	_panel.add_child(column)
	_details = UiKit.column()
	column.add_child(_details)
	_build_header(_details)
	_trait = UiKit.paragraph("", &"Caption")
	_details.add_child(_trait)
	_columns = BoxContainer.new()
	_columns.add_theme_constant_override("separation", UiStyle.pxi(COLUMN_GAP))
	_details.add_child(_columns)
	_build_needs(_columns)
	_build_life_box(_columns)
	_care_flow = HFlowContainer.new()
	_details.add_child(_care_flow)
	_build_send_row(column)


## Portrait, name and facts, then Follow and Close.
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
	var facts: HFlowContainer = HFlowContainer.new()
	facts.add_theme_constant_override("v_separation", 0)
	words.add_child(facts)
	_life_label = UiKit.label("", &"Caption")
	facts.add_child(_life_label)
	_age_bar = UiKit.progress_bar(AGE_BAR_SIZE.x, UiStyle.PRIMARY)
	_age_bar.custom_minimum_size.y = UiStyle.px(AGE_BAR_SIZE.y)
	facts.add_child(_age_bar)
	_mood = UiKit.tag("")
	facts.add_child(_mood)
	_activity = UiKit.ellipsis("", &"Caption")
	words.add_child(_activity)
	_follow_button = UiKit.icon_button("follow", FOLLOW_TEXT, &"TabButton")
	_follow_button.toggle_mode = true
	_follow_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_follow_button.pressed.connect(follow_pressed.emit)
	header.add_child(_follow_button)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)


func _build_needs(parent: Control) -> void:
	var column: VBoxContainer = UiKit.column(ROW_GAP)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	column.add_child(UiKit.section(NEEDS_TITLE))
	_need_grid = GridContainer.new()
	_need_grid.add_theme_constant_override("h_separation", UiStyle.pxi(COLUMN_GAP))
	_need_grid.add_theme_constant_override("v_separation", UiStyle.pxi(LINE_GAP))
	column.add_child(_need_grid)
	_trait_inset = PanelContainer.new()
	_trait_inset.theme_type_variation = &"InsetPanel"
	_trait_inset.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_trait_inset.add_child(UiKit.paragraph("", &"Caption"))
	column.add_child(_trait_inset)


func _build_life_box(parent: Control) -> void:
	_life_box = UiKit.column(ROW_GAP)
	parent.add_child(_life_box)
	_life_box.add_child(UiKit.section(LIFE_TITLE))
	_people_rows = UiKit.column(ROW_GAP)
	_life_box.add_child(_people_rows)
	_life_lines = UiKit.paragraph("", &"Caption")
	_life_box.add_child(_life_lines)
	var buttons: HFlowContainer = HFlowContainer.new()
	_life_box.add_child(buttons)
	_people_button = UiKit.action_button(PEOPLE_TEXT, "people")
	_people_button.pressed.connect(people_pressed.emit)
	_child_button = UiKit.button(CHILD_TEXT)
	_child_button.pressed.connect(child_pressed.emit)
	_move_out_button = UiKit.button(MOVE_OUT_TEXT)
	_move_out_button.pressed.connect(_on_move_out_pressed)
	for button: Button in [_people_button, _child_button, _move_out_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)


## A big change, so it asks for a second tap.
func _on_move_out_pressed() -> void:
	if _move_out_button.text == MOVE_OUT_CONFIRM_TEXT:
		_move_out_button.text = MOVE_OUT_TEXT
		move_out_pressed.emit()
	else:
		_move_out_button.text = MOVE_OUT_CONFIRM_TEXT


func _build_send_row(parent: Control) -> void:
	_send_row = UiKit.row()
	parent.add_child(_send_row)
	_send_row.add_child(UiIcons.create_rect("send", UiStyle.ICON_LARGE))
	_send_label = UiKit.paragraph("", &"Strong")
	_send_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_row.add_child(_send_label)
	var cancel: Button = UiKit.button(CANCEL_TEXT)
	cancel.pressed.connect(send_cancelled.emit)
	_send_row.add_child(cancel)
	_send_row.visible = false


## Side by side on wide screens, stacked on upright phones; a phone on its
## side has little height, so its need meters go two abreast.
func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var stacked: bool = _sheet.get_available_width() < UiStyle.px(MAX_WIDTH) * 0.9
	_columns.vertical = stacked
	_need_grid.columns = SHORT_NEED_COLUMNS if screen.x > screen.y and not UiScale.is_roomy() else 1
	_life_box.custom_minimum_size.x = 0.0 if stacked else UiStyle.px(LIFE_COLUMN_WIDTH)
	_trait_inset.visible = UiScale.is_roomy() and not stacked
	_trait.visible = not _trait_inset.visible
	_fit_people()


func _fit_people() -> void:
	var most: int = MAX_PEOPLE if UiScale.is_roomy() else COMPACT_PEOPLE
	for index: int in _people_rows.get_child_count():
		(_people_rows.get_child(index) as Control).visible = index < most


func _refresh_affordability() -> void:
	for entry: Dictionary in _care_buttons.values():
		UiKit.set_cost_button_enabled(entry["button"], _actions_enabled and Economy.can_afford(entry["cost"]))
