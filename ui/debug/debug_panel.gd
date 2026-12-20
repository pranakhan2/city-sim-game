## The debug panel: a tab per registered section, drawn from
## [member DebugMode.registry] (see [DebugRegistry]).
##
## Landscape: a column on the right edge. Portrait: a sheet over the lower
## part of the screen. The panel swallows every tap on it (nothing reaches
## the game underneath); the rest of the screen stays playable. Content
## scrolls; every control is at least 48 px tall. It keeps working while
## the game is paused or sped up: it processes always and refreshes on
## real time, not game time.
class_name DebugPanel
extends PanelContainer

## The close button was pressed.
signal close_requested

## Landscape: panel width (share of the screen, clamped).
const LANDSCAPE_WIDTH_RATIO: float = 0.42
const LANDSCAPE_MIN_WIDTH: float = 420.0
const LANDSCAPE_MAX_WIDTH: float = 560.0
## Portrait: share of the screen height the sheet covers.
const PORTRAIT_HEIGHT_RATIO: float = 0.62
## Gap from the screen / safe-area edge.
const EDGE_MARGIN: float = 8.0

## Smallest touch target.
const MIN_TARGET_HEIGHT: float = 48.0
## Text sizes (smaller than the game's, to fit more on screen).
const FONT_SIZE: int = 18
const TITLE_FONT_SIZE: int = 20
## Live values (INFO lines, toggles, sliders) are re-read this often.
const REFRESH_MSEC: int = 250

## Look.
const BACKGROUND_COLOUR: Color = Color(0.1, 0.11, 0.16, 0.94)
const TEXT_COLOUR: Color = Color(0.95, 0.96, 1.0)
const CORNER_RADIUS: int = 12
const PADDING: float = 10.0
const ROW_GAP: int = 6

const TITLE_TEXT: String = "Debug"
const CLOSE_TEXT: String = "Close"
const EMPTY_TEXT: String = "Nothing here in this scene."

## Confirm buttons: how long the armed state lasts, and its text.
const CONFIRM_SECONDS: float = 3.0
const CONFIRM_TEXT: String = "Tap again: %s"

var _tabs: HFlowContainer
var _scroll: ScrollContainer
var _content: VBoxContainer
var _tab_group: ButtonGroup = ButtonGroup.new()
var _current_title: String = ""
## Rebuilt content needs refreshing: [Callable] per live control.
var _refreshers: Array[Callable] = []
var _next_refresh_msec: int = 0
var _rebuild_queued: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", _make_style())
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", ROW_GAP)
	add_child(column)
	column.add_child(_build_header())
	_tabs = HFlowContainer.new()
	column.add_child(_tabs)
	column.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override(&"separation", ROW_GAP)
	_scroll.add_child(_content)
	get_viewport().size_changed.connect(_place)
	DebugMode.registry.changed.connect(_queue_rebuild)
	SceneRouter.scene_changed.connect(_queue_rebuild.unbind(1))
	_place()


func _process(_delta: float) -> void:
	if not visible:
		return
	var now: int = Time.get_ticks_msec()
	if now < _next_refresh_msec:
		return
	_next_refresh_msec = now + REFRESH_MSEC
	for refresher: Callable in _refreshers:
		refresher.call()


## Shows the panel, rebuilt for the current scene.
func open() -> void:
	show()
	_place()
	_rebuild()


## The tab currently shown ("" before the first open).
func get_current_section() -> String:
	return _current_title


## Switches to the tab titled [param title] (if it is offered here).
func show_section(title: String) -> void:
	_current_title = title
	_rebuild()


# --- Layout ------------------------------------------------------------------------

func _place() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	var safe: Rect2 = Rect2(Vector2(float(insets["left"]), float(insets["top"])),
		screen - Vector2(float(insets["left"]) + float(insets["right"]), float(insets["top"]) + float(insets["bottom"])))
	safe = safe.grow(-EDGE_MARGIN)
	if screen.y > screen.x:
		var height: float = safe.size.y * PORTRAIT_HEIGHT_RATIO
		position = Vector2(safe.position.x, safe.end.y - height)
		size = Vector2(safe.size.x, height)
	else:
		var width: float = clampf(screen.x * LANDSCAPE_WIDTH_RATIO, LANDSCAPE_MIN_WIDTH, LANDSCAPE_MAX_WIDTH)
		position = Vector2(safe.end.x - width, safe.position.y)
		size = Vector2(width, safe.size.y)


func _build_header() -> HBoxContainer:
	var header: HBoxContainer = HBoxContainer.new()
	var title: Label = make_label(TITLE_TEXT)
	title.add_theme_font_size_override(&"font_size", TITLE_FONT_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = make_button(CLOSE_TEXT, close_requested.emit)
	close_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(close_button)
	return header


# --- Building the content -----------------------------------------------------------

func _queue_rebuild() -> void:
	if visible and not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var sections: Array[DebugRegistry.Section] = DebugMode.registry.get_visible_sections()
	if sections.is_empty():
		_current_title = ""
	elif sections.filter(func(s: DebugRegistry.Section) -> bool: return s.title == _current_title).is_empty():
		_current_title = sections[0].title
	_rebuild_tabs(sections)
	_rebuild_content(DebugMode.registry.get_section(_current_title) if not _current_title.is_empty() else null)


func _rebuild_tabs(sections: Array[DebugRegistry.Section]) -> void:
	_clear(_tabs)
	for section: DebugRegistry.Section in sections:
		var tab: Button = make_button(section.title, show_section.bind(section.title))
		tab.autowrap_mode = TextServer.AUTOWRAP_OFF
		tab.toggle_mode = true
		tab.button_group = _tab_group
		tab.set_pressed_no_signal(section.title == _current_title)
		_tabs.add_child(tab)


func _rebuild_content(section: DebugRegistry.Section) -> void:
	_clear(_content)
	_refreshers.clear()
	if section == null:
		_content.add_child(make_label(EMPTY_TEXT))
		return
	for entry: DebugRegistry.Entry in section.entries:
		_content.add_child(_build_entry(entry))
	if section.builder.is_valid():
		section.builder.call(_content)
	_scroll.scroll_vertical = 0
	for refresher: Callable in _refreshers:
		refresher.call()


func _build_entry(entry: DebugRegistry.Entry) -> Control:
	match entry.kind:
		DebugRegistry.Kind.TOGGLE:
			return _build_toggle(entry)
		DebugRegistry.Kind.SLIDER:
			return _build_slider(entry)
		DebugRegistry.Kind.INFO:
			return _build_info(entry)
		_:
			return make_button(entry.label, entry.callable)


func _build_toggle(entry: DebugRegistry.Entry) -> CheckButton:
	var check: CheckButton = CheckButton.new()
	check.text = entry.label
	check.custom_minimum_size.y = MIN_TARGET_HEIGHT
	check.add_theme_font_size_override(&"font_size", FONT_SIZE)
	check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check.toggled.connect(func(pressed: bool) -> void: entry.callable.call(pressed))
	_refreshers.append(func() -> void: check.set_pressed_no_signal(bool(entry.getter.call())))
	return check


func _build_slider(entry: DebugRegistry.Entry) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var caption: Label = make_label(entry.label)
	box.add_child(caption)
	var slider: HSlider = HSlider.new()
	slider.min_value = entry.min_value
	slider.max_value = entry.max_value
	slider.step = entry.step
	slider.custom_minimum_size.y = MIN_TARGET_HEIGHT
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(slider)
	var update_caption: Callable = func(value: float) -> void:
		caption.text = "%s: %s" % [entry.label, _format_number(value)]
	# Apply when the finger lets go (or a key / wheel changes it), so a drag
	# does not fire dozens of expensive changes.
	slider.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			entry.callable.call(slider.value))
	slider.value_changed.connect(func(value: float) -> void:
		update_caption.call(value)
		if not slider.has_meta(&"dragging"):
			entry.callable.call(value))
	slider.drag_started.connect(func() -> void: slider.set_meta(&"dragging", true))
	slider.drag_ended.connect(func(_changed: bool) -> void: slider.remove_meta(&"dragging"), CONNECT_DEFERRED)
	_refreshers.append(func() -> void:
		if slider.has_meta(&"dragging"):
			return
		var value: float = float(entry.getter.call())
		slider.set_value_no_signal(value)
		update_caption.call(value))
	return box


func _build_info(entry: DebugRegistry.Entry) -> Label:
	var label: Label = make_label(entry.label)
	_refreshers.append(func() -> void:
		label.text = "%s: %s" % [entry.label, String(entry.getter.call())] if not entry.label.is_empty() else String(entry.getter.call()))
	return label


func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


# --- Shared widgets (also for section builders) --------------------------------------

## A 48 px button with the panel's text size calling [param on_pressed]().
## Its text wraps, so give it the full width (a VBoxContainer row); for
## buttons side by side use [method make_button_row].
static func make_button(text: String, on_pressed: Callable) -> Button:
	var button: Button = _styled_button(text)
	button.pressed.connect(func() -> void: on_pressed.call())
	return button


static func _styled_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = MIN_TARGET_HEIGHT
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button


## A wrapping label in the panel's text style.
static func make_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	label.add_theme_color_override(&"font_color", TEXT_COLOUR)
	return label


## A row of equally wide buttons: [param buttons] is an array of
## [code][text, callable][/code] pairs.
static func make_button_row(buttons: Array) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	for pair: Variant in buttons:
		var button: Button = make_button(String(pair[0]), pair[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(button)
	return row


## A button for destructive actions: the first tap arms it ("Tap again to
## ..."), a second tap within [constant CONFIRM_SECONDS] runs
## [param on_confirmed](). Touch friendly, unlike a pop-up dialog.
static func make_confirm_button(text: String, on_confirmed: Callable) -> Button:
	var button: Button = _styled_button(text)
	# The timer is the button's child, so it can never fire after the button
	# is gone (the panel rebuilds its content on every scene change).
	var disarm_timer: Timer = Timer.new()
	disarm_timer.one_shot = true
	disarm_timer.wait_time = CONFIRM_SECONDS
	disarm_timer.ignore_time_scale = true
	disarm_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	disarm_timer.timeout.connect(func() -> void: button.text = text)
	button.add_child(disarm_timer)
	button.pressed.connect(func() -> void:
		if not disarm_timer.is_stopped():
			disarm_timer.stop()
			button.text = text
			on_confirmed.call()
			return
		button.text = CONFIRM_TEXT % text
		disarm_timer.start())
	return button


## A small heading inside a section.
static func make_heading(text: String) -> Label:
	var label: Label = make_label(text)
	label.add_theme_font_size_override(&"font_size", TITLE_FONT_SIZE)
	label.add_theme_color_override(&"font_color", Color(1.0, 0.8, 0.5))
	return label


## Live text for a section builder: adds a label to [param container] (the
## builder's container) whose text [param getter]() -> String is re-read a
## few times a second while the section is on screen.
static func add_live_label(container: Container, getter: Callable) -> Label:
	var label: Label = make_label(String(getter.call()))
	container.add_child(label)
	add_refresher(container, func() -> void: label.text = String(getter.call()))
	return label


## Calls [param refresher]() a few times a second while the section that
## [param container] belongs to is on screen (for live custom controls).
static func add_refresher(container: Node, refresher: Callable) -> void:
	var node: Node = container
	while node != null and not node is DebugPanel:
		node = node.get_parent()
	if node != null:
		(node as DebugPanel)._refreshers.append(refresher)


func _make_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BACKGROUND_COLOUR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(PADDING)
	return style


static func _format_number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.2f" % value
