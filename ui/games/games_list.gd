## The HUD's "Games" panel: every mini-game with its icon, where it is
## played, and what to do next - Play, Go (fly to the building), or Build
## its host first. The reliable way to find a game in a big city.
##
## Display only: it shows entries prepared by [GamesDirectory] (see
## [method GamesDirectory.get_entries]) and reports presses through
## signals; city.gd decides what happens. Sits just below the HUD on the
## right (full width on upright phones) and scrolls if the screen is short.
class_name GamesList
extends CanvasLayer

## "Go" was pressed for [param minigame_id] (fly to a host building).
signal go_pressed(minigame_id: String)
## The entry's main button: Play or Build (see GamesDirectory.Action).
signal action_pressed(minigame_id: String)
## The panel was closed.
signal closed

## Above the HUD (10), bottom panels (11) and the guide bubble / next-goal
## chip (12) - it is opened on purpose and closes on any world tap - but
## below toasts (20).
const LIST_LAYER: int = 13

## Layout in points: widest the panel gets, game icon, gap between rows and
## padding inside a row's strip.
const MAX_WIDTH: float = 440.0
## A list at least this share of the screen wide leaves no room beside it.
const FULL_WIDTH_SHARE: float = 0.8
const ICON_SIZE: float = 46.0
const ROW_GAP: float = 6.0
const ROW_PADDING: Vector2 = Vector2(8.0, 6.0)
## Narrowest the wrapping status line may get, so rows never collapse into
## a tall sliver before they have been laid out.
const STATUS_MIN_WIDTH: float = 90.0

## Texts.
const HEADER_TEXT: String = "Mini-games"
const CLOSE_TEXT: String = "Close"

var _panel: PanelContainer
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _top: float = 0.0


func _ready() -> void:
	layer = LIST_LAYER
	_panel = PanelContainer.new()
	add_child(_panel)
	var column: VBoxContainer = UiKit.column()
	_panel.add_child(column)
	var header: HBoxContainer = UiKit.row()
	column.add_child(header)
	header.add_child(UiIcons.create_rect("games", UiStyle.ICON_LARGE))
	var title: Label = UiKit.ellipsis(UiStyle.heading(HEADER_TEXT), &"HeaderMedium")
	header.add_child(title)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_rows = UiKit.column(ROW_GAP)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_rows.minimum_size_changed.connect(_fit_to_screen, CONNECT_DEFERRED)
	hide()
	get_viewport().size_changed.connect(_fit_to_screen)


## Shows (or refreshes) the list with [param entries] from
## [method GamesDirectory.get_entries].
func show_entries(entries: Array[Dictionary]) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		_rows.add_child(_build_row(entry))
	if not visible:
		AudioManager.play("panel_open")
	show()
	_fit_to_screen.call_deferred()


## Puts the panel's top edge at [param y] (just under the HUD).
func set_top(y: float) -> void:
	if is_equal_approx(y, _top):
		return
	_top = y
	if visible:
		_fit_to_screen()


## Bottom edge of the list while it covers the full width (upright phones),
## else 0; messages move below it.
func get_full_width_bottom() -> float:
	return _panel.get_global_rect().end.y if visible and _is_full_width() else 0.0


## Width the list takes at the right edge while there is room beside it,
## else 0; messages stay left of it.
func get_right_inset() -> float:
	if not visible or _is_full_width():
		return 0.0
	return _panel.get_viewport_rect().size.x - _panel.get_global_rect().position.x


func _is_full_width() -> bool:
	return _panel.size.x > _panel.get_viewport_rect().size.x * FULL_WIDTH_SHARE


## Hides the list and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _build_row(entry: Dictionary) -> PanelContainer:
	var id: String = String(entry["id"])
	var strip: PanelContainer = PanelContainer.new()
	strip.name = id
	var box: StyleBoxFlat = ThemeBuilder.flat(UiStyle.SURFACE_ALT, UiStyle.INSET_RADIUS)
	ThemeBuilder.set_padding(box, ROW_PADDING)
	strip.add_theme_stylebox_override(&"panel", box)
	var row: HBoxContainer = UiKit.row()
	strip.add_child(row)
	var icon: MinigameIcon = MinigameIcon.new()
	icon.minigame_id = id
	icon.state = entry["icon_state"]
	icon.custom_minimum_size = UiStyle.size(Vector2.ONE * ICON_SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts: VBoxContainer = UiKit.column(0.0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(texts)
	texts.add_child(UiKit.paragraph(String(entry["title"]), &"Strong"))
	var status: Label = UiKit.paragraph(String(entry["status"]), &"Caption")
	status.custom_minimum_size.x = UiStyle.px(STATUS_MIN_WIDTH)
	if entry["icon_state"] != MinigameIcon.State.PLAYABLE:
		status.add_theme_color_override("font_color", UiStyle.NEGATIVE)
	texts.add_child(status)
	if int(entry["host_count"]) > 0:
		var go_button: Button = UiKit.button(String(entry["go_text"]))
		go_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go_button.pressed.connect(go_pressed.emit.bind(id))
		row.add_child(go_button)
	if entry["action"] != GamesDirectory.Action.NONE:
		var is_play: bool = entry["action"] == GamesDirectory.Action.PLAY
		var action_button: Button = UiKit.button(String(entry["action_text"]), &"PlayButton" if is_play else &"AccentButton")
		action_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		action_button.disabled = not bool(entry["action_enabled"])
		action_button.pressed.connect(action_pressed.emit.bind(id))
		row.add_child(action_button)
	return strip


## Right-aligned under the HUD, at most [constant MAX_WIDTH] wide, and no
## taller than the space left (the rows scroll).
func _fit_to_screen() -> void:
	if not visible:
		return
	var screen: Vector2 = _panel.get_viewport_rect().size
	var margin: float = UiStyle.px(UiStyle.SCREEN_MARGIN)
	var full_width: float = screen.x - margin * 2.0
	var upright_phone: bool = screen.y > screen.x and not UiScale.is_roomy()
	var width: float = full_width if upright_phone else minf(UiStyle.px(MAX_WIDTH), full_width)
	var top: float = _top + UiStyle.px(UiStyle.TIGHT_GAP)
	# Wrapped texts only know their height at their final width.
	_scroll.custom_minimum_size = Vector2.ZERO
	_panel.size = Vector2(width, 0.0)
	var rows_height: float = _rows.get_combined_minimum_size().y
	var chrome: float = _panel.get_combined_minimum_size().y
	var room: float = screen.y - top - margin - chrome
	_scroll.custom_minimum_size.y = clampf(rows_height, 0.0, maxf(room, UiStyle.px(ICON_SIZE)))
	_panel.size = Vector2(width, 0.0)
	_panel.position = Vector2(screen.x - width - margin, top)

