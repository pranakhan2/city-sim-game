## The build-mode panels along the bottom of the city screen.
##
## Three mutually exclusive views:
## - Catalogue: category tabs (from data/city.json) and a scrolling row of
##   building cards showing name, cost and lock state ("Level N").
##   Locked or unaffordable cards are disabled.
## - Placement bar: what is being placed, its cost, a hint/reason, and
##   Rotate / Cancel / Place buttons (touch players tap a cell, then Place).
## - Bulldoze bar: pick a building, then Move or Remove (shows the refund).
##
## It only displays and reports button presses through signals; the city's
## BuildController decides what happens. Reads the catalogue from [CityMap].
class_name BuildMenu
extends CanvasLayer

## A catalogue card was pressed.
signal building_chosen(building_id: String)
## The catalogue's Bulldoze button was pressed.
signal bulldoze_chosen
## The catalogue's Close button (or the bulldoze bar's Done) was pressed.
signal close_requested
## Placement bar buttons.
signal rotate_pressed
signal confirm_pressed
signal cancel_pressed
## Bulldoze bar buttons for the selected building.
signal move_pressed
signal remove_pressed
## Bulldoze bar's Back: deselect the building but stay in bulldoze mode.
signal deselect_pressed

## Above the HUD (10), below toasts.
const MENU_LAYER: int = 11

## City building category id -> tab icon.
const CATEGORY_ICONS: Dictionary = {"road": "road", "home": "home", "shop": "shop", "fun": "park", "decor": "decor"}
## The road tile, and the straight piece its card shows.
const ROAD_ID: String = "road"
const ROAD_PIECE: int = CityGrid.ROAD_NORTH | CityGrid.ROAD_SOUTH

## Labels.
const BULLDOZE_TEXT: String = "Bulldoze"
const CLOSE_TEXT: String = "Close"
const ROTATE_TEXT: String = "Rotate"
const CANCEL_TEXT: String = "Cancel"
const PLACE_TEXT: String = "Place"
const MOVE_TEXT: String = "Move"
const REMOVE_TEXT: String = "Remove"
const DONE_TEXT: String = "Done"
const BACK_TEXT: String = "Back"

var _city_map: CityMap

var _sheet: BottomSheet
var _catalogue: Catalogue
var _placement_bar: ActionBar
var _rotate_button: Button
var _confirm_button: Button
var _bulldoze_bar: ActionBar
var _move_button: Button
var _remove_button: Button
var _bulldoze_back_button: Button


func _ready() -> void:
	layer = MENU_LAYER
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_catalogue = Catalogue.new()
	_placement_bar = _build_placement_bar()
	_bulldoze_bar = _build_bulldoze_bar()
	_sheet.add_panel(_catalogue, _catalogue.get_wanted_width)
	for bar: Control in [_placement_bar, _bulldoze_bar]:
		_sheet.add_panel(bar, BottomSheet.bar_width)
	hide_all()
	EventBus.resources_changed.connect(_on_progress_changed.unbind(1))
	EventBus.city_level_changed.connect(_on_progress_changed.unbind(1))


## Gives the menu its catalogue source. Call before showing it.
func setup(city_map: CityMap) -> void:
	_city_map = city_map
	var most_cards: int = 1
	for category: Dictionary in _city_map.get_categories():
		most_cards = maxi(most_cards, _city_map.get_catalogue(String(category.get("id", ""))).size())
	_catalogue.setup(_city_map.get_categories(), CATEGORY_ICONS, _create_cards, most_cards)
	_catalogue.add_tool("bulldoze", BULLDOZE_TEXT, bulldoze_chosen.emit)
	_catalogue.add_tool("close", CLOSE_TEXT, close_requested.emit)
	_sheet.refit()


## True while any build panel is visible.
func is_open() -> bool:
	return _catalogue.visible or _placement_bar.visible or _bulldoze_bar.visible


## Height in pixels the open panel covers at the bottom of the screen (0
## when none is open), so the city can keep the ghost or selection above it.
func get_covered_height() -> float:
	var top: float = INF
	for panel: Control in [_catalogue, _placement_bar, _bulldoze_bar]:
		if panel.visible:
			top = minf(top, panel.get_global_rect().position.y)
	if top == INF:
		return 0.0
	return maxf(0.0, _catalogue.get_viewport_rect().size.y - top)


## Hides every panel.
func hide_all() -> void:
	_catalogue.hide()
	_placement_bar.hide()
	_bulldoze_bar.hide()


## Shows the catalogue on the last used tab (the first tab the first time).
func show_catalogue() -> void:
	if not _catalogue.visible: AudioManager.play("panel_open")
	hide_all()
	_catalogue.open()


## Shows the placement bar. [param cost] times [param multiplier] is shown
## (red where unaffordable); [param hint] explains validity or how to use it.
func show_placement(title: String, cost: Dictionary, multiplier: int, hint: String, can_confirm: bool, can_rotate: bool) -> void:
	hide_all()
	_placement_bar.title.text = title
	_placement_bar.amounts.set_amounts(cost, true, multiplier)
	_placement_bar.hint.text = hint
	_confirm_button.disabled = not can_confirm
	_rotate_button.visible = can_rotate
	_placement_bar.show()


## Shows the bulldoze bar. Without a selection only [param hint] and Done
## are shown; with one, the refund and Move / Remove / Back.
func show_bulldoze(title: String, hint: String, refund: Dictionary, has_selection: bool, can_remove: bool) -> void:
	hide_all()
	_bulldoze_bar.title.text = title
	_bulldoze_bar.title.visible = not title.is_empty()
	_bulldoze_bar.hint.text = hint
	_bulldoze_bar.amounts.visible = has_selection and can_remove
	_bulldoze_bar.amounts.set_amounts(refund)
	_move_button.visible = has_selection
	_remove_button.visible = has_selection
	_remove_button.disabled = not can_remove
	_bulldoze_back_button.text = BACK_TEXT if has_selection else DONE_TEXT
	_bulldoze_back_button.icon = UiIcons.get_icon("back" if has_selection else "check")
	_bulldoze_bar.show()


# --- Catalogue -------------------------------------------------------------------

func _create_cards(category_id: String) -> Array[Button]:
	var cards: Array[Button] = []
	for definition: Dictionary in _city_map.get_catalogue(category_id):
		var building_id: String = String(definition.get("id", ""))
		var picture: ModelThumb = create_picture(definition, Catalogue.PICTURE_SIZE)
		cards.append(Catalogue.create_card(definition, picture, _city_map.get_cost(building_id),
			_city_map.is_unlocked(building_id), building_chosen.emit.bind(building_id)))
	return cards


## A picture of the building [param definition], [param points] large.
static func create_picture(definition: Dictionary, points: Vector2) -> ModelThumb:
	return ModelThumb.new("building|" + String(definition.get("id", "")), _create_model.bind(definition), points)


## The model photographed for a card.
static func _create_model(definition: Dictionary) -> Node3D:
	if String(definition.get("id", "")) == ROAD_ID:
		return PlaceholderArt.create_road_piece(ROAD_PIECE)
	return PlaceholderArt.create_building_from_definition(definition)


func _on_progress_changed() -> void:
	if _catalogue.visible:
		_catalogue.refresh()


# --- Placement and bulldoze bars ------------------------------------------------------

func _build_placement_bar() -> ActionBar:
	var bar: ActionBar = ActionBar.new()
	_rotate_button = bar.add_action(ROTATE_TEXT, "rotate", rotate_pressed.emit)
	bar.add_action(CANCEL_TEXT, "close", cancel_pressed.emit)
	_confirm_button = bar.add_action(PLACE_TEXT, "check", confirm_pressed.emit, &"AccentButton")
	return bar


func _build_bulldoze_bar() -> ActionBar:
	var bar: ActionBar = ActionBar.new()
	_move_button = bar.add_action(MOVE_TEXT, "move", move_pressed.emit)
	_remove_button = bar.add_action(REMOVE_TEXT, "bulldoze", remove_pressed.emit, &"DangerButton")
	_bulldoze_back_button = bar.add_action(DONE_TEXT, "check", _on_bulldoze_back_pressed)
	return bar


func _on_bulldoze_back_pressed() -> void:
	if _move_button.visible:
		deselect_pressed.emit()
	else:
		close_requested.emit()
