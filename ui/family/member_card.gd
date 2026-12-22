## Card shown when the player taps a household resident: name, pronouns,
## trait, life stage and age, mood, what they are doing, five need meters,
## their closest relationships, and the actions (care, Send to, People,
## Grow the family, Move to their own place).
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
## "People" on the Life tab was pressed.
signal people_pressed
## "Grow the family" on the Life tab was pressed.
signal child_pressed
## "Move to their own place" on the Life tab was pressed (second tap confirms).
signal move_out_pressed

## Same layer as the building info card.
const CARD_LAYER: int = 11

## Gap from the screen edges; card width limits.
const SCREEN_MARGIN: int = 10
const MAX_WIDTH: float = 700.0
## How many people the card lists on upright phones (the rest are under People).
const PORTRAIT_PEOPLE: int = 2
const PORTRAIT_POINTS: float = 54.0
## Width of the relationships column beside the needs in landscape.
const LIFE_COLUMN_WIDTH: float = 250.0
## Most relationships listed on the card (the People panel has them all).
const MAX_RELATIONSHIPS: int = 3

const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"
const SEND_TEXT: String = "Send to"
const CLOSE_TEXT: String = "Close"
const CANCEL_TEXT: String = "Cancel"
const PEOPLE_TEXT: String = "People"
const CHILD_TEXT: String = "Grow the family"
const MOVE_OUT_TEXT: String = "Move to own place"
const MOVE_OUT_CONFIRM_TEXT: String = "Tap again to move out"
var _name_row: HBoxContainer
var _facts_row: HBoxContainer
var _about: PanelContainer
var _root: MarginContainer
var _panel: PanelContainer
var _details: VBoxContainer
var _send_row: HBoxContainer
var _send_label: Label
var _title: Label
var _portrait: TextureRect
var _mood: PanelContainer
var _trait: Label
var _activity: Label
var _life_label: Label
## Needs beside (landscape) or above (portrait) the relationships.
var _columns: BoxContainer
var _need_box: BoxContainer
var _life_box: VBoxContainer
var _people_rows: VBoxContainer
var _life_lines: Label
var _child_button: Button
var _move_out_button: Button
var _people_button: Button
var _follow_button: Button
var _send_button: Button
var _care_flow: HFlowContainer
## Need id -> NeedMeter.
var _meters: Dictionary = {}
## Action id -> {"button": Button, "cost": Dictionary}.
var _care_buttons: Dictionary = {}


func _ready() -> void:
	layer = CARD_LAYER
	_build()
	get_viewport().size_changed.connect(_fit_to_screen)
	EventBus.resources_changed.connect(func(_resources: Dictionary) -> void: _refresh_affordability())
	hide()


# --- Public API ----------------------------------------------------------------------

## Sets up the need meters (once). [param needs] holds {"id", "name", "colour"} per need.
func set_need_rows(needs: Array[Dictionary]) -> void:
	for child: Node in _need_box.get_children():
		_need_box.remove_child(child)
		child.queue_free()
	_meters.clear()
	for need: Dictionary in needs:
		var need_id: String = String(need.get("id", ""))
		var meter: NeedMeter = NeedMeter.new(need_id, String(need.get("name", need_id)), need.get("colour", Color.GRAY))
		_need_box.add_child(meter)
		_meters[need_id] = meter


## Sets up the action row (once, before showing): the care buttons for
## [param actions] (needs.json care actions), then Send to.
func set_care_actions(actions: Array[Dictionary]) -> void:
	for child: Node in _care_flow.get_children():
		_care_flow.remove_child(child)
		child.queue_free()
	_care_buttons.clear()
	for action: Dictionary in actions:
		var action_id: String = String(action.get("id", ""))
		var cost: Dictionary = action.get("cost", {})
		var button: Button = UiKit.cost_button(String(action.get("name", action_id)), action_id, cost)
		button.pressed.connect(care_pressed.emit.bind(action_id))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_care_flow.add_child(button)
		_care_buttons[action_id] = {"button": button, "cost": cost}
	_send_button = UiKit.action_button(SEND_TEXT, "send", &"AccentButton")
	_send_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_button.pressed.connect(send_pressed.emit)
	_care_flow.add_child(_send_button)
	_refresh_affordability()


## Shows the card for one member (details mode).
func show_member(title: String, trait_text: String, _colour: Color) -> void:
	_title.text = title
	_trait.text = trait_text
	_details.visible = true
	_send_row.visible = false
	_fit_to_screen()
	_refresh_affordability()
	show()


## The member's portrait.
func set_portrait(clothes: Color, hair: Color, long_hair: bool) -> void:
	_portrait.texture = UiIcons.get_portrait(clothes, hair, long_hair)


## Updates the live parts: mood, activity and meters ([param needs]: id ->
## value). Needs below [param low_threshold] are marked.
func update_status(mood: String, activity: String, needs: Dictionary, low_threshold: float) -> void:
	(_mood.find_child("Text", true, false) as Label).text = mood
	_activity.text = activity
	for need_id: Variant in _meters:
		var value: float = float(needs.get(need_id, 0.0))
		(_meters[need_id] as NeedMeter).set_value(value, value < low_threshold)


## Shows the life line ("Adult, 34 - she/her").
func set_life(text: String, _progress: float) -> void:
	_life_label.text = text


## The closest people, as rows of portrait, name, stage and hearts
## (see HouseholdPresenter.relationship_rows).
func set_relationships(rows: Array[Dictionary]) -> void:
	for child: Node in _people_rows.get_children():
		_people_rows.remove_child(child)
		child.queue_free()
	_life_lines.visible = rows.is_empty()
	for row_data: Dictionary in rows.slice(0, MAX_RELATIONSHIPS):
		var row: HBoxContainer = HBoxContainer.new()
		_people_rows.add_child(row)
		row.add_child(UiKit.portrait(row_data["colour"], row_data["hair"], row_data["long_hair"], 30.0))
		var words: VBoxContainer = VBoxContainer.new()
		words.add_theme_constant_override(&"separation", -3)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(UiKit.label(row_data["name"], &"Strong"))
		words.add_child(UiKit.label(row_data["stage"], &"Caption"))
		row.add_child(UiKit.hearts(row_data["closeness"]))
	_fit_to_screen()


## Fills the family part: [param lines] (shown while there are no
## relationships), and which of the big life choices are offered.
func set_life_details(lines: PackedStringArray, show_child: bool, show_move_out: bool, show_people: bool) -> void:
	_life_lines.text = "\n".join(lines)
	_child_button.visible = show_child
	_move_out_button.visible = show_move_out
	_people_button.visible = show_people
	if not show_move_out:
		_move_out_button.text = MOVE_OUT_TEXT


## True while relationships are showing (always, in this layout).
func is_life_tab_open() -> bool:
	return visible


## Kept for callers of the old two-tab card; everything fits on one now.
func show_tab(_life: bool) -> void:
	pass


## Switches the Follow button's meaning.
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
	if _send_button == null:
		return
	_send_button.disabled = not enabled
	_refresh_affordability(enabled)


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
	_root = MarginContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		_root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_root.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	_panel.add_child(column)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override(&"separation", 10)
	column.add_child(_details)
	_build_header(_details)
	_columns = BoxContainer.new()
	_columns.add_theme_constant_override(&"separation", 12)
	_details.add_child(_columns)
	_build_needs(_columns)
	_build_life_box(_columns)
	_care_flow = HFlowContainer.new()
	_details.add_child(_care_flow)
	_build_send_row(column)


func _build_header(parent: Control) -> void:
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 10)
	parent.add_child(header)
	_portrait = UiIcons.create_rect("star", PORTRAIT_POINTS)
	header.add_child(_portrait)
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(words)
	var name_row: HBoxContainer = HBoxContainer.new()
	words.add_child(name_row)
	_name_row = name_row
	_title = UiKit.label("", &"HeaderMedium")
	name_row.add_child(_title)
	_mood = UiKit.tag("", "", "positive")
	name_row.add_child(_mood)
	_life_label = UiKit.label("", &"Caption")
	_facts_row = HBoxContainer.new()
	words.add_child(_facts_row)
	_facts_row.add_child(_life_label)
	_activity = UiKit.label("", &"Caption")
	_activity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_activity)
	_follow_button = UiKit.icon_button("follow", FOLLOW_TEXT)
	_follow_button.toggle_mode = true
	_follow_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_follow_button.pressed.connect(follow_pressed.emit)
	header.add_child(_follow_button)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)


func _build_needs(parent: Control) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 7)
	parent.add_child(column)
	column.add_child(UiKit.section("Needs"))
	_need_box = BoxContainer.new()
	_need_box.vertical = not UiStyle.is_toybox()
	_need_box.add_theme_constant_override(&"separation", 2)
	column.add_child(_need_box)
	_about = PanelContainer.new()
	_about.theme_type_variation = &"InsetPanel"
	column.add_child(_about)
	_trait = UiKit.paragraph("", &"Caption")
	_about.add_child(_trait)


func _build_life_box(parent: Control) -> void:
	_life_box = VBoxContainer.new()
	_life_box.add_theme_constant_override(&"separation", 6)
	parent.add_child(_life_box)
	_life_box.add_child(UiKit.section("Close to"))
	_people_rows = VBoxContainer.new()
	_people_rows.add_theme_constant_override(&"separation", 6)
	_life_box.add_child(_people_rows)
	_life_lines = UiKit.paragraph("", &"Caption")
	_life_box.add_child(_life_lines)
	var buttons: HBoxContainer = HBoxContainer.new()
	_life_box.add_child(buttons)
	_people_button = UiKit.action_button(PEOPLE_TEXT, "people")
	_people_button.pressed.connect(people_pressed.emit)
	buttons.add_child(_people_button)
	_child_button = Button.new()
	_child_button.text = CHILD_TEXT
	_child_button.pressed.connect(child_pressed.emit)
	buttons.add_child(_child_button)
	for button: Button in [_people_button, _child_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_out_button = Button.new()
	_move_out_button.text = MOVE_OUT_TEXT
	_move_out_button.pressed.connect(_on_move_out_pressed)
	_life_box.add_child(_move_out_button)


## A big change, so it asks for a second tap.
func _on_move_out_pressed() -> void:
	if _move_out_button.text == MOVE_OUT_CONFIRM_TEXT:
		_move_out_button.text = MOVE_OUT_TEXT
		move_out_pressed.emit()
	else:
		_move_out_button.text = MOVE_OUT_CONFIRM_TEXT


func _build_send_row(parent: Control) -> void:
	_send_row = HBoxContainer.new()
	parent.add_child(_send_row)
	_send_label = UiKit.paragraph("")
	_send_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_row.add_child(_send_label)
	var cancel: Button = Button.new()
	cancel.text = CANCEL_TEXT
	cancel.pressed.connect(send_cancelled.emit)
	_send_row.add_child(cancel)
	_send_row.visible = false


## Side by side on wide screens, stacked on upright phones.
func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var portrait: bool = screen.y > screen.x
	_columns.vertical = portrait
	_about.visible = not portrait
	var mood_home: Node = _facts_row if portrait else _name_row
	if _mood.get_parent() != mood_home:
		_mood.get_parent().remove_child(_mood)
		mood_home.add_child(_mood)
	(_follow_button.get_parent() as HBoxContainer).add_theme_constant_override(&"separation", 5 if portrait else 10)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if portrait else TextServer.OVERRUN_NO_TRIMMING
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
	_life_label.text_overrun_behavior = _title.text_overrun_behavior
	_life_label.size_flags_horizontal = _title.size_flags_horizontal
	for index: int in _people_rows.get_child_count():
		(_people_rows.get_child(index) as Control).visible = not portrait or index < PORTRAIT_PEOPLE
	_life_box.custom_minimum_size.x = 0.0 if portrait else LIFE_COLUMN_WIDTH
	_panel.custom_minimum_size.x = minf(screen.x - SCREEN_MARGIN * 2.0, MAX_WIDTH)


func _refresh_affordability(enabled: bool = true) -> void:
	var allowed: bool = enabled and (_send_button == null or not _send_button.disabled)
	for entry: Dictionary in _care_buttons.values():
		UiKit.set_cost_button_enabled(entry["button"], allowed and Economy.can_afford(entry["cost"]))
