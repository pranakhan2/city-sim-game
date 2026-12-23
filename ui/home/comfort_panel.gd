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

## Layout in points: column widths, bar width, padding and gaps.
const NAME_MIN_WIDTH: float = 54.0
const BAR_WIDTH: float = 74.0
const VALUE_MIN_WIDTH: float = 22.0
const RATING_MIN_WIDTH: float = 46.0
const DELTA_MIN_WIDTH: float = 28.0
const PANEL_PADDING: Vector2 = Vector2(12.0, 9.0)
const COLUMN_GAP: float = 6.0
const ROW_GAP: float = 3.0
const HEADING_ICON: float = 20.0

const TITLE_TEXT: String = "Home comfort"
## Icon, name, bar, points, rating, change.
const COLUMNS: int = 6

var _root: MarginContainer
var _grid: GridContainer
## Need id -> {"bar": ProgressBar, "value": Label, "rating": Label, "delta": Label}.
var _rows: Dictionary = {}


func _ready() -> void:
	layer = PANEL_LAYER
	_root = MarginContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.add_theme_constant_override("margin_left", UiStyle.pxi(UiStyle.SCREEN_MARGIN))
	_root.add_theme_constant_override("margin_bottom", UiStyle.pxi(UiStyle.SCREEN_MARGIN))
	add_child(_root)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ThemeBuilder.panel_box(PANEL_PADDING))
	_root.add_child(panel)
	var column: VBoxContainer = UiKit.column(ROW_GAP)
	panel.add_child(column)
	var heading: HBoxContainer = UiKit.row(COLUMN_GAP)
	column.add_child(heading)
	heading.add_child(UiIcons.create_rect("home", HEADING_ICON))
	heading.add_child(UiKit.label(TITLE_TEXT, &"Strong"))
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", UiStyle.pxi(COLUMN_GAP))
	_grid.add_theme_constant_override("v_separation", UiStyle.pxi(ROW_GAP))
	column.add_child(_grid)
	_ignore_mouse(_root)


## Builds one row per need (once). [param needs]: {"id", "name", "colour"}.
func set_need_rows(needs: Array[Dictionary]) -> void:
	for child: Node in _grid.get_children():
		child.queue_free()
	_rows.clear()
	for need: Dictionary in needs:
		var need_id: String = String(need.get("id", ""))
		_grid.add_child(UiIcons.create_rect(need_id, UiStyle.ICON_SMALL))
		_grid.add_child(_label(String(need.get("name", need_id)), &"Caption", NAME_MIN_WIDTH))
		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = UiStyle.size(Vector2(BAR_WIDTH, UiStyle.BAR))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.add_theme_stylebox_override("fill", ThemeBuilder.bar_box((need.get("colour", Color.GRAY) as Color).lightened(NeedMeter.FILL_LIGHTEN)))
		_grid.add_child(bar)
		var value: Label = _label("", &"SmallStrong", VALUE_MIN_WIDTH)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(value)
		var rating: Label = _label("", &"Caption", RATING_MIN_WIDTH)
		_grid.add_child(rating)
		var delta: Label = _label("", &"SmallStrong", DELTA_MIN_WIDTH)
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
		delta_label.add_theme_color_override("font_color", UiStyle.GAIN_TEXT if change > 0 else UiStyle.NEGATIVE)


## The screen rectangle the panel covers (pixels).
func get_covered_rect() -> Rect2:
	return _root.get_global_rect()


## Places the panel's top edge at [param y] pixels (under the HUD).
func set_top(y: float) -> void:
	_root.position = Vector2(0.0, y)


## The summary is information only: taps go through it to the room.
func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in control.get_children():
		if child is Control:
			_ignore_mouse(child)


func _label(text: String, variation: StringName, min_width: float) -> Label:
	var label: Label = UiKit.label(text, variation)
	label.custom_minimum_size.x = UiStyle.px(min_width)
	return label
