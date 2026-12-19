## "Home comfort" summary in the home interior: for each need, how much a
## rest at home restores now (a bar against the cap, the points, a word
## such as "Cosy") and, while the player is choosing an item, the change
## it would make (+6 in green, -4 in red).
##
## Display only: [HomeScene] fills it from [HomeComfort]. Sits at the top
## left, just under the HUD ([method set_top]).
class_name ComfortPanel
extends CanvasLayer

## Same layer as the HUD; it never overlaps the HUD bar.
const PANEL_LAYER: int = 10

const SCREEN_MARGIN: int = 12

## Row sizes.
const NAME_MIN_WIDTH: float = 104.0
const BAR_SIZE: Vector2 = Vector2(110, 16)
const VALUE_MIN_WIDTH: float = 44.0
const RATING_MIN_WIDTH: float = 78.0
const DELTA_MIN_WIDTH: float = 48.0
const ROW_FONT_SIZE: int = 20

## Tighter padding than the default theme panel.
const PANEL_PADDING: Vector2 = Vector2(16, 10)

const TITLE_TEXT: String = "Home comfort"
const GAIN_COLOUR: Color = Color(0.2, 0.55, 0.25)
const LOSS_COLOUR: Color = Color(0.8, 0.3, 0.2)

var _root: MarginContainer
var _grid: GridContainer
## Need id -> {"bar": ProgressBar, "value": Label, "rating": Label, "delta": Label}.
var _rows: Dictionary = {}


func _ready() -> void:
	layer = PANEL_LAYER
	_root = MarginContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for side: String in ["left", "right", "top", "bottom"]:
		_root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(_root)
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style: StyleBox = panel.get_theme_stylebox("panel")
	if base_style is StyleBoxFlat:
		var style: StyleBoxFlat = base_style.duplicate()
		style.content_margin_left = PANEL_PADDING.x
		style.content_margin_right = PANEL_PADDING.x
		style.content_margin_top = PANEL_PADDING.y
		style.content_margin_bottom = PANEL_PADDING.y
		panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var title: Label = Label.new()
	title.text = TITLE_TEXT
	column.add_child(title)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 2)
	column.add_child(_grid)
	_ignore_mouse(_root)


## Builds one row per need (once). [param needs]: {"id", "name", "colour"}.
func set_need_rows(needs: Array[Dictionary]) -> void:
	for child: Node in _grid.get_children():
		child.queue_free()
	_rows.clear()
	for need: Dictionary in needs:
		var need_id: String = String(need.get("id", ""))
		_grid.add_child(_label(String(need.get("name", need_id)), NAME_MIN_WIDTH))
		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = BAR_SIZE
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		var base: StyleBox = bar.get_theme_stylebox("fill")
		var fill: StyleBoxFlat = base.duplicate() if base is StyleBoxFlat else StyleBoxFlat.new()
		fill.bg_color = need.get("colour", Color.GRAY)
		bar.add_theme_stylebox_override("fill", fill)
		_grid.add_child(bar)
		var value: Label = _label("", VALUE_MIN_WIDTH)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(value)
		var rating: Label = _label("", RATING_MIN_WIDTH)
		_grid.add_child(rating)
		var delta: Label = _label("", DELTA_MIN_WIDTH)
		_grid.add_child(delta)
		_rows[need_id] = {"bar": bar, "value": value, "rating": rating, "delta": delta}
	_ignore_mouse(_grid)


## Updates every row. [param ratings]: need id -> {"amount": int,
## "rating": 0..1, "label": String}; [param delta]: need id -> change
## to preview (empty for none).
func show_comfort(ratings: Dictionary, delta: Dictionary) -> void:
	for need_id: Variant in _rows:
		var row: Dictionary = _rows[need_id]
		var entry: Dictionary = ratings.get(need_id, {})
		(row["bar"] as ProgressBar).value = float(entry.get("rating", 0.0))
		(row["value"] as Label).text = str(int(entry.get("amount", 0)))
		(row["rating"] as Label).text = String(entry.get("label", ""))
		var change: int = int(delta.get(need_id, 0))
		var delta_label: Label = row["delta"]
		delta_label.text = "%+d" % change if change != 0 else ""
		delta_label.add_theme_color_override("font_color", GAIN_COLOUR if change > 0 else LOSS_COLOUR)


## The screen rectangle the panel covers (pixels).
func get_covered_rect() -> Rect2:
	return _root.get_global_rect()


## Places the panel's top edge at [param y] pixels (under the HUD).
func set_top(y: float) -> void:
	_root.position = Vector2(0.0, maxf(0.0, y - SCREEN_MARGIN))


## The summary is information only: taps go through it to the room.
func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in control.get_children():
		if child is Control:
			_ignore_mouse(child)


func _label(text: String, min_width: float) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size.x = min_width
	label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
