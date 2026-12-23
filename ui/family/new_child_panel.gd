## "Grow the family": the overlay for welcoming a child, by adoption
## (open to every grown-up, single or in any couple) or - for a couple
## living together - a baby.
##
## Two steps: choose the way (each shows what it still needs, e.g. "Beds
## sleep 2 - needs 3"), then name the child: pick she / he / they, and a
## name - a random suggestion fills the text box (the dice button rolls another),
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

## Width of the content (points).
const WIDTH: float = 360.0
## Longest name the text box accepts.
const NAME_MAX_LENGTH: int = 16

const CHOOSE_HEADING: String = "How will your family grow?"
const NAME_HEADING: String = "Choose a name"
const PRONOUN_CAPTION: String = "They'll go by:"
const NAME_CAPTION: String = "Name:"
const SHUFFLE_TEXT: String = "Another name"
const WELCOME_TEXT: String = "Welcome %s home"
const BACK_TEXT: String = "Back"
const CLOSE_TEXT: String = "Not now"
const COST_CAPTION: String = "First months of care:"

var _dialog: PaperDialog
var _subtitle: Label
var _choose_box: VBoxContainer
var _name_box: VBoxContainer
var _routes_box: VBoxContainer
var _pronoun_row: HFlowContainer
var _name_edit: LineEdit
var _welcome_button: Button
var _cost_row: CostRow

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
	_dialog.set_title(String(data.get("title", "")))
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
	UiKit.clear(_routes_box)
	for entry: Variant in routes:
		var route: Dictionary = entry
		var is_open: bool = bool(route.get("ok", false))
		var inset: PanelContainer = PanelContainer.new()
		inset.theme_type_variation = &"InsetPanel"
		_routes_box.add_child(inset)
		var column: VBoxContainer = UiKit.column()
		inset.add_child(column)
		column.add_child(UiKit.paragraph(String(route.get("description", "")), &"Caption"))
		for line: String in route.get("missing", PackedStringArray()):
			column.add_child(UiKit.missing_line(line))
		var button: Button = UiKit.button(String(route.get("title", "")), &"AccentButton" if is_open else &"")
		button.disabled = not is_open
		button.pressed.connect(_on_route_chosen.bind(String(route.get("id", ""))))
		column.add_child(button)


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


func _fill_pronouns() -> void:
	UiKit.clear(_pronoun_row)
	var group: ButtonGroup = ButtonGroup.new()
	for entry: Dictionary in _genders:
		var button: Button = UiKit.button("", &"TabButton")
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
	_dialog = PaperDialog.new("", WIDTH)
	add_child(_dialog)
	var column: VBoxContainer = _dialog.body
	_subtitle = UiKit.centred("", &"Strong")
	column.add_child(_subtitle)
	var cost_line: HFlowContainer = HFlowContainer.new()
	cost_line.alignment = FlowContainer.ALIGNMENT_CENTER
	cost_line.add_child(UiKit.label(COST_CAPTION, &"Caption"))
	_cost_row = CostRow.new()
	cost_line.add_child(_cost_row)
	column.add_child(cost_line)
	_build_choose_step(column)
	_build_name_step(column)


func _build_choose_step(parent: Control) -> void:
	_choose_box = UiKit.column()
	parent.add_child(_choose_box)
	_choose_box.add_child(UiKit.section(CHOOSE_HEADING))
	_routes_box = UiKit.column()
	_choose_box.add_child(_routes_box)
	var close_button: Button = UiKit.button(CLOSE_TEXT)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	_choose_box.add_child(close_button)


func _build_name_step(parent: Control) -> void:
	_name_box = UiKit.column()
	parent.add_child(_name_box)
	_name_box.add_child(UiKit.section(NAME_HEADING))
	_name_box.add_child(UiKit.label(PRONOUN_CAPTION, &"Caption"))
	# Wraps on narrow phones instead of widening the panel off screen.
	_pronoun_row = HFlowContainer.new()
	_name_box.add_child(_pronoun_row)
	var name_row: HBoxContainer = UiKit.row()
	_name_box.add_child(name_row)
	name_row.add_child(UiKit.label(NAME_CAPTION, &"Caption"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = NAME_MAX_LENGTH
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.select_all_on_focus = true
	_name_edit.virtual_keyboard_enabled = true
	_name_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_name_edit.custom_minimum_size.y = UiStyle.touch()
	_name_edit.text_changed.connect(func(_text: String) -> void: _refresh_welcome_text())
	_name_edit.text_submitted.connect(func(_text: String) -> void: _on_welcome_pressed())
	name_row.add_child(_name_edit)
	var shuffle: Button = UiKit.icon_button("dice", SHUFFLE_TEXT, &"Button")
	shuffle.pressed.connect(_shuffle_name)
	name_row.add_child(shuffle)
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_name_box.add_child(buttons)
	var back: Button = UiKit.button(BACK_TEXT)
	back.pressed.connect(_show_choose)
	buttons.add_child(back)
	_welcome_button = UiKit.button("", &"AccentButton")
	_welcome_button.pressed.connect(_on_welcome_pressed)
	buttons.add_child(_welcome_button)
