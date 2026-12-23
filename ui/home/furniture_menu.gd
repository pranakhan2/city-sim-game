## The decorating panels along the bottom of the home interior.
##
## Three mutually exclusive views (the same model as the city's [BuildMenu]):
## - Catalogue: category tabs (data/furniture.json) and a scrolling row of
##   item cards with name, cost (or "Level N" when locked) and what it
##   boosts ("Energy +20"). Locked or unaffordable cards are disabled.
## - Placement bar: the item, its cost, the change it would make to the
##   home's comfort ("Energy +12, Comfort +2"), a hint, and Rotate /
##   Cancel / Place (touch: tap a cell, then Place or tap the ghost again).
## - Selection bar: a placed item, its sell refund, Move / Rotate / Sell / Done.
##
## Display only: it reports presses through signals and [HomeDecorator]
## decides what happens. Item data comes from [HomeStore].
class_name FurnitureMenu
extends CanvasLayer

## A catalogue card was pressed.
signal item_chosen(item_id: String)
## Close (catalogue) or Done (selection bar) was pressed.
signal close_requested
## Placement bar buttons.
signal rotate_pressed
signal confirm_pressed
signal cancel_pressed
## Selection bar buttons.
signal move_pressed
signal turn_pressed
signal sell_pressed

## Same layer as the city's build menu (above the HUD, below toasts).
const MENU_LAYER: int = 11

## Furniture category id -> tab icon.
const CATEGORY_ICONS: Dictionary = {
	"seating": "sofa", "beds": "bed", "kitchen": "kitchen", "fun": "games", "decor": "lamp", "plants": "plant",
}

## Labels.
const CLOSE_TEXT: String = "Close"
const ROTATE_TEXT: String = "Rotate"
const CANCEL_TEXT: String = "Cancel"
const PLACE_TEXT: String = "Buy"
const PLACE_MOVE_TEXT: String = "Place"
const MOVE_TEXT: String = "Move"
const SELL_TEXT: String = "Sell"
const DONE_TEXT: String = "Done"
const BOOST_ENTRY: String = "%s +%d"
const DELTA_ENTRY: String = "%s %+d"
const NO_CHANGE_TEXT: String = "Home comfort won't change (already at the cap)."
const DELTA_PREFIX: String = "Home: "

## Need id -> display name (from data/needs.json).
var _need_names: Dictionary = {}

var _sheet: BottomSheet
var _catalogue: Catalogue
var _placement_bar: ActionBar
var _confirm_button: Button
var _selection_bar: ActionBar


func _ready() -> void:
	layer = MENU_LAYER
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_catalogue = Catalogue.new(Catalogue.TALL_CARD_SIZE.y)
	_placement_bar = _build_placement_bar()
	_selection_bar = _build_selection_bar()
	_sheet.add_panel(_catalogue, _catalogue.get_wanted_width)
	for bar: Control in [_placement_bar, _selection_bar]:
		_sheet.add_panel(bar, BottomSheet.bar_width)
	hide_all()
	EventBus.resources_changed.connect(_on_progress_changed.unbind(1))
	EventBus.city_level_changed.connect(_on_progress_changed.unbind(1))


## Gives the menu the need names for "Energy +20" texts and builds the tabs.
func setup(need_names: Dictionary) -> void:
	_need_names = need_names
	var most_cards: int = 1
	for category: Dictionary in HomeStore.get_categories():
		most_cards = maxi(most_cards, HomeStore.get_catalogue(String(category.get("id", ""))).size())
	_catalogue.setup(HomeStore.get_categories(), CATEGORY_ICONS, _create_cards, most_cards)
	_catalogue.add_tool("close", CLOSE_TEXT, close_requested.emit)
	_sheet.refit()


## True while any panel is visible.
func is_open() -> bool:
	return _catalogue.visible or _placement_bar.visible or _selection_bar.visible


## Hides every panel.
func hide_all() -> void:
	_catalogue.hide()
	_placement_bar.hide()
	_selection_bar.hide()


## Height in pixels the open panel covers at the bottom of the screen (0
## when none is open), so the camera can keep the ghost above it.
func get_covered_height() -> float:
	var top: float = INF
	for panel: Control in [_catalogue, _placement_bar, _selection_bar]:
		if panel.visible:
			top = minf(top, panel.get_global_rect().position.y)
	if top == INF:
		return 0.0
	return maxf(0.0, _catalogue.get_viewport_rect().size.y - top)


## Shows the catalogue on the last used tab (the first tab the first time).
func show_catalogue() -> void:
	if not _catalogue.visible: AudioManager.play("panel_open")
	hide_all()
	_catalogue.open()


## Shows the placement bar. [param delta] is the comfort change (need ->
## points) placing it would make; [param moving] means no cost (a move).
func show_placement(title: String, cost: Dictionary, delta: Dictionary, hint: String, can_confirm: bool, moving: bool) -> void:
	hide_all()
	_placement_bar.title.text = title
	_placement_bar.amounts.visible = not moving
	_placement_bar.amounts.set_amounts(cost, true)
	_set_delta_label(_placement_bar.detail, delta, not moving)
	_placement_bar.hint.text = hint
	_confirm_button.disabled = not can_confirm
	_confirm_button.text = PLACE_MOVE_TEXT if moving else PLACE_TEXT
	_placement_bar.show()


## Shows the selection bar for a placed item: its sell [param refund] and
## the comfort lost if it were sold ([param delta]).
func show_selection(title: String, refund: Dictionary, delta: Dictionary, hint: String) -> void:
	hide_all()
	_selection_bar.title.text = title
	_selection_bar.amounts.set_amounts(refund)
	_set_delta_label(_selection_bar.detail, delta, true)
	_selection_bar.hint.text = hint
	_selection_bar.show()


## "Energy +20, Comfort +3" for a definition's boosts (data order of needs).
func describe_boosts(boosts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for need: Variant in _need_names:
		if int(boosts.get(need, 0)) > 0:
			parts.append(BOOST_ENTRY % [String(_need_names[need]), int(boosts[need])])
	return ", ".join(parts)


# --- Catalogue -----------------------------------------------------------------------

func _create_cards(category_id: String) -> Array[Button]:
	var cards: Array[Button] = []
	for definition: Dictionary in HomeStore.get_catalogue(category_id):
		var item_id: String = String(definition.get("id", ""))
		var picture: ModelThumb = ModelThumb.new("furniture|" + item_id,
			PlaceholderArt.create_furniture.bind(definition, HomeStore.get_cell_size()), Catalogue.PICTURE_SIZE)
		cards.append(Catalogue.create_card(definition, picture, definition.get("cost", {}), HomeStore.is_unlocked(item_id),
			item_chosen.emit.bind(item_id), describe_boosts(definition.get("boosts", {})), definition.get("boosts", {})))
	return cards


func _on_progress_changed() -> void:
	if _catalogue.visible:
		_catalogue.refresh()


# --- Bars ----------------------------------------------------------------------------

func _build_placement_bar() -> ActionBar:
	var bar: ActionBar = ActionBar.new()
	bar.add_action(ROTATE_TEXT, "rotate", rotate_pressed.emit)
	bar.add_action(CANCEL_TEXT, "close", cancel_pressed.emit)
	_confirm_button = bar.add_action(PLACE_TEXT, "check", confirm_pressed.emit, &"AccentButton")
	return bar


func _build_selection_bar() -> ActionBar:
	var bar: ActionBar = ActionBar.new()
	bar.add_action(MOVE_TEXT, "move", move_pressed.emit)
	bar.add_action(ROTATE_TEXT, "rotate", turn_pressed.emit)
	bar.add_action(SELL_TEXT, "coins", sell_pressed.emit, &"DangerButton")
	bar.add_action(DONE_TEXT, "check", close_requested.emit)
	return bar


## "Home: Energy +12, Comfort +2" in green (red for losses).
func _set_delta_label(label: Label, delta: Dictionary, shown: bool) -> void:
	label.visible = shown
	if not shown:
		return
	if delta.is_empty():
		label.text = NO_CHANGE_TEXT
		label.add_theme_color_override("font_color", UiStyle.MUTED)
		return
	var parts: PackedStringArray = []
	var any_gain: bool = false
	for need: Variant in _need_names:
		if delta.has(need):
			parts.append(DELTA_ENTRY % [String(_need_names[need]), int(delta[need])])
			any_gain = any_gain or int(delta[need]) > 0
	label.text = DELTA_PREFIX + ", ".join(parts)
	label.add_theme_color_override("font_color", UiStyle.GAIN_TEXT if any_gain else UiStyle.NEGATIVE)

