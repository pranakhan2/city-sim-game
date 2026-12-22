## Builds the game's shared UI Theme for the current [UiStyle] look.
##
## This script is the readable source of truth for the look of the UI;
## [code]ui/theme/main_theme.tres[/code] is generated from it and set as the
## project-wide theme, so every Control - menus, HUD, mini-games - picks it
## up automatically. Colours, sizes and spacing come from [UiStyle]; this
## file only decides which boxes each control is made of.
##
## Button hierarchy: plain Button = quiet secondary; "AccentButton" = the
## one primary action; "PlayButton" = anything that starts a mini-game;
## "GhostButton" = no box (close, minimise); "TabButton" = tabs;
## "TileButton" = catalogue cards.
class_name ThemeBuilder
extends RefCounted

## Where the generated theme is saved.
const OUTPUT_PATH: String = "res://ui/theme/main_theme.tres"

const BUTTON_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]
const FONT_STATES: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]
## Horizontal / vertical padding inside buttons; with 15 pt text this makes
## them 44 pt tall, exactly the smallest comfortable touch target.
const BUTTON_PADDING: Vector2 = Vector2(16, 11)
## Panel padding and gap used by screens that size themselves by hand.
const PANEL_PADDING: int = 20
const CONTAINER_SEPARATION: int = 8
## Height of a dialog's title bar (drawn above its content).
const DIALOG_TITLE_HEIGHT: int = 44
const DIALOG_FRAME_MARGIN: int = 4


## Creates the Theme in memory.
static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = UiStyle.text_size("body")
	theme.default_font = UiStyle.font("body")
	_add_label_styles(theme)
	_add_buttons(theme)
	_add_panels(theme)
	_add_progress_bars(theme)
	_add_sliders(theme)
	_add_toggles(theme)
	_add_dialogs(theme)
	for container: StringName in [&"VBoxContainer", &"HBoxContainer"]:
		theme.set_constant(&"separation", container, UiStyle.metric("gap"))
	for axis: StringName in [&"h_separation", &"v_separation"]:
		theme.set_constant(axis, &"HFlowContainer", UiStyle.metric("gap"))
		theme.set_constant(axis, &"GridContainer", UiStyle.metric("gap"))
	return theme


## Builds the Theme and writes it to [constant OUTPUT_PATH].
static func build_and_save() -> Error:
	return ResourceSaver.save(build(), OUTPUT_PATH)


# --- Labels -----------------------------------------------------------------------

static func _add_label_styles(theme: Theme) -> void:
	var ink: Color = UiStyle.colour("ink")
	theme.set_color(&"font_color", &"Label", ink)
	theme.set_color(&"default_color", &"RichTextLabel", ink)
	theme.set_constant(&"line_spacing", &"Label", 1)
	_label(theme, &"HeaderLarge", "title", "display", ink)
	_label(theme, &"HeaderMedium", "title", "title", ink)
	_label(theme, &"Strong", "strong", "body", ink)
	_label(theme, &"Number", "number", "number", ink)
	_label(theme, &"Caption", "body", "small", UiStyle.colour("muted"))
	_label(theme, &"Overline", "overline", "overline", UiStyle.colour("overline"))


static func _label(theme: Theme, variation: StringName, font_role: String, size_role: String, colour: Color) -> void:
	theme.set_type_variation(variation, &"Label")
	theme.set_font(&"font", variation, UiStyle.font(font_role))
	theme.set_font_size(&"font_size", variation, UiStyle.text_size(size_role))
	theme.set_color(&"font_color", variation, colour)
	if UiStyle.is_toybox() and font_role in ["title", "number"]:
		# See UiStyle.set_text: a same-coloured outline rounds the letters.
		theme.set_color(&"font_outline_color", variation, colour)
		theme.set_constant(&"outline_size", variation, 1)


# --- Buttons ----------------------------------------------------------------------

static func _add_buttons(theme: Theme) -> void:
	_button(theme, &"Button", "secondary")
	_button(theme, &"AccentButton", "primary")
	_button(theme, &"SecondaryButton", "secondary")
	_button(theme, &"PlayButton", "play")
	_button(theme, &"DangerButton", "danger")
	_button(theme, &"GhostButton", "ghost")
	_button(theme, &"TabButton", "tab")
	_button(theme, &"TileButton", "tile")


static func _button(theme: Theme, type_name: StringName, kind: String) -> void:
	if type_name != &"Button":
		theme.set_type_variation(type_name, &"Button")
	for state: StringName in BUTTON_STATES:
		theme.set_stylebox(state, type_name, button_box(kind, state))
	theme.set_stylebox(&"focus", type_name, _focus_ring())
	theme.set_font(&"font", type_name, UiStyle.font("strong"))
	theme.set_font_size(&"font_size", type_name, UiStyle.text_size("body"))
	theme.set_constant(&"h_separation", type_name, 7)
	theme.set_constant(&"icon_max_width", type_name, 22)
	for colour_name: StringName in FONT_STATES:
		theme.set_color(colour_name, type_name, button_text_colour(kind, colour_name in [&"font_pressed_color", &"font_hover_pressed_color"]))
	theme.set_color(&"font_disabled_color", type_name, UiStyle.colour("on_disabled"))
	theme.set_color(&"icon_disabled_color", type_name, Color(1, 1, 1, 0.45))


## Text (and line icon) colour on a button of [param kind].
static func button_text_colour(kind: String, on: bool = false) -> Color:
	match kind:
		"primary":
			return UiStyle.colour("on_primary")
		"play":
			return UiStyle.colour("on_play")
		"danger":
			return UiStyle.colour("negative")
		"tab":
			if UiStyle.is_lantern():
				return UiStyle.colour("primary") if on else UiStyle.colour("muted")
			if UiStyle.is_toybox():
				return UiStyle.colour("on_play") if on else UiStyle.colour("muted")
			return UiStyle.colour("ink")
	return UiStyle.colour("ink")


## The box of a [param kind] button ("primary", "play", "secondary",
## "danger", "ghost", "tab", "tile") in [param state].
static func button_box(kind: String, state: StringName) -> StyleBox:
	var box: StyleBox
	match UiStyle.look:
		UiStyle.Look.PAPER:
			box = _paper_button(kind, state)
		UiStyle.Look.TOYBOX:
			box = _toy_button(kind, state)
		_:
			box = _lantern_button(kind, state)
	var padding: Vector2 = BUTTON_PADDING
	if kind == "tab":
		padding = Vector2(12, 11)
	elif kind == "tile":
		padding = Vector2(6, 6)
	elif kind == "ghost":
		padding = Vector2(8, 8)
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	return box


static func _face_colour(kind: String, state: StringName) -> Color:
	var colour: Color = UiStyle.colour("surface")
	match kind:
		"primary":
			colour = UiStyle.colour("primary")
		"play":
			colour = UiStyle.colour("play")
	if state == &"disabled":
		return UiStyle.colour("disabled")
	return colour.lightened(0.15) if state == &"hover" else colour


## Paper: an ink-outlined sticker with a hard offset shadow; pressing it
## pushes the sticker down onto its shadow.
static func _paper_button(kind: String, state: StringName) -> StyleBox:
	var pressed: bool = state in [&"pressed", &"hover_pressed"]
	var radius: int = UiStyle.metric("card_radius") if kind == "tile" else UiStyle.metric("button_radius")
	if kind == "ghost":
		var ghost: StyleBoxFlat = flat(UiStyle.colour("surface_alt"), radius)
		ghost.draw_center = state != &"normal" and state != &"disabled"
		return ghost
	if kind == "tab":
		var tab: StyleBoxFlat = flat(UiStyle.colour("primary") if pressed else UiStyle.colour("surface_alt"), radius)
		tab.border_color = UiStyle.colour("line")
		tab.set_border_width_all(2 if pressed else 0)
		tab.draw_center = pressed or state == &"hover"
		return tab
	var box: StyleBoxFlat = flat(_face_colour(kind, state), radius)
	box.border_color = UiStyle.colour("line")
	box.set_border_width_all(2)
	if state == &"disabled":
		box.border_color = UiStyle.colour("on_disabled")
	elif pressed:
		box.expand_margin_top = -2
		box.expand_margin_bottom = 2
	else:
		_hard_shadow(box, 2 if kind != "tile" else 2)
	return box


## Toybox: a moulded pill - darker lip below, coloured face, soft highlight.
static func _toy_button(kind: String, state: StringName) -> StyleBox:
	var pressed: bool = state in [&"pressed", &"hover_pressed"]
	var radius: int = UiStyle.metric("card_radius") if kind == "tile" else UiStyle.metric("button_radius")
	if kind == "ghost":
		var ghost: StyleBoxFlat = flat(UiStyle.colour("surface_alt"), radius)
		ghost.draw_center = state != &"disabled"
		return ghost
	if kind == "tab":
		var tab: StyleBoxFlat = flat(UiStyle.colour("play") if pressed else UiStyle.colour("surface_alt"), radius)
		tab.draw_center = pressed or state == &"hover"
		return tab
	var face_colour: Color = _face_colour(kind, state)
	var strong: bool = kind in ["primary", "play"] and state != &"disabled"
	if not strong and state != &"disabled":
		face_colour = Color.WHITE if kind == "tile" else UiStyle.colour("surface_alt")
	var lip: Color = face_colour.darkened(0.28) if strong else Color("#c9bbe8")
	if state == &"disabled":
		lip = Color("#c7c0d4")
	var layered: LayeredStyleBox = LayeredStyleBox.new()
	layered.add_layer(flat(lip, radius))
	var drop: float = 2.0 if pressed else 0.0
	var lip_height: float = 4.0 if strong else 3.0
	layered.add_layer(flat(face_colour, radius), Vector4(0, drop, 0, lip_height - drop))
	if strong:
		# A thin rim of light along the top edge, like moulded plastic.
		var rim: StyleBoxFlat = flat(Color.WHITE, radius)
		rim.draw_center = false
		rim.border_color = Color(1, 1, 1, 0.42)
		rim.border_width_top = 2
		layered.add_layer(rim, Vector4(3, 2 + drop, 3, lip_height + 2 - drop))
	return layered


## Lantern: amber and mint fills only for the actions that matter; every
## other button is a hairline outline on the glass.
static func _lantern_button(kind: String, state: StringName) -> StyleBox:
	var pressed: bool = state in [&"pressed", &"hover_pressed"]
	var radius: int = UiStyle.metric("button_radius")
	if kind == "ghost":
		var ghost: StyleBoxFlat = flat(UiStyle.colour("surface_alt"), radius)
		ghost.draw_center = state in [&"hover", &"pressed"]
		return ghost
	if kind == "tab":
		var tab: StyleBoxFlat = flat(Color.TRANSPARENT, 0)
		tab.draw_center = false
		tab.border_color = UiStyle.colour("primary")
		tab.border_width_bottom = 2 if pressed else 0
		return tab
	if kind in ["primary", "play"] and state != &"disabled":
		var solid: StyleBoxFlat = flat(_face_colour(kind, state), radius)
		if pressed:
			solid.bg_color = solid.bg_color.darkened(0.12)
		return solid
	var box: StyleBoxFlat = flat(UiStyle.colour("surface_alt"), radius)
	box.border_color = UiStyle.colour("line")
	box.set_border_width_all(1)
	if state == &"disabled":
		box.border_color.a *= 0.45
		box.bg_color = UiStyle.colour("disabled")
	elif state != &"normal":
		box.border_color = UiStyle.colour("primary")
	return box


static func _focus_ring() -> StyleBox:
	var ring: StyleBoxFlat = flat(Color.TRANSPARENT, UiStyle.metric("button_radius") + 3)
	ring.draw_center = false
	ring.border_color = UiStyle.colour("play") if not UiStyle.is_lantern() else UiStyle.colour("ink")
	ring.set_border_width_all(2)
	ring.set_expand_margin_all(4)
	return ring


# --- Panels -----------------------------------------------------------------------

static func _add_panels(theme: Theme) -> void:
	var pad: int = UiStyle.metric("pad")
	for type_name: StringName in [&"PanelContainer", &"Panel"]:
		theme.set_stylebox(&"panel", type_name, panel_box("panel", Vector2(pad, pad)))
	_panel_variation(theme, &"DialogPanel", panel_box("dialog", Vector2(pad + 4, pad + 2)))
	_panel_variation(theme, &"ChipPanel", panel_box("chip", Vector2(10, 4)))
	_panel_variation(theme, &"InsetPanel", panel_box("inset", Vector2(10, 8)))


static func _panel_variation(theme: Theme, variation: StringName, box: StyleBox) -> void:
	theme.set_type_variation(variation, &"PanelContainer")
	theme.set_stylebox(&"panel", variation, box)


## A panel background: "panel" (bottom sheets, bubbles), "dialog" (centred
## screens), "chip" (HUD) or "inset" (a quiet group inside a panel).
static func panel_box(kind: String, padding: Vector2) -> StyleBox:
	var box: StyleBox
	match UiStyle.look:
		UiStyle.Look.PAPER:
			box = _paper_panel(kind)
		UiStyle.Look.TOYBOX:
			box = _toy_panel(kind)
		_:
			box = _lantern_panel(kind)
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	return box


static func _paper_panel(kind: String) -> StyleBox:
	if kind == "inset":
		return flat(UiStyle.colour("surface_alt"), 6)
	var box: StyleBoxFlat = flat(UiStyle.colour("surface"), 8 if kind == "chip" else UiStyle.metric("panel_radius"))
	box.border_color = UiStyle.colour("line")
	box.set_border_width_all(2)
	_hard_shadow(box, 2 if kind == "chip" else 4)
	return box


static func _toy_panel(kind: String) -> StyleBox:
	if kind == "inset":
		return flat(UiStyle.colour("surface_alt"), 14)
	var radius: int = 20 if kind == "chip" else UiStyle.metric("panel_radius")
	var layered: LayeredStyleBox = LayeredStyleBox.new()
	var base: StyleBoxFlat = flat(Color("#cbbdea"), radius)
	base.shadow_color = Color(0.24, 0.14, 0.45, 0.28)
	base.shadow_size = 5 if kind == "chip" else 14
	base.shadow_offset = Vector2(0, 2 if kind == "chip" else 6)
	layered.add_layer(base)
	layered.add_layer(flat(UiStyle.colour("surface"), radius), Vector4(0, 0, 0, 3 if kind == "chip" else 5))
	return layered


static func _lantern_panel(kind: String) -> StyleBox:
	if kind == "inset":
		return flat(UiStyle.colour("surface_alt"), 4)
	var box: StyleBoxFlat = flat(UiStyle.colour("surface"), UiStyle.metric("panel_radius"))
	box.border_color = UiStyle.colour("line")
	box.set_border_width_all(1)
	box.shadow_color = Color(0.03, 0.1, 0.05, 0.2)
	box.shadow_size = 4 if kind == "chip" else 12
	box.shadow_offset = Vector2(0, 2 if kind == "chip" else 5)
	if kind != "dialog":
		return box
	box.bg_color.a = 0.97
	var layered: LayeredStyleBox = LayeredStyleBox.new()
	layered.add_layer(box)
	layered.ornament_colour = Color(UiStyle.colour("primary"), 0.55)
	return layered


# --- Bars, sliders, toggles -------------------------------------------------------

static func _add_progress_bars(theme: Theme) -> void:
	theme.set_stylebox(&"background", &"ProgressBar", bar_box(true, UiStyle.colour("track")))
	theme.set_stylebox(&"fill", &"ProgressBar", bar_box(false, UiStyle.colour("positive")))
	theme.set_color(&"font_color", &"ProgressBar", UiStyle.colour("ink"))


## The track ([param is_track]) or fill of a progress bar.
static func bar_box(is_track: bool, colour: Color) -> StyleBox:
	var radius: int = maxi(2, UiStyle.metric("bar") / 2)
	if UiStyle.is_paper():
		var paper: StyleBoxFlat = flat(colour, radius)
		paper.border_color = UiStyle.colour("line")
		paper.set_border_width_all(2)
		return paper
	if UiStyle.is_toybox() and not is_track:
		var layered: LayeredStyleBox = LayeredStyleBox.new()
		layered.add_layer(flat(colour.darkened(0.2), radius))
		layered.add_layer(flat(colour, radius), Vector4(0, 0, 0, 2))
		layered.add_layer(flat(Color(1, 1, 1, 0.4), 2), Vector4(6, 3, 6, 0), 0.25)
		return layered
	return flat(colour, radius)


static func _add_sliders(theme: Theme) -> void:
	var track: StyleBoxFlat = flat(UiStyle.colour("track"), 6)
	var filled: StyleBoxFlat = flat(UiStyle.colour("primary") if not UiStyle.is_toybox() else UiStyle.colour("play"), 6)
	var half: float = 2.0 if UiStyle.is_lantern() else 5.0
	for box: StyleBoxFlat in [track, filled]:
		box.content_margin_top = half
		box.content_margin_bottom = half
		if UiStyle.is_paper():
			box.border_color = UiStyle.colour("line")
			box.set_border_width_all(2)
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", filled)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	var knob: Texture2D = UiIcons.from_svg(_knob_svg())
	for icon_name: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		theme.set_icon(icon_name, &"HSlider", knob)


static func _knob_svg() -> String:
	var inner: String = "<circle cx='14' cy='14' r='10.5' fill='#fffdf6' stroke='#2b2440' stroke-width='2'/><circle cx='14' cy='14' r='3.2' fill='#ffc93c' stroke='#2b2440' stroke-width='1.6'/>"
	if UiStyle.is_toybox():
		inner = "<circle cx='14' cy='15.4' r='12' fill='#b7a7de'/><circle cx='14' cy='13.4' r='12' fill='#ffffff'/><circle cx='14' cy='13.4' r='5' fill='#6a55e6'/>"
	elif UiStyle.is_lantern():
		inner = "<circle cx='14' cy='14' r='11' fill='#f2b75c' fill-opacity='0.2'/><circle cx='14' cy='14' r='6.5' fill='#f2b75c'/><circle cx='14' cy='14' r='2.4' fill='#152d28'/>"
	return "<svg xmlns='http://www.w3.org/2000/svg' width='28' height='28' viewBox='0 0 28 28'>%s</svg>" % inner


static func _add_toggles(theme: Theme) -> void:
	for type_name: StringName in [&"CheckButton", &"CheckBox"]:
		for state: StringName in BUTTON_STATES:
			var empty: StyleBoxEmpty = StyleBoxEmpty.new()
			empty.content_margin_top = 8
			empty.content_margin_bottom = 8
			theme.set_stylebox(state, type_name, empty)
		for colour_name: StringName in FONT_STATES:
			theme.set_color(colour_name, type_name, UiStyle.colour("ink"))
		theme.set_font(&"font", type_name, UiStyle.font("body"))
		theme.set_constant(&"icon_max_width", type_name, 0)
		theme.set_constant(&"h_separation", type_name, 10)
	for on: bool in [false, true]:
		var texture: Texture2D = UiIcons.from_svg(_toggle_svg(on))
		for suffix: String in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
			theme.set_icon(StringName(("checked" if on else "unchecked") + suffix), &"CheckButton", texture)


static func _toggle_svg(on: bool) -> String:
	var x: float = 32.0 if on else 14.0
	var inner: String
	match UiStyle.look:
		UiStyle.Look.PAPER:
			inner = "<rect x='1.5' y='3' width='43' height='22' rx='11' fill='%s' stroke='#2b2440' stroke-width='2'/>" % ("#46d3b0" if on else "#e9ddc2")
			inner += "<circle cx='%s' cy='14' r='8.2' fill='#fffdf6' stroke='#2b2440' stroke-width='2'/>" % x
			if on:
				inner += "<path d='M28.4 14.2 L31 16.8 L35.6 11.4' fill='none' stroke='#2b2440' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/>"
		UiStyle.Look.TOYBOX:
			inner = "<rect x='1' y='2' width='44' height='24' rx='12' fill='%s'/><rect x='1' y='2' width='44' height='21' rx='10.5' fill='%s'/>" % (["#24996a", "#34c489"] if on else ["#c2b4e0", "#d3c7ec"])
			inner += "<circle cx='%s' cy='14.4' r='9.5' fill='#000000' fill-opacity='0.14'/><circle cx='%s' cy='12.6' r='9.5' fill='#ffffff'/>" % [x, x]
		_:
			inner = "<rect x='2' y='5' width='42' height='18' rx='9' fill='#f2b75c' fill-opacity='%s' stroke='%s' stroke-width='1.2'/>" % (["0.28", "#f2b75c"] if on else ["0.03", "#8a9a90"])
			inner += "<circle cx='%s' cy='14' r='5.6' fill='%s'/>" % [x + 2 if on else x - 2, "#f2b75c" if on else "#a6b5aa"]
	return "<svg xmlns='http://www.w3.org/2000/svg' width='46' height='28' viewBox='0 0 46 28'>%s</svg>" % inner


# --- Dialogs ----------------------------------------------------------------------

## Confirmation dialogs are embedded windows: "embedded_border" is the
## visible frame, grown upwards to hold the title bar; "panel" fills the
## content area with the same opaque colour.
static func _add_dialogs(theme: Theme) -> void:
	var fill: Color = UiStyle.colour("surface")
	fill.a = 1.0
	var pad: int = UiStyle.metric("pad")
	var content: StyleBoxFlat = flat(fill, 0)
	content.content_margin_left = pad
	content.content_margin_right = pad
	content.content_margin_bottom = pad
	content.content_margin_top = pad / 2.0
	content.set_expand_margin_all(2)
	theme.set_stylebox(&"panel", &"AcceptDialog", content)
	var frame: StyleBoxFlat = flat(fill, UiStyle.metric("panel_radius"))
	frame.border_color = UiStyle.colour("line")
	frame.set_border_width_all(UiStyle.metric("border"))
	if UiStyle.is_paper():
		_hard_shadow(frame, 4)
	frame.set_expand_margin_all(DIALOG_FRAME_MARGIN)
	frame.expand_margin_top = DIALOG_TITLE_HEIGHT + DIALOG_FRAME_MARGIN
	theme.set_stylebox(&"embedded_border", &"Window", frame)
	theme.set_stylebox(&"embedded_unfocused_border", &"Window", frame)
	theme.set_constant(&"title_height", &"Window", DIALOG_TITLE_HEIGHT)
	theme.set_font(&"title_font", &"Window", UiStyle.font("title"))
	theme.set_font_size(&"title_font_size", &"Window", UiStyle.text_size("title"))
	theme.set_color(&"title_color", &"Window", UiStyle.colour("ink"))
	theme.set_icon(&"close", &"Window", UiIcons.get_icon("close"))
	theme.set_icon(&"close_pressed", &"Window", UiIcons.get_icon("close"))
	theme.set_constant(&"close_h_offset", &"Window", 36)
	theme.set_constant(&"close_v_offset", &"Window", 38)


# --- Helpers ----------------------------------------------------------------------

## A plain rounded box.
static func flat(colour: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(radius)
	box.corner_detail = 8
	return box


## A crisp ink shadow [param distance] down and right (no blur).
static func _hard_shadow(box: StyleBoxFlat, distance: int) -> void:
	box.shadow_color = UiStyle.colour("line")
	box.shadow_size = 1
	box.shadow_offset = Vector2(distance, distance)
