## Builds the game's shared UI Theme from the named constants below.
##
## This script is the readable source of truth for the look of the UI;
## [code]ui/theme/main_theme.tres[/code] is generated from it and set as the
## project-wide theme (Project Settings > GUI > Theme > Custom), so every
## Control - menus, HUD, mini-games - picks it up automatically.
##
## After changing a value, regenerate the .tres:
## [code]godot --headless --path . -s tools/build_theme.gd[/code]
##
## Style goals: large readable text, touch targets of at least 48 px,
## soft rounded shapes and warm friendly colours.
class_name ThemeBuilder
extends RefCounted

## Where the generated theme is saved.
const OUTPUT_PATH: String = "res://ui/theme/main_theme.tres"

# --- Typography --------------------------------------------------------------
## Body text size. Large because the game targets phones.
const BASE_FONT_SIZE: int = 28
## Size for big titles ("HeaderLarge" label variation).
const HEADER_LARGE_FONT_SIZE: int = 52
## Size for section titles ("HeaderMedium" label variation).
const HEADER_MEDIUM_FONT_SIZE: int = 36
## Size for small captions ("Caption" label variation).
const CAPTION_FONT_SIZE: int = 22

# --- Palette -----------------------------------------------------------------
const TEXT_COLOUR: Color = Color(0.17, 0.18, 0.23)
const TEXT_ON_ACCENT_COLOUR: Color = Color(1, 1, 1)
const DISABLED_TEXT_COLOUR: Color = Color(0.92, 0.92, 0.94)
const PANEL_COLOUR: Color = Color(1.0, 0.98, 0.94)
const PANEL_BORDER_COLOUR: Color = Color(0.86, 0.8, 0.7)
const BUTTON_COLOUR: Color = Color(0.36, 0.62, 0.86)
const BUTTON_HOVER_COLOUR: Color = Color(0.42, 0.68, 0.92)
const BUTTON_PRESSED_COLOUR: Color = Color(0.28, 0.52, 0.76)
const BUTTON_DISABLED_COLOUR: Color = Color(0.7, 0.72, 0.76)
const ACCENT_COLOUR: Color = Color(0.96, 0.55, 0.3)
const ACCENT_HOVER_COLOUR: Color = Color(1.0, 0.62, 0.38)
const ACCENT_PRESSED_COLOUR: Color = Color(0.86, 0.46, 0.22)
const FOCUS_COLOUR: Color = Color(1.0, 0.85, 0.35)
const PROGRESS_BACKGROUND_COLOUR: Color = Color(0.85, 0.83, 0.8)
const PROGRESS_FILL_COLOUR: Color = Color(0.45, 0.78, 0.45)
const DIALOG_DIM_COLOUR: Color = Color(0, 0, 0, 0.4)

# --- Shapes ------------------------------------------------------------------
## Corner radius for buttons.
const BUTTON_CORNER_RADIUS: int = 18
## Corner radius for panels and dialogs.
const PANEL_CORNER_RADIUS: int = 24
## Corner radius for progress bars.
const BAR_CORNER_RADIUS: int = 10
## Horizontal / vertical padding inside buttons. With the base font this
## gives buttons a height of ~64 px, comfortably above the 48 px minimum.
const BUTTON_PADDING: Vector2 = Vector2(28, 14)
## Padding inside panels.
const PANEL_PADDING: int = 28
## Border width of panels and the focus ring.
const BORDER_WIDTH: int = 3
## Offset of the drop shadow under panels.
const SHADOW_SIZE: int = 6
const SHADOW_COLOUR: Color = Color(0, 0, 0, 0.18)
## Gap between items in box containers.
const CONTAINER_SEPARATION: int = 14
## Size of slider grabbers and checkbox icons (touch friendly).
const GRABBER_SIZE: int = 40


## Creates the Theme in memory.
static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = BASE_FONT_SIZE
	_add_label_styles(theme)
	_add_button_styles(theme, &"Button", BUTTON_COLOUR, BUTTON_HOVER_COLOUR, BUTTON_PRESSED_COLOUR)
	_add_accent_button_variation(theme)
	_add_panel_styles(theme)
	_add_progress_bar_styles(theme)
	_add_container_spacing(theme)
	_add_dialog_styles(theme)
	_add_slider_styles(theme)
	return theme


## Builds the Theme and writes it to [constant OUTPUT_PATH].
static func build_and_save() -> Error:
	return ResourceSaver.save(build(), OUTPUT_PATH)


static func _add_label_styles(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", TEXT_COLOUR)
	theme.set_color(&"default_color", &"RichTextLabel", TEXT_COLOUR)
	_add_label_variation(theme, &"HeaderLarge", HEADER_LARGE_FONT_SIZE)
	_add_label_variation(theme, &"HeaderMedium", HEADER_MEDIUM_FONT_SIZE)
	_add_label_variation(theme, &"Caption", CAPTION_FONT_SIZE)


static func _add_label_variation(theme: Theme, variation: StringName, font_size: int) -> void:
	theme.set_type_variation(variation, &"Label")
	theme.set_font_size(&"font_size", variation, font_size)


static func _add_button_styles(theme: Theme, type_name: StringName, normal: Color, hover: Color, pressed: Color) -> void:
	theme.set_stylebox(&"normal", type_name, _rounded_box(normal, BUTTON_CORNER_RADIUS, BUTTON_PADDING))
	theme.set_stylebox(&"hover", type_name, _rounded_box(hover, BUTTON_CORNER_RADIUS, BUTTON_PADDING))
	theme.set_stylebox(&"pressed", type_name, _rounded_box(pressed, BUTTON_CORNER_RADIUS, BUTTON_PADDING))
	theme.set_stylebox(&"disabled", type_name, _rounded_box(BUTTON_DISABLED_COLOUR, BUTTON_CORNER_RADIUS, BUTTON_PADDING))
	theme.set_stylebox(&"focus", type_name, _focus_ring())
	for colour_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		theme.set_color(colour_name, type_name, TEXT_ON_ACCENT_COLOUR)
	theme.set_color(&"font_disabled_color", type_name, DISABLED_TEXT_COLOUR)


static func _add_accent_button_variation(theme: Theme) -> void:
	theme.set_type_variation(&"AccentButton", &"Button")
	_add_button_styles(theme, &"AccentButton", ACCENT_COLOUR, ACCENT_HOVER_COLOUR, ACCENT_PRESSED_COLOUR)


static func _add_panel_styles(theme: Theme) -> void:
	var panel: StyleBoxFlat = _rounded_box(PANEL_COLOUR, PANEL_CORNER_RADIUS, Vector2(PANEL_PADDING, PANEL_PADDING))
	panel.border_color = PANEL_BORDER_COLOUR
	panel.set_border_width_all(BORDER_WIDTH)
	panel.shadow_color = SHADOW_COLOUR
	panel.shadow_size = SHADOW_SIZE
	panel.shadow_offset = Vector2(0, SHADOW_SIZE / 2.0)
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)


static func _add_progress_bar_styles(theme: Theme) -> void:
	var background: StyleBoxFlat = _rounded_box(PROGRESS_BACKGROUND_COLOUR, BAR_CORNER_RADIUS, Vector2.ZERO)
	var fill: StyleBoxFlat = _rounded_box(PROGRESS_FILL_COLOUR, BAR_CORNER_RADIUS, Vector2.ZERO)
	theme.set_stylebox(&"background", &"ProgressBar", background)
	theme.set_stylebox(&"fill", &"ProgressBar", fill)
	theme.set_color(&"font_color", &"ProgressBar", TEXT_COLOUR)


static func _add_container_spacing(theme: Theme) -> void:
	theme.set_constant(&"separation", &"VBoxContainer", CONTAINER_SEPARATION)
	theme.set_constant(&"separation", &"HBoxContainer", CONTAINER_SEPARATION)


static func _add_dialog_styles(theme: Theme) -> void:
	var panel: StyleBoxFlat = _rounded_box(PANEL_COLOUR, PANEL_CORNER_RADIUS, Vector2(PANEL_PADDING, PANEL_PADDING))
	theme.set_stylebox(&"panel", &"AcceptDialog", panel)
	theme.set_stylebox(&"embedded_border", &"Window", panel)
	theme.set_color(&"title_color", &"Window", TEXT_COLOUR)
	theme.set_font_size(&"title_font_size", &"Window", BASE_FONT_SIZE)
	theme.set_stylebox(&"embedded_unfocused_border", &"Window", panel)
	theme.set_color(&"modulate_color", &"Window", DIALOG_DIM_COLOUR)


static func _add_slider_styles(theme: Theme) -> void:
	var track: StyleBoxFlat = _rounded_box(PROGRESS_BACKGROUND_COLOUR, BAR_CORNER_RADIUS, Vector2(0, GRABBER_SIZE / 4.0))
	theme.set_stylebox(&"slider", &"HSlider", track)
	var grabber_area: StyleBoxFlat = _rounded_box(BUTTON_COLOUR, BAR_CORNER_RADIUS, Vector2(0, GRABBER_SIZE / 4.0))
	theme.set_stylebox(&"grabber_area", &"HSlider", grabber_area)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", grabber_area)


static func _rounded_box(colour: Color, radius: int, padding: Vector2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	box.anti_aliasing = true
	return box


static func _focus_ring() -> StyleBoxFlat:
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = FOCUS_COLOUR
	ring.set_border_width_all(BORDER_WIDTH)
	ring.set_corner_radius_all(BUTTON_CORNER_RADIUS)
	ring.expand_margin_left = BORDER_WIDTH
	ring.expand_margin_right = BORDER_WIDTH
	ring.expand_margin_top = BORDER_WIDTH
	ring.expand_margin_bottom = BORDER_WIDTH
	return ring
