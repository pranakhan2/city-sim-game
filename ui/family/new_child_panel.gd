## "Grow the family": the overlay for welcoming a child, by adoption
## (open to every grown-up, single or in any couple) or - for a couple
## living together - a baby.
##
## Two steps: choose the way (each shows what it still needs, e.g. "Beds
## sleep 2 - needs 3"), then name the child: pick she / he / they, and a
## name - a random suggestion fills the text box (Shuffle for another),
## and the player may type their own. On phones and the web the text box
## brings up the on-screen keyboard; nothing has to be typed, the
## suggestion is always valid, and an empty box falls back to it.
##
## Display only: [FamilyController] opens it with [method open] and acts on
## [signal confirmed]. The Welcome button acts once.
class_name NewChildPanel
extends CanvasLayer

## The player chose [param route], [param child_name] and [param gender].
signal confirmed(route: String, child_name: String, gender: String)
## The panel was closed without welcoming anyone.
signal closed

## Above the cards and guide, below moments.
const PANEL_LAYER: int = 13

const DIM_COLOUR: Color = Color(0, 0, 0, 0.35)
const COLUMN_WIDTH: float = 560.0
const SCREEN_MARGIN: float = 24.0
## Longest name the text box accepts.
const NAME_MAX_LENGTH: int = 16
const MISSING_COLOUR: Color = Color(0.72, 0.38, 0.12)

const CHOOSE_HEADING: String = "How will your family grow?"
const NAME_HEADING: String = "Choose a name"
const PRONOUN_CAPTION: String = "They'll go by:"
const NAME_CAPTION: String = "Name:"
const SHUFFLE_TEXT: String = "Shuffle"
const WELCOME_TEXT: String = "Welcome %s home"
const BACK_TEXT: String = "Back"
const CLOSE_TEXT: String = "Not now"
const COST_CAPTION: String = "First months of care:"
const MISSING_PREFIX: String = "- "

var _title: Label
var _subtitle: Label
var _choose_box: VBoxContainer
var _name_box: VBoxContainer
var _routes_box: VBoxContainer
var _pronoun_row: HFlowContainer
var _name_edit: LineEdit
var _welcome_button: Button
var _cost_row: CostRow
var _scroll: ScrollContainer
var _column: VBoxContainer

var _route: String = ""
var _gender: String = ""
var _suggestion: String = ""
var _suggest: Callable
var _genders: Array[Dictionary] = []


func _ready() -> void:
	layer = PANEL_LAYER
	_build()
	hide()


## Opens the panel. [param data]:
## [codeblock]
## "title", "subtitle" ("For Maya and Sam"), "cost": Dictionary,
## "routes": [{"id", "title", "description", "ok": bool, "missing": PackedStringArray}],
## "genders": [{"id", "label"}] (pronoun choices, e.g. "she/her"),
## "suggest": Callable(gender: String) -> String (a random name)
## [/codeblock]
func open(data: Dictionary) -> void:
	_title.text = String(data.get("title", ""))
	_subtitle.text = String(data.get("subtitle", ""))
	_suggest = data.get("suggest", Callable())
	_genders.clear()
	for entry: Variant in data.get("genders", []):
		_genders.append(entry)
	_cost_row.set_amounts(data.get("cost", {}), true)
	_fill_routes(data.get("routes", []))
	_show_choose()
	show()
	AudioManager.play("panel_open")
	_fit.call_deferred()


## Closes the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## The name typed (or suggested) right now - for tools and tests.
func get_current_name() -> String:
	return _name_edit.text


## Chooses [param route] as if its button was pressed (tools / tests).
func choose_route(route: String) -> void:
	_on_route_chosen(route)


## Presses Welcome (tools / tests).
func press_welcome() -> void:
	_on_welcome_pressed()


func _fill_routes(routes: Array) -> void:
	for child: Node in _routes_box.get_children():
		_routes_box.remove_child(child)
		child.queue_free()
	for entry: Variant in routes:
		var route: Dictionary = entry
		var button: Button = Button.new()
		button.text = String(route.get("title", ""))
		button.disabled = not bool(route.get("ok", false))
		button.theme_type_variation = &"AccentButton" if bool(route.get("ok", false)) else &""
		button.pressed.connect(_on_route_chosen.bind(String(route.get("id", ""))))
		_routes_box.add_child(button)
		_routes_box.add_child(_wrapping(String(route.get("description", "")), &"Caption"))
		var missing: PackedStringArray = route.get("missing", PackedStringArray())
		if not missing.is_empty():
			var lines: Label = _wrapping("\n".join(Array(missing).map(func(line: String) -> String: return MISSING_PREFIX + line)), &"Caption")
			lines.add_theme_color_override("font_color", MISSING_COLOUR)
			_routes_box.add_child(lines)


func _show_choose() -> void:
	_choose_box.show()
	_name_box.hide()


func _on_route_chosen(route: String) -> void:
	_route = route
	_choose_box.hide()
	_name_box.show()
	_fill_pronouns()
	_pick_gender(_genders[randi() % _genders.size()].get("id", "") if not _genders.is_empty() else "")
	_welcome_button.disabled = false
	_fit.call_deferred()


func _fill_pronouns() -> void:
	for child: Node in _pronoun_row.get_children():
		_pronoun_row.remove_child(child)
		child.queue_free()
	var caption: Label = Label.new()
	caption.text = PRONOUN_CAPTION
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pronoun_row.add_child(caption)
	var group: ButtonGroup = ButtonGroup.new()
	for entry: Dictionary in _genders:
		var button: Button = Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.text = String(entry.get("label", ""))
		button.set_meta(&"gender", String(entry.get("id", "")))
		button.pressed.connect(_pick_gender.bind(String(entry.get("id", ""))))
		_pronoun_row.add_child(button)


## Selects [param gender] and suggests a name for them (keeping a name the
## player typed themselves).
func _pick_gender(gender: String) -> void:
	_gender = gender
	for child: Node in _pronoun_row.get_children():
		if child is Button:
			(child as Button).set_pressed_no_signal(String(child.get_meta(&"gender", "")) == gender)
	var typed_own: bool = not _name_edit.text.is_empty() and _name_edit.text != _suggestion
	if not typed_own:
		_shuffle_name()


func _shuffle_name() -> void:
	_suggestion = String(_suggest.call(_gender)) if _suggest.is_valid() else ""
	_name_edit.text = _suggestion
	_refresh_welcome_text()


func _refresh_welcome_text() -> void:
	_welcome_button.text = WELCOME_TEXT % _chosen_name()


## The typed name, tidied; the suggestion when the box is empty.
func _chosen_name() -> String:
	var typed: String = _name_edit.text.strip_edges()
	return typed if not typed.is_empty() else _suggestion


func _on_welcome_pressed() -> void:
	if _welcome_button.disabled:
		return
	_welcome_button.disabled = true
	_name_edit.release_focus()
	hide()
	confirmed.emit(_route, _chosen_name(), _gender)


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOUR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	centre.add_child(panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	get_viewport().size_changed.connect(_fit)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	_scroll.add_child(_column)
	_title = _wrapping("", &"HeaderMedium")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_title)
	_subtitle = _wrapping("", &"Caption")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_subtitle)
	var cost_line: HBoxContainer = HBoxContainer.new()
	cost_line.alignment = BoxContainer.ALIGNMENT_CENTER
	var cost_caption: Label = Label.new()
	cost_caption.text = COST_CAPTION
	cost_line.add_child(cost_caption)
	_cost_row = CostRow.new()
	cost_line.add_child(_cost_row)
	_column.add_child(cost_line)
	_build_choose_step()
	_build_name_step()


func _build_choose_step() -> void:
	_choose_box = VBoxContainer.new()
	_column.add_child(_choose_box)
	_choose_box.add_child(_wrapping(CHOOSE_HEADING, &""))
	_routes_box = VBoxContainer.new()
	_choose_box.add_child(_routes_box)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.pressed.connect(close)
	_choose_box.add_child(close_button)


func _build_name_step() -> void:
	_name_box = VBoxContainer.new()
	_column.add_child(_name_box)
	_name_box.add_child(_wrapping(NAME_HEADING, &""))
	# Wraps on narrow phones instead of widening the panel off screen.
	_pronoun_row = HFlowContainer.new()
	_name_box.add_child(_pronoun_row)
	var name_row: HBoxContainer = HBoxContainer.new()
	_name_box.add_child(name_row)
	var caption: Label = Label.new()
	caption.text = NAME_CAPTION
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(caption)
	_name_edit = LineEdit.new()
	_name_edit.max_length = NAME_MAX_LENGTH
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.select_all_on_focus = true
	_name_edit.virtual_keyboard_enabled = true
	_name_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_name_edit.custom_minimum_size.y = 56.0
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh_welcome_text())
	_name_edit.text_submitted.connect(func(_text: String) -> void: _on_welcome_pressed())
	name_row.add_child(_name_edit)
	var shuffle: Button = Button.new()
	shuffle.text = SHUFFLE_TEXT
	shuffle.pressed.connect(_shuffle_name)
	name_row.add_child(shuffle)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_name_box.add_child(buttons)
	var back: Button = Button.new()
	back.text = BACK_TEXT
	back.theme_type_variation = &"SecondaryButton"
	back.pressed.connect(_show_choose)
	buttons.add_child(back)
	_welcome_button = Button.new()
	_welcome_button.theme_type_variation = &"AccentButton"
	_welcome_button.pressed.connect(_on_welcome_pressed)
	buttons.add_child(_welcome_button)


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var width: float = minf(COLUMN_WIDTH, screen.x - SCREEN_MARGIN * 2.0)
	_column.custom_minimum_size.x = width
	# Let the column re-measure after a step was hidden / shown, so the
	# panel shrinks to the step on screen instead of keeping the taller one.
	_scroll.custom_minimum_size = Vector2(width, 0.0)
	await get_tree().process_frame
	var wanted: float = _column.get_combined_minimum_size().y
	var available: float = screen.y - SCREEN_MARGIN * 4.0
	_scroll.custom_minimum_size = Vector2(width, minf(wanted, available))
	# Keep the scroll bar beside the buttons instead of on top of them.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE if wanted > available else ScrollContainer.SCROLL_MODE_AUTO


func _wrapping(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variation != &"":
		label.theme_type_variation = variation
	return label
