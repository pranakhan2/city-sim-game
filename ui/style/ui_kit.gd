## Small ready-made pieces of the "Paper Town" interface, shared by the HUD,
## cards, dialogs and mini-games: text, icon buttons, buttons with a price,
## portraits, hearts, tags, section headings and dialog frames.
##
## Build a new screen from these and from the theme's type variations (see
## [ThemeBuilder]) and it will match the others. Sizes are in points
## ([method UiStyle.px] turns them into canvas units).
class_name UiKit
extends RefCounted

## Names of the parts inside a [method cost_button].
const CONTENT_NODE: NodePath = ^"Content"
const TITLE_NODE: NodePath = ^"Content/Title"

## Icon and text gap in buttons, tags and headings.
const INLINE_GAP: float = 6.0
## Space beside the content of a [method cost_button].
const COST_BUTTON_PADDING: float = 12.0
## How faint the price and icon of a button that can't be used get.
const DISABLED_ALPHA: float = 0.55
## Hearts in a full row, and how an empty one looks.
const MAX_HEARTS: int = 5
const EMPTY_HEART_TINT: Color = Color(0.7, 0.7, 0.78, 0.38)
const HEART_SIZE: float = 14.0
## Height of a section heading: sets it apart from the rows above it.
const SECTION_HEIGHT: float = 22.0


# --- Text ------------------------------------------------------------------------

## A label in one of the theme's text variations ("Strong", "Caption",
## "Overline", "Number", "HeaderMedium"... or "" for body text).
static func label(text: String, variation: StringName = &"") -> Label:
	var made: Label = Label.new()
	made.text = text.to_upper() if variation == &"Overline" else text
	made.theme_type_variation = variation
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A label that wraps to its container's width.
static func paragraph(text: String, variation: StringName = &"") -> Label:
	var made: Label = label(text, variation)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


## A label centred in its container.
static func centred(text: String, variation: StringName = &"") -> Label:
	var made: Label = label(text, variation)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return made


## A label that ends in "..." instead of growing past its container.
static func ellipsis(text: String, variation: StringName = &"") -> Label:
	var made: Label = label(text, variation)
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


# --- Buttons ---------------------------------------------------------------------

## A plain text button in theme variation [param variation].
static func button(text: String, variation: StringName = &"") -> Button:
	var made: Button = Button.new()
	made.text = text
	made.theme_type_variation = variation
	return made


## A button with an icon and text side by side in its middle. Change it with
## [method set_cost_button_text] and [method set_cost_button_enabled].
static func action_button(text: String, icon_name: String, variation: StringName = &"") -> Button:
	return cost_button(text, icon_name, {}, "", variation)


## A square touch-sized button holding only an icon.
static func icon_button(icon_name: String, tooltip: String, variation: StringName = &"GhostButton") -> Button:
	var made: Button = Button.new()
	made.theme_type_variation = variation
	made.icon = UiIcons.get_icon(icon_name)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.custom_minimum_size = Vector2.ONE * UiStyle.touch()
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.tooltip_text = tooltip
	return made


## Puts keyboard focus on [param control] (e.g. a dialog's main button).
## The focus ring stays hidden on touch devices, where it only looks odd.
static func focus(control: Control) -> void:
	control.grab_focus(DisplayServer.is_touchscreen_available())


## A button filled with [param content] (any controls that ignore the
## mouse), always large enough to hold it plus [param padding] points.
static func content_button(content: Control, variation: StringName, padding: Vector2) -> Button:
	var made: Button = Button.new()
	made.theme_type_variation = variation
	content.name = String(CONTENT_NODE)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset: Vector2 = UiStyle.size(padding)
	content.offset_left = inset.x
	content.offset_right = -inset.x
	content.offset_top = inset.y
	content.offset_bottom = -inset.y
	var fit: Callable = func() -> void:
		made.custom_minimum_size = (content.get_combined_minimum_size() + inset * 2.0).max(Vector2(0.0, UiStyle.touch()))
	content.minimum_size_changed.connect(fit)
	content.ready.connect(fit)
	return made


## A button showing an icon, a name and what it costs, all in one target.
## Any of [param icon_name], [param cost] and [param note] may be empty.
static func cost_button(text: String, icon_name: String, cost: Dictionary = {}, note: String = "", variation: StringName = &"") -> Button:
	var content: HBoxContainer = row(INLINE_GAP)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	if not icon_name.is_empty():
		content.add_child(UiIcons.create_rect(icon_name))
	var title: Label = label(text, &"Strong")
	title.name = "Title"
	title.add_theme_color_override(&"font_color", ThemeBuilder.button_text_colour(variation))
	content.add_child(title)
	if not cost.is_empty():
		var price: CostRow = CostRow.new()
		price.set_amounts(cost, true)
		content.add_child(price)
	if not note.is_empty():
		content.add_child(label(note, &"Caption"))
	var made: Button = content_button(content, variation, Vector2(COST_BUTTON_PADDING, 0.0))
	made.tooltip_text = text
	return made


## Changes the wording of a [method cost_button].
static func set_cost_button_text(made: Button, text: String) -> void:
	(made.get_node(TITLE_NODE) as Label).text = text
	made.tooltip_text = text


## Enables or greys out a [method cost_button].
static func set_cost_button_enabled(made: Button, enabled: bool) -> void:
	made.disabled = not enabled
	for part: Node in made.get_node(CONTENT_NODE).get_children():
		if part is Label:
			(part as Label).add_theme_color_override(&"font_color",
				ThemeBuilder.button_text_colour(made.theme_type_variation) if enabled else UiStyle.ON_DISABLED)
		elif part is Control:
			(part as Control).modulate.a = 1.0 if enabled else DISABLED_ALPHA


## A button with a big icon ([param icon_points]) over a small caption, at
## least [param points] large (HUD dock, action bars).
static func stacked_button(text: String, icon_name: String, variation: StringName, points: Vector2, icon_points: float = 30.0) -> Button:
	const EDGE: float = 4.0
	var made: Button = button(text, variation)
	made.icon = UiIcons.get_icon(icon_name)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	made.custom_minimum_size = UiStyle.size(points).max(Vector2.ONE * UiStyle.touch())
	made.add_theme_font_size_override(&"font_size", UiStyle.pxi(UiStyle.SMALL))
	made.add_theme_constant_override(&"icon_max_width", UiStyle.pxi(icon_points))
	made.add_theme_constant_override(&"h_separation", 0)
	for state: StringName in ThemeBuilder.BUTTON_STATES:
		var box: StyleBoxFlat = ThemeBuilder.button_box(variation, state)
		ThemeBuilder.set_padding(box, Vector2.ONE * EDGE)
		made.add_theme_stylebox_override(state, box)
	return made


# --- Pictures --------------------------------------------------------------------

## A resident's round portrait ([method UiIcons.get_portrait]).
static func portrait(texture: Texture2D, points: float) -> TextureRect:
	return UiIcons.create_texture_rect(texture, Vector2.ONE * points)


## A row of little hearts, [param filled] of them full.
static func hearts(filled: int, points: float = HEART_SIZE) -> HBoxContainer:
	var made: HBoxContainer = row(1.0)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for index: int in MAX_HEARTS:
		var heart: TextureRect = UiIcons.create_rect("heart", points)
		if index >= filled:
			heart.modulate = EMPTY_HEART_TINT
		made.add_child(heart)
	return made


## A slim progress bar from 0 to 1, [param width] points wide at least.
static func progress_bar(width: float, colour: Color = UiStyle.POSITIVE) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = UiStyle.size(Vector2(width, UiStyle.BAR))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if colour != UiStyle.POSITIVE:
		bar.add_theme_stylebox_override(&"fill", ThemeBuilder.bar_box(colour))
	return bar


## A line telling what is still missing: a warning sign and the reason.
static func missing_line(text: String) -> HBoxContainer:
	var made: HBoxContainer = row(INLINE_GAP)
	made.add_child(UiIcons.create_rect("warning", UiStyle.ICON_SMALL))
	var words: Label = paragraph(text, &"Caption")
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_color_override(&"font_color", UiStyle.INK)
	made.add_child(words)
	return made


## Removes and frees every child of [param parent].
static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# --- Structure -------------------------------------------------------------------

## A box container in the theme's spacing, or [param gap] points.
static func column(gap: float = UiStyle.GAP) -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_constant_override(&"separation", UiStyle.pxi(gap))
	return made


## See [method column].
static func row(gap: float = UiStyle.GAP) -> HBoxContainer:
	var made: HBoxContainer = HBoxContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_constant_override(&"separation", UiStyle.pxi(gap))
	return made


## Puts [param content] where a scroll area cuts things off at its edges:
## leaves room for the buttons' hard shadows and focus rings.
static func shadow_room(content: Control) -> MarginContainer:
	var made: MarginContainer = MarginContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var room: int = UiStyle.pxi(ThemeBuilder.FOCUS_GAP)
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		made.add_theme_constant_override(side, room)
	made.add_child(content)
	return made


## An empty control that takes up the spare width of a row.
static func spacer() -> Control:
	var made: Control = Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A hairline rule across a column.
static func divider() -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = UiStyle.HAIRLINE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = UiStyle.px(1.0)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## A section heading: icon (optional), small capitals and a trailing rule.
static func section(text: String, icon_name: String = "") -> HBoxContainer:
	var made: HBoxContainer = row(INLINE_GAP)
	if not icon_name.is_empty():
		made.add_child(UiIcons.create_rect(icon_name, UiStyle.ICON_SMALL))
	made.add_child(label(text, &"Overline"))
	made.add_child(divider())
	made.custom_minimum_size.y = UiStyle.px(SECTION_HEIGHT)
	return made


## A small rounded tag ("Joyful"), tinted with [param colour] if given.
static func tag(text: String, colour: Color = Color.TRANSPARENT) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var face: Color = UiStyle.tint(colour) if colour.a > 0.0 else UiStyle.SURFACE_ALT
	var box: StyleBoxFlat = ThemeBuilder.flat(face, UiStyle.INSET_RADIUS)
	ThemeBuilder.set_padding(box, Vector2(8.0, 1.0))
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words: Label = label(text, &"SmallStrong")
	words.name = "Text"
	panel.add_child(words)
	return panel


## Changes the wording and colour of a [method tag].
static func set_tag(made: PanelContainer, text: String, colour: Color) -> void:
	(made.get_node(^"Text") as Label).text = text
	(made.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color = UiStyle.tint(colour)


# --- Dialogs -----------------------------------------------------------------------

## The dark veil behind a dialog: covers the screen and swallows taps.
static func dim() -> ColorRect:
	var veil: ColorRect = ColorRect.new()
	veil.color = UiStyle.DIM
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	return veil


## A dialog's title: a tilted yellow label stuck over the panel's top edge.
## Add it as the first child of the dialog's column.
static func title_plate(text: String) -> TitlePlate:
	return TitlePlate.new(text)


## See [method title_plate].
class TitlePlate:
	extends Control

	## Tilt in radians, padding around the words, corner radius, room taken
	## inside the panel and how far above that room the plate's middle sits.
	const TILT: float = -0.035
	const PADDING: Vector2 = Vector2(18.0, 6.0)
	const CORNER: float = 5.0
	const ROOM: float = 16.0
	const LIFT: float = 16.0

	## The title (written in capitals).
	var text: String:
		set(value):
			text = UiStyle.heading(value)
			queue_redraw()

	var _plate: StyleBoxFlat = ThemeBuilder.outlined(UiStyle.PRIMARY, CORNER, UiStyle.SHADOW)

	func _init(title: String) -> void:
		text = title
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = UiStyle.px(ROOM)

	func _draw() -> void:
		var font: Font = UiStyle.font(UiStyle.Cut.TITLE)
		var font_size: int = UiStyle.pxi(UiStyle.TITLE)
		var padding: Vector2 = UiStyle.size(PADDING)
		var words: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		# Long titles shrink to the panel instead of running past the screen.
		var fit: float = minf(1.0, size.x / maxf(words.x + padding.x, 1.0))
		draw_set_transform(Vector2(size.x / 2.0, -UiStyle.px(LIFT)), TILT, Vector2.ONE * fit)
		var half: Vector2 = words / 2.0 + padding
		draw_style_box(_plate, Rect2(-half, half * 2.0))
		var baseline: float = (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
		draw_string(font, Vector2(-words.x / 2.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, UiStyle.INK)
