## Design tokens of the UI: palette, type, shape and spacing for each of the
## three candidate looks. Everything that draws UI (the theme builder, the
## icon set, the HUD and cards) asks this class instead of holding its own
## colours, so switching [member look] restyles the whole game.
##
## Sizes are in points (1 unit = 1 iOS point); the device-scaling code
## decides how many pixels a point is.
##
## The look comes from the UI_STYLE environment variable ("A", "B", "C")
## while the directions are being compared.
class_name UiStyle
extends RefCounted

## A: cut-paper stickers. B: moulded toys. C: lantern-lit fir green and brass.
enum Look { PAPER, TOYBOX, LANTERN }

## Smallest touch target.
const TOUCH: float = 44.0

const NAMES: Dictionary = {
	Look.PAPER: "Paper Town",
	Look.TOYBOX: "Toybox",
	Look.LANTERN: "Lantern Light",
}

## Role -> colour, per look.
const PALETTES: Dictionary = {
	Look.PAPER: {
		"surface": Color("#fffdf6"), "surface_alt": Color("#f4ead3"), "ink": Color("#2b2440"),
		"muted": Color("#665f7a"), "line": Color("#2b2440"),
		"primary": Color("#ffc93c"), "on_primary": Color("#2b2440"),
		"play": Color("#46d3b0"), "on_play": Color("#2b2440"),
		"accent": Color("#ff6f59"), "positive": Color("#4fbf6b"), "negative": Color("#d3323a"),
		"track": Color("#e9ddc2"), "gold": Color("#ffc93c"), "heart": Color("#ff5d73"),
		"dim": Color(0.17, 0.14, 0.25, 0.55), "scrim": Color("#fff3d6"), "overline": Color("#665f7a"),
		"disabled": Color("#e8e0cf"), "on_disabled": Color("#6b6478"),
		"game_bg": Color("#ffd9a8"), "frame": Color("#2b2440"), "cell_a": Color("#fffaf0"), "cell_b": Color("#f8ebd2"),
	},
	Look.TOYBOX: {
		"surface": Color("#fcfaff"), "surface_alt": Color("#ece5fa"), "ink": Color("#40305c"),
		"muted": Color("#6f618c"), "line": Color("#d8ccf0"),
		"primary": Color("#d62f5c"), "on_primary": Color("#ffffff"),
		"play": Color("#6a55e6"), "on_play": Color("#ffffff"),
		"accent": Color("#ffb52e"), "positive": Color("#2fb67c"), "negative": Color("#bf2436"),
		"track": Color("#ddd3f2"), "gold": Color("#ffb52e"), "heart": Color("#f04a78"),
		"dim": Color(0.22, 0.15, 0.36, 0.5), "scrim": Color("#f1eaff"), "overline": Color("#6a55e6"),
		"disabled": Color("#dcd6e6"), "on_disabled": Color("#655b78"),
		"game_bg": Color("#cfe3ff"), "frame": Color("#8b78ee"), "cell_a": Color("#fbf9ff"), "cell_b": Color("#ece6fb"),
	},
	Look.LANTERN: {
		"surface": Color("#152d28ee"), "surface_alt": Color(1, 0.95, 0.82, 0.075), "ink": Color("#f8f0de"),
		"muted": Color("#b3c2b6"), "line": Color(1, 0.93, 0.75, 0.22),
		"primary": Color("#f2b75c"), "on_primary": Color("#1b2a24"),
		"play": Color("#f29a7c"), "on_play": Color("#2a1b16"),
		"accent": Color("#f2b75c"), "positive": Color("#a5d696"), "negative": Color("#ffa08e"),
		"track": Color(1, 0.95, 0.82, 0.17), "gold": Color("#f2b75c"), "heart": Color("#f29a7c"),
		"dim": Color(0.03, 0.08, 0.07, 0.6), "scrim": Color("#10241f"), "overline": Color("#f2b75c"),
		"disabled": Color(1, 0.95, 0.82, 0.04), "on_disabled": Color("#90a096"),
		"game_bg": Color("#1b3831"), "frame": Color("#f2b75c"), "cell_a": Color("#33594c"), "cell_b": Color("#2b4d42"),
	},
}

## Role -> number (points), per look.
const METRICS: Dictionary = {
	Look.PAPER: {"panel_radius": 10, "button_radius": 8, "card_radius": 8, "pad": 14, "gap": 8, "bar": 12, "border": 2},
	Look.TOYBOX: {"panel_radius": 22, "button_radius": 22, "card_radius": 16, "pad": 16, "gap": 8, "bar": 14, "border": 0},
	Look.LANTERN: {"panel_radius": 6, "button_radius": 5, "card_radius": 5, "pad": 16, "gap": 8, "bar": 4, "border": 1},
}

## Text roles -> point size, per look.
const SIZES: Dictionary = {
	Look.PAPER: {"body": 15, "small": 13, "overline": 12, "title": 21, "display": 30, "number": 17, "big_number": 34},
	Look.TOYBOX: {"body": 15, "small": 13, "overline": 13, "title": 21, "display": 31, "number": 17, "big_number": 36},
	Look.LANTERN: {"body": 15, "small": 13, "overline": 11, "title": 22, "display": 30, "number": 16, "big_number": 38},
}

## The look being drawn.
static var look: Look = _look_from_environment()
static var _fonts: Dictionary = {}


## The palette colour for [param role].
static func colour(role: String) -> Color:
	return PALETTES[look][role]


## The shape or spacing number for [param role].
static func metric(role: String) -> int:
	return int(METRICS[look][role])


## The text size for [param role].
static func text_size(role: String) -> int:
	return int(SIZES[look][role])


static func is_paper() -> bool:
	return look == Look.PAPER


static func is_toybox() -> bool:
	return look == Look.TOYBOX


static func is_lantern() -> bool:
	return look == Look.LANTERN


## Titles and overlines are upper case in the looks that call for it.
static func heading(text: String) -> String:
	return text.to_upper() if is_paper() else text


## Overline (small section heading) casing.
static func overline(text: String) -> String:
	return text if is_toybox() else text.to_upper()


## The engine font tuned for [param role]: "body", "strong", "title",
## "overline" or "number". Character comes from weight, width and spacing.
static func font(role: String) -> Font:
	var key: String = "%d|%s" % [look, role]
	if _fonts.has(key):
		return _fonts[key]
	# role -> [embolden, horizontal scale, letter spacing]
	var recipe: Array = {
		Look.PAPER: {"body": [0.15, 0.97, 0], "strong": [0.7, 0.96, 0], "title": [1.25, 0.92, 0], "overline": [0.8, 0.96, 1], "number": [0.95, 0.94, 0]},
		Look.TOYBOX: {"body": [0.2, 1.0, 0], "strong": [0.75, 1.0, 0], "title": [0.8, 1.0, 1], "overline": [0.8, 1.0, 0], "number": [0.7, 1.0, 1]},
		Look.LANTERN: {"body": [-0.25, 1.0, 0], "strong": [0.15, 1.0, 0], "title": [-0.45, 1.02, 0], "overline": [0.2, 1.0, 2], "number": [-0.1, 1.0, 0]},
	}[look][role]
	var variation: FontVariation = FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.variation_embolden = recipe[0]
	variation.variation_transform = Transform2D(Vector2(recipe[1], 0), Vector2(0, 1), Vector2.ZERO)
	variation.spacing_glyph = recipe[2]
	_fonts[key] = variation
	return variation


## Dresses [param label] in text role [param role] and colour role [param colour_role].
static func set_text(label: Control, role: String, size_role: String, colour_role: String = "ink") -> void:
	label.add_theme_font_override(&"font", font(role))
	label.add_theme_font_size_override(&"font_size", text_size(size_role))
	label.add_theme_color_override(&"font_color", colour(colour_role))
	# A same-coloured outline has round joins: it turns the engine font
	# into soft, balloon-like lettering for the toybox look.
	if is_toybox() and role in ["title", "number"]:
		label.add_theme_color_override(&"font_outline_color", colour(colour_role))
		label.add_theme_constant_override(&"outline_size", 1)


static func _look_from_environment() -> Look:
	match OS.get_environment("UI_STYLE").to_upper():
		"B":
			return Look.TOYBOX
		"C":
			return Look.LANTERN
	return Look.PAPER
