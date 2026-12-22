## Small ready-made UI pieces shared by the HUD, cards and dialogs, drawn
## to suit the current [UiStyle] look: icon buttons, text, portraits,
## title plates, buttons with a price, heart rows and dividers.
class_name UiKit
extends RefCounted


## A label in one of the theme's text variations ("Strong", "Caption",
## "Overline", "Number", "HeaderMedium"... or "" for body text).
static func label(text: String, variation: StringName = &"") -> Label:
	var made: Label = Label.new()
	made.text = UiStyle.overline(text) if variation == &"Overline" else text
	made.theme_type_variation = variation
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A label that wraps to its container's width.
static func paragraph(text: String, variation: StringName = &"") -> Label:
	var made: Label = label(text, variation)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


## A square 44 pt button holding only an icon.
static func icon_button(icon_name: String, tooltip: String, variation: StringName = &"GhostButton") -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = variation
	button.icon = UiIcons.get_icon(icon_name)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2.ONE * UiStyle.TOUCH
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = tooltip
	return button


## Gives [param button] an icon tinted to match its text.
static func set_button_icon(button: Button, icon_name: String, kind: String = "secondary", points: int = 20) -> void:
	var tint: Color = Color.TRANSPARENT
	var amber: Color = Color.TRANSPARENT
	if UiStyle.is_lantern() and kind in ["primary", "play"]:
		tint = ThemeBuilder.button_text_colour(kind)
		amber = tint
	button.icon = UiIcons.get_icon(icon_name, tint, amber)
	button.add_theme_constant_override(&"icon_max_width", points)


## A button showing an icon, a name and what it costs, all in one target.
static func cost_button(text: String, icon_name: String, cost: Dictionary, note: String = "", variation: StringName = &"") -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = variation
	button.tooltip_text = text
	var kind: String = {&"AccentButton": "primary", &"PlayButton": "play"}.get(variation, "secondary")
	var on: Color = ThemeBuilder.button_text_colour(kind)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Content"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	if not icon_name.is_empty():
		row.add_child(UiIcons.create_rect(icon_name, 20, on if UiStyle.is_lantern() and kind != "secondary" else Color.TRANSPARENT))
	var title: Label = label(text, &"Strong")
	title.add_theme_color_override(&"font_color", on)
	title.name = "Title"
	row.add_child(title)
	if not cost.is_empty():
		var price: CostRow = CostRow.new()
		price.set_amounts(cost, true)
		price.name = "Price"
		row.add_child(price)
	if not note.is_empty():
		row.add_child(label(note, &"Caption"))
	button.add_child(row)
	var fit: Callable = func() -> void:
		button.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + 24.0, UiStyle.TOUCH)
	row.minimum_size_changed.connect(fit)
	row.ready.connect(fit)
	return button


## A button with a centred icon and text (no price).
static func action_button(text: String, icon_name: String, variation: StringName = &"") -> Button:
	return cost_button(text, icon_name, {}, "", variation)


## Enables or greys out a [method cost_button].
static func set_cost_button_enabled(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	var kind: String = {&"AccentButton": "primary", &"PlayButton": "play"}.get(button.theme_type_variation, "secondary")
	for part: Node in button.get_node("Content").get_children():
		if part is Label:
			part.add_theme_color_override(&"font_color", ThemeBuilder.button_text_colour(kind) if enabled else UiStyle.colour("on_disabled"))
		elif part is TextureRect and UiStyle.is_lantern():
			part.texture = UiIcons.get_icon(part.get_meta(&"icon", "star"), ThemeBuilder.button_text_colour(kind) if enabled and kind != "secondary" else Color.TRANSPARENT)
			part.modulate.a = 1.0 if enabled else 0.55
		elif part is Control:
			part.modulate.a = 1.0 if enabled else 0.55


## A resident's round portrait.
static func portrait(clothes: Color, hair: Color, long_hair: bool, points: float) -> TextureRect:
	var rect: TextureRect = UiIcons.create_rect("star", points)
	rect.texture = UiIcons.get_portrait(clothes, hair, long_hair)
	return rect


## Five little hearts, [param filled] of them full.
static func hearts(filled: int, points: float = 13.0) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for index: int in 5:
		var heart: TextureRect = UiIcons.create_rect("heart_on" if index < filled else "heart", points)
		if index >= filled:
			heart.modulate = Color(0.7, 0.7, 0.78, 0.38)
		row.add_child(heart)
	return row


## A hairline divider ([param vertical] or horizontal).
static func divider(vertical: bool = false) -> Control:
	var line: ColorRect = ColorRect.new()
	line.color = UiStyle.colour("line")
	if not UiStyle.is_lantern():
		line.color = Color(UiStyle.colour("line"), 0.14 if UiStyle.is_paper() else 0.6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		line.custom_minimum_size = Vector2(1, 20)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		line.custom_minimum_size = Vector2(0, 1)
	return line


## A section heading: icon, small caps text and (lantern) a trailing rule.
static func section(text: String, icon_name: String = "") -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	if not icon_name.is_empty():
		row.add_child(UiIcons.create_rect(icon_name, 18))
	row.add_child(label(text, &"Overline"))
	var rule: Control = divider()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)
	return row


## A small rounded tag ("Joyful", "Foodie").
static func tag(text: String, icon_name: String = "", role: String = "") -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = ThemeBuilder.flat(UiStyle.colour("surface_alt"), 6 if UiStyle.is_paper() else (12 if UiStyle.is_toybox() else 3))
	if not role.is_empty() and not UiStyle.is_lantern():
		box.bg_color = UiStyle.colour(role).lerp(UiStyle.colour("surface"), 0.68)
	if UiStyle.is_lantern():
		box.border_color = UiStyle.colour("line")
		box.set_border_width_all(1)
	box.content_margin_left = 7
	box.content_margin_right = 9
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	panel.add_child(row)
	if not icon_name.is_empty():
		row.add_child(UiIcons.create_rect(icon_name, 15))
	var text_label: Label = label(text, &"Strong")
	text_label.name = "Text"
	text_label.add_theme_font_size_override(&"font_size", UiStyle.text_size("small"))
	row.add_child(text_label)
	return panel


## A dialog's title: a tilted label stuck over the panel's top edge
## (paper), big soft lettering (toybox) or a title between two rules with
## a small diamond (lantern).
static func title_plate(text: String) -> Control:
	return TitlePlate.new(text)


## See [method title_plate].
class TitlePlate:
	extends Control

	const PAPER_TILT: float = -0.035
	const PAPER_OVERLAP: float = 30.0

	var _text: String

	func _init(text: String) -> void:
		_text = UiStyle.heading(text)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = {UiStyle.Look.PAPER: 18.0, UiStyle.Look.TOYBOX: 40.0, UiStyle.Look.LANTERN: 40.0}[UiStyle.look]

	func _draw() -> void:
		var font: Font = UiStyle.font("title")
		var points: int = UiStyle.text_size("title") + (0 if not UiStyle.is_toybox() else 3)
		var width: float = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var middle: Vector2 = size / 2.0
		match UiStyle.look:
			UiStyle.Look.PAPER:
				draw_set_transform(Vector2(middle.x, -PAPER_OVERLAP + 14.0), PAPER_TILT)
				var plate: StyleBoxFlat = ThemeBuilder.flat(UiStyle.colour("primary"), 5)
				plate.border_color = UiStyle.colour("line")
				plate.set_border_width_all(2)
				plate.shadow_color = UiStyle.colour("line")
				plate.shadow_size = 1
				plate.shadow_offset = Vector2(2, 2)
				draw_style_box(plate, Rect2(-width / 2.0 - 18.0, -19.0, width + 36.0, 38.0))
				draw_string(font, Vector2(-width / 2.0, 8.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, UiStyle.colour("ink"))
			UiStyle.Look.TOYBOX:
				# The dialog's coloured lid: fills the panel's top, over its padding.
				var side: float = UiStyle.metric("pad") + 4.0
				var top: float = UiStyle.metric("pad") + 2.0
				var lid: Rect2 = Rect2(-side, -top, size.x + side * 2.0, size.y + top - 6.0)
				var radius: int = UiStyle.metric("panel_radius")
				for part: Array in [[Color("#4d3bc0"), 0.0], [UiStyle.colour("play"), -4.0]]:
					var box: StyleBoxFlat = ThemeBuilder.flat(part[0], radius)
					box.corner_radius_bottom_left = 0
					box.corner_radius_bottom_right = 0
					draw_style_box(box, Rect2(lid.position, lid.size + Vector2(0, part[1])))
				var at: Vector2 = Vector2(middle.x - width / 2.0, lid.get_center().y + 6.0)
				draw_string_outline(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 1, Color.WHITE)
				draw_string(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.WHITE)
			_:
				var gold: Color = UiStyle.colour("primary")
				draw_string(font, Vector2(middle.x - width / 2.0, middle.y + 5.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, UiStyle.colour("ink"))
				var y: float = size.y - 4.0
				var reach: float = minf(size.x * 0.32, 110.0)
				draw_line(Vector2(middle.x - reach, y), Vector2(middle.x - 9, y), Color(gold, 0.6), 1.0, true)
				draw_line(Vector2(middle.x + 9, y), Vector2(middle.x + reach, y), Color(gold, 0.6), 1.0, true)
				draw_colored_polygon([Vector2(middle.x - 4, y), Vector2(middle.x, y - 4), Vector2(middle.x + 4, y), Vector2(middle.x, y + 4)], gold)
