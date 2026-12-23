## Builds the game's shared UI Theme ("Paper Town") from the design tokens
## in [UiStyle].
##
## [code]ui/theme/main_theme.tres[/code] is generated from this script and set
## as the project-wide theme (Project Settings > GUI > Theme > Custom), so
## every Control - menus, HUD, mini-games - picks it up automatically.
## Colours, sizes and spacing come from [UiStyle]; this file only decides
## which boxes each control is made of. After changing either, regenerate:
## [code]godot --headless --path . -s tools/build_theme.gd[/code]
## The saved file is what the editor shows; the running game builds the
## version that suits its screen at start-up (see [method apply]).
##
## Button type variations, from loud to quiet: "AccentButton" = the one
## primary action, "PlayButton" = anything that starts a mini-game,
## "Button" = secondary, "DangerButton" = destroys something,
## "GhostButton" = no box (close, minimise). "TabButton" and "TileButton"
## are tabs and catalogue cards.
## Label variations: "HeaderLarge", "HeaderMedium", "Strong", "SmallStrong",
## "Number", "BigNumber", "Caption", "Overline".
## Panel variations: "DialogPanel", "ChipPanel", "InsetPanel".
class_name ThemeBuilder
extends RefCounted

## Where the generated theme is saved.
const OUTPUT_PATH: String = "res://ui/theme/main_theme.tres"

const BUTTON_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]
const FONT_STATES: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]
const BUTTON_VARIATIONS: Array[StringName] = [&"AccentButton", &"PlayButton", &"DangerButton", &"GhostButton", &"TabButton", &"TileButton"]

## Padding inside buttons (points); with body text this makes them exactly
## one touch target tall.
const BUTTON_PADDING: Vector2 = Vector2(16.0, 11.0)
const TAB_PADDING: Vector2 = Vector2(12.0, 11.0)
const TILE_PADDING: Vector2 = Vector2(6.0, 6.0)
const GHOST_PADDING: Vector2 = Vector2(8.0, 8.0)
## Extra padding of a dialog, and the padding of chips and insets.
const DIALOG_PADDING: Vector2 = Vector2(18.0, 16.0)
const CHIP_PADDING: Vector2 = Vector2(10.0, 4.0)
const INSET_PADDING: Vector2 = Vector2(10.0, 8.0)
## Gap between a button's icon and text, and its icon size.
const BUTTON_ICON_GAP: float = 7.0
const BUTTON_ICON_SIZE: float = 22.0
## A hovered button's face is this much lighter.
const HOVER_LIGHTEN: float = 0.15
## Faded icon on a button that can't be used.
const DISABLED_ICON_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.45)
## Focus ring: distance from the button.
const FOCUS_GAP: float = 4.0
## Slider bar thickness, and padding around switches.
const SLIDER_BAR: float = 10.0
const SWITCH_PADDING: float = 8.0
const SWITCH_GAP: float = 10.0
## Points per corner arc.
const CORNER_DETAIL: int = 8


# --- Whole theme --------------------------------------------------------------------

## Creates the Theme in memory, at the current [member UiStyle.density].
static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = UiStyle.pxi(UiStyle.BODY)
	theme.default_font = UiStyle.font(UiStyle.Cut.BODY)
	_add_label_styles(theme)
	_add_buttons(theme)
	_add_panels(theme)
	_add_bars(theme)
	_add_sliders(theme)
	_add_switches(theme)
	_add_text_fields(theme)
	_add_spacing(theme)
	return theme


## Builds the Theme and writes it to [constant OUTPUT_PATH]. The engine's
## own font is left out (saving would copy the whole font file into the
## theme); [method apply] puts it back when the game starts.
static func build_and_save() -> Error:
	var theme: Theme = build()
	UiStyle.detach_engine_font()
	return ResourceSaver.save(theme, OUTPUT_PATH)


## Switches the running game to units-per-point [param density]: refills the
## project theme in place, so everything using it follows. Sizes that screens
## worked out for themselves only change when they are built again.
static func apply(density: float) -> void:
	UiStyle.density = density
	UiIcons.clear_cache()
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	var rebuilt: Theme = build()
	theme.clear()
	theme.merge_with(rebuilt)
	theme.default_font = rebuilt.default_font
	theme.default_font_size = rebuilt.default_font_size


## The theme's padding inside panels and gap between things, in logical
## units, for screens that work out their own width.
static func panel_padding() -> float:
	return UiStyle.px(UiStyle.PAD)


## See [method panel_padding].
static func gap() -> float:
	return UiStyle.px(UiStyle.GAP)


# --- Labels -------------------------------------------------------------------------

static func _add_label_styles(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", UiStyle.INK)
	theme.set_color(&"default_color", &"RichTextLabel", UiStyle.INK)
	theme.set_constant(&"line_spacing", &"Label", UiStyle.pxi(1.0))
	_label(theme, &"HeaderLarge", UiStyle.Cut.TITLE, UiStyle.DISPLAY, UiStyle.INK)
	_label(theme, &"HeaderMedium", UiStyle.Cut.TITLE, UiStyle.TITLE, UiStyle.INK)
	_label(theme, &"Strong", UiStyle.Cut.STRONG, UiStyle.BODY, UiStyle.INK)
	_label(theme, &"SmallStrong", UiStyle.Cut.STRONG, UiStyle.SMALL, UiStyle.INK)
	_label(theme, &"Number", UiStyle.Cut.NUMBER, UiStyle.NUMBER, UiStyle.INK)
	_label(theme, &"BigNumber", UiStyle.Cut.NUMBER, UiStyle.DISPLAY, UiStyle.INK)
	_label(theme, &"Caption", UiStyle.Cut.BODY, UiStyle.SMALL, UiStyle.MUTED)
	_label(theme, &"Overline", UiStyle.Cut.OVERLINE, UiStyle.SMALL, UiStyle.MUTED)


static func _label(theme: Theme, variation: StringName, cut: UiStyle.Cut, points: int, colour: Color) -> void:
	theme.set_type_variation(variation, &"Label")
	theme.set_font(&"font", variation, UiStyle.font(cut))
	theme.set_font_size(&"font_size", variation, UiStyle.pxi(points))
	theme.set_color(&"font_color", variation, colour)


# --- Buttons ------------------------------------------------------------------------

static func _add_buttons(theme: Theme) -> void:
	_button(theme, &"Button")
	for variation: StringName in BUTTON_VARIATIONS:
		theme.set_type_variation(variation, &"Button")
		_button(theme, variation)


static func _button(theme: Theme, variation: StringName) -> void:
	for state: StringName in BUTTON_STATES:
		theme.set_stylebox(state, variation, button_box(variation, state))
	theme.set_stylebox(&"focus", variation, _focus_ring())
	theme.set_font(&"font", variation, UiStyle.font(UiStyle.Cut.STRONG))
	theme.set_font_size(&"font_size", variation, UiStyle.pxi(UiStyle.BODY))
	theme.set_constant(&"h_separation", variation, UiStyle.pxi(BUTTON_ICON_GAP))
	theme.set_constant(&"icon_max_width", variation, UiStyle.pxi(BUTTON_ICON_SIZE))
	for colour_name: StringName in FONT_STATES:
		theme.set_color(colour_name, variation, button_text_colour(variation))
	theme.set_color(&"font_disabled_color", variation, UiStyle.ON_DISABLED)
	theme.set_color(&"icon_disabled_color", variation, DISABLED_ICON_COLOUR)


## Text colour on a button of theme variation [param variation].
static func button_text_colour(variation: StringName) -> Color:
	return UiStyle.NEGATIVE if variation == &"DangerButton" else UiStyle.INK


## The box of a button of [param variation] in [param state]: an outlined
## sticker with a hard shadow, pushed down onto that shadow when pressed.
static func button_box(variation: StringName, state: StringName) -> StyleBoxFlat:
	var pressed: bool = state in [&"pressed", &"hover_pressed"]
	var box: StyleBoxFlat
	match variation:
		&"GhostButton":
			box = flat(UiStyle.SURFACE_ALT, UiStyle.BUTTON_RADIUS)
			box.draw_center = state != &"normal" and state != &"disabled"
			set_padding(box, GHOST_PADDING)
			return box
		&"TabButton":
			box = outlined(UiStyle.PRIMARY, UiStyle.BUTTON_RADIUS) if pressed else flat(UiStyle.SURFACE_ALT, UiStyle.BUTTON_RADIUS)
			box.draw_center = pressed or state == &"hover"
			set_padding(box, TAB_PADDING)
			return box
	box = outlined(_face_colour(variation, state), UiStyle.BUTTON_RADIUS, 0.0 if pressed or state == &"disabled" else UiStyle.SHADOW)
	if state == &"disabled":
		box.border_color = UiStyle.ON_DISABLED
	elif pressed:
		box.expand_margin_top = -UiStyle.px(UiStyle.SHADOW)
		box.expand_margin_bottom = UiStyle.px(UiStyle.SHADOW)
	set_padding(box, TILE_PADDING if variation == &"TileButton" else BUTTON_PADDING)
	return box


static func _face_colour(variation: StringName, state: StringName) -> Color:
	if state == &"disabled":
		return UiStyle.DISABLED
	var colour: Color = UiStyle.SURFACE
	match variation:
		&"AccentButton":
			colour = UiStyle.PRIMARY
		&"PlayButton":
			colour = UiStyle.PLAY
	if state == &"hover":
		return colour.lightened(HOVER_LIGHTEN) if colour != UiStyle.SURFACE else UiStyle.SHEET
	return colour


static func _focus_ring() -> StyleBoxFlat:
	var ring: StyleBoxFlat = flat(Color.TRANSPARENT, UiStyle.BUTTON_RADIUS + FOCUS_GAP)
	ring.draw_center = false
	ring.border_color = UiStyle.PLAY
	ring.set_border_width_all(UiStyle.pxi(UiStyle.BORDER))
	ring.set_expand_margin_all(UiStyle.px(FOCUS_GAP))
	return ring


# --- Panels -------------------------------------------------------------------------

static func _add_panels(theme: Theme) -> void:
	for type_name: StringName in [&"PanelContainer", &"Panel"]:
		theme.set_stylebox(&"panel", type_name, panel_box(Vector2.ONE * UiStyle.PAD))
	_panel_variation(theme, &"DialogPanel", panel_box(DIALOG_PADDING))
	_panel_variation(theme, &"ChipPanel", chip_box(CHIP_PADDING))
	var inset: StyleBoxFlat = flat(UiStyle.SURFACE_ALT, UiStyle.INSET_RADIUS)
	set_padding(inset, INSET_PADDING)
	_panel_variation(theme, &"InsetPanel", inset)


static func _panel_variation(theme: Theme, variation: StringName, box: StyleBox) -> void:
	theme.set_type_variation(variation, &"PanelContainer")
	theme.set_stylebox(&"panel", variation, box)


## The box of a card, sheet or dialog with [param padding] points inside.
static func panel_box(padding: Vector2) -> StyleBoxFlat:
	var box: StyleBoxFlat = outlined(UiStyle.SURFACE, UiStyle.PANEL_RADIUS, UiStyle.PANEL_SHADOW)
	set_padding(box, padding)
	return box


## The box of a small floating chip (HUD, toasts, next goal).
static func chip_box(padding: Vector2) -> StyleBoxFlat:
	var box: StyleBoxFlat = outlined(UiStyle.SURFACE, UiStyle.BUTTON_RADIUS, UiStyle.SHADOW)
	set_padding(box, padding)
	return box


# --- Bars, sliders, switches, text fields ---------------------------------------------

static func _add_bars(theme: Theme) -> void:
	theme.set_stylebox(&"background", &"ProgressBar", bar_box(UiStyle.TRACK))
	theme.set_stylebox(&"fill", &"ProgressBar", bar_box(UiStyle.POSITIVE))
	theme.set_color(&"font_color", &"ProgressBar", UiStyle.INK)


## The outlined track or fill of a progress bar in [param colour].
static func bar_box(colour: Color) -> StyleBoxFlat:
	return outlined(colour, UiStyle.BAR / 2.0)


static func _add_sliders(theme: Theme) -> void:
	for entry: Array in [[&"slider", UiStyle.TRACK], [&"grabber_area", UiStyle.PRIMARY], [&"grabber_area_highlight", UiStyle.PRIMARY]]:
		var box: StyleBoxFlat = bar_box(entry[1])
		set_padding(box, Vector2(0.0, SLIDER_BAR / 2.0))
		theme.set_stylebox(entry[0], &"HSlider", box)
	var knob: Texture2D = UiIcons.from_svg("<svg xmlns='http://www.w3.org/2000/svg' width='28' height='28' viewBox='0 0 28 28'>"
		+ "<circle cx='14' cy='14' r='10.5' fill='#%s' stroke='#%s' stroke-width='2'/>" % [UiStyle.SURFACE.to_html(false), UiStyle.INK.to_html(false)]
		+ "<circle cx='14' cy='14' r='3.2' fill='#%s' stroke='#%s' stroke-width='1.6'/></svg>" % [UiStyle.PRIMARY.to_html(false), UiStyle.INK.to_html(false)])
	for icon_name: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		theme.set_icon(icon_name, &"HSlider", knob)


static func _add_switches(theme: Theme) -> void:
	for type_name: StringName in [&"CheckButton", &"CheckBox"]:
		for state: StringName in BUTTON_STATES:
			var empty: StyleBoxEmpty = StyleBoxEmpty.new()
			empty.content_margin_top = UiStyle.px(SWITCH_PADDING)
			empty.content_margin_bottom = UiStyle.px(SWITCH_PADDING)
			theme.set_stylebox(state, type_name, empty)
		theme.set_stylebox(&"focus", type_name, _focus_ring())
		for colour_name: StringName in FONT_STATES:
			theme.set_color(colour_name, type_name, UiStyle.INK)
		theme.set_color(&"font_disabled_color", type_name, UiStyle.ON_DISABLED)
		theme.set_font(&"font", type_name, UiStyle.font(UiStyle.Cut.BODY))
		theme.set_constant(&"icon_max_width", type_name, 0)
		theme.set_constant(&"h_separation", type_name, UiStyle.pxi(SWITCH_GAP))
		for on: bool in [false, true]:
			var texture: Texture2D = UiIcons.from_svg(_switch_svg(on))
			for suffix: String in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
				theme.set_icon(StringName(("checked" if on else "unchecked") + suffix), type_name, texture)


static func _switch_svg(on: bool) -> String:
	var ink: String = "#" + UiStyle.INK.to_html(false)
	var svg: String = "<rect x='1.5' y='3' width='43' height='22' rx='11' fill='#%s' stroke='%s' stroke-width='2'/>" % [
		(UiStyle.PLAY if on else UiStyle.TRACK).to_html(false), ink]
	svg += "<circle cx='%d' cy='14' r='8.2' fill='#%s' stroke='%s' stroke-width='2'/>" % [32 if on else 14, UiStyle.SURFACE.to_html(false), ink]
	if on:
		svg += "<path d='M28.4 14.2 L31 16.8 L35.6 11.4' fill='none' stroke='%s' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/>" % ink
	return "<svg xmlns='http://www.w3.org/2000/svg' width='46' height='28' viewBox='0 0 46 28'>%s</svg>" % svg


static func _add_text_fields(theme: Theme) -> void:
	for state: StringName in [&"normal", &"read_only"]:
		var box: StyleBoxFlat = outlined(UiStyle.CELL_A if state == &"normal" else UiStyle.DISABLED, UiStyle.INSET_RADIUS)
		set_padding(box, Vector2(UiStyle.PAD, BUTTON_PADDING.y))
		theme.set_stylebox(state, &"LineEdit", box)
	theme.set_stylebox(&"focus", &"LineEdit", _focus_ring())
	theme.set_color(&"font_color", &"LineEdit", UiStyle.INK)
	theme.set_color(&"font_placeholder_color", &"LineEdit", UiStyle.MUTED)
	theme.set_color(&"caret_color", &"LineEdit", UiStyle.INK)
	theme.set_color(&"selection_color", &"LineEdit", UiStyle.PRIMARY)
	theme.set_color(&"font_selected_color", &"LineEdit", UiStyle.INK)
	theme.set_font(&"font", &"LineEdit", UiStyle.font(UiStyle.Cut.STRONG))
	var tooltip: StyleBoxFlat = chip_box(CHIP_PADDING)
	theme.set_stylebox(&"panel", &"TooltipPanel", tooltip)
	theme.set_color(&"font_color", &"TooltipLabel", UiStyle.INK)
	theme.set_font_size(&"font_size", &"TooltipLabel", UiStyle.pxi(UiStyle.SMALL))


static func _add_spacing(theme: Theme) -> void:
	for container: StringName in [&"VBoxContainer", &"HBoxContainer", &"BoxContainer"]:
		theme.set_constant(&"separation", container, UiStyle.pxi(UiStyle.GAP))
	for container: StringName in [&"HFlowContainer", &"GridContainer"]:
		theme.set_constant(&"h_separation", container, UiStyle.pxi(UiStyle.GAP))
		theme.set_constant(&"v_separation", container, UiStyle.pxi(UiStyle.GAP))


# --- Boxes --------------------------------------------------------------------------

## A plain rounded box; [param radius] in points.
static func flat(colour: Color, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(UiStyle.pxi(radius))
	box.corner_detail = CORNER_DETAIL
	return box


## A rounded box with the ink outline and, for [param shadow] > 0, a crisp
## shadow that many points down and to the right (no blur).
static func outlined(colour: Color, radius: float, shadow: float = 0.0) -> StyleBoxFlat:
	var box: StyleBoxFlat = flat(colour, radius)
	box.border_color = UiStyle.INK
	box.set_border_width_all(UiStyle.pxi(UiStyle.BORDER))
	if shadow > 0.0:
		box.shadow_color = UiStyle.INK
		# The smallest size that draws a shadow at all.
		box.shadow_size = 1
		box.shadow_offset = Vector2.ONE * UiStyle.px(shadow)
	return box


## Sets the content margins of [param box] to [param padding] points.
static func set_padding(box: StyleBox, padding: Vector2) -> void:
	box.content_margin_left = UiStyle.px(padding.x)
	box.content_margin_right = UiStyle.px(padding.x)
	box.content_margin_top = UiStyle.px(padding.y)
	box.content_margin_bottom = UiStyle.px(padding.y)
