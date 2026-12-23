## Design tokens of the interface ("Paper Town": cut-paper stickers and shop
## signs) - every colour, text size, corner, gap and font the UI uses.
##
## Everything that draws UI (the theme builder, the icon set, [UiKit], cards,
## mini-game HUDs) asks this class instead of holding its own numbers, so the
## whole game changes together.
##
## [b]Units.[/b] Sizes are written in [i]points[/i]: one point is about one
## iOS point / CSS pixel, the size a designer would write down for a phone or
## an iPad held in the hand. The canvas is measured in logical units instead
## (see [UiScaleRules]: a phone is 720 units wide, an iPad Pro 1100), so every
## point size goes through [method px], which multiplies by [member density].
## [member density] depends only on the kind of screen; the player's
## "Interface size" scales the whole canvas on top of it.
class_name UiStyle
extends RefCounted

## Which cut of the font a text uses (see [method font]).
enum Cut { BODY, STRONG, TITLE, OVERLINE, NUMBER }

# --- Fonts -------------------------------------------------------------------
## Font files to use instead of the engine's own. To give the game a display
## font, put the file in res://ui/fonts/ and name it here, then rebuild the
## theme (tools/build_theme.gd). "" = the engine font, made bolder and
## narrower by [constant CUT_RECIPES].
const DISPLAY_FONT_PATH: String = ""
const BODY_FONT_PATH: String = ""
## Cuts drawn with the display font (the rest use the body font).
const DISPLAY_CUTS: Array[Cut] = [Cut.TITLE, Cut.NUMBER]
## Cut -> how the engine font is reshaped: x = extra weight, y = width
## scale, z = letter spacing in pixels. Not applied to a font file.
const CUT_RECIPES: Dictionary = {
	Cut.BODY: Vector3(0.15, 0.97, 0.0),
	Cut.STRONG: Vector3(0.7, 0.96, 0.0),
	Cut.TITLE: Vector3(1.25, 0.92, 0.0),
	Cut.OVERLINE: Vector3(0.8, 0.96, 1.0),
	Cut.NUMBER: Vector3(0.95, 0.94, 0.0),
}

# --- Colours -----------------------------------------------------------------
## Outlines, body text and hard shadows.
const INK: Color = Color("#2b2440")
## Panels and buttons; the quieter paper inside a panel.
const SURFACE: Color = Color("#fffdf6")
const SURFACE_ALT: Color = Color("#f4ead3")
## Quiet text (at least 4.5:1 on both papers).
const MUTED: Color = Color("#665f7a")
## The one main action of a screen, title labels, selected tabs.
const PRIMARY: Color = Color("#ffc93c")
## Anything that starts a mini-game, switches that are on, focus rings.
const PLAY: Color = Color("#46d3b0")
## Attention: onboarding highlight.
const ACCENT: Color = Color("#ff6f59")
const POSITIVE: Color = Color("#4fbf6b")
const NEGATIVE: Color = Color("#d3323a")
## Good news written as text ([constant POSITIVE] is too pale to read).
const GAIN_TEXT: Color = Color("#26793c")
const GOLD: Color = Color("#ffc93c")
const HEART: Color = Color("#ff5d73")
## Empty part of a bar.
const TRACK: Color = Color("#e9ddc2")
## Buttons that can't be used right now, and their text.
const DISABLED: Color = Color("#e8e0cf")
const ON_DISABLED: Color = Color("#6b6478")
## Laid over the game behind a dialog; the main menu's paper sheet.
const DIM: Color = Color(0.17, 0.14, 0.25, 0.55)
const SHEET: Color = Color("#fff3d6")
## Mini-games: board cells.
const CELL_A: Color = Color("#fffaf0")
const CELL_B: Color = Color("#f8ebd2")
## Text drawn straight onto a mini-game's playfield, with an [constant INK] outline.
const ON_PLAYFIELD: Color = Color("#fffdf6")
## Faint line between things on one panel.
const HAIRLINE: Color = Color(0.17, 0.14, 0.25, 0.14)
## How far tinted tags mix their colour into the paper (0 = full colour).
const TINT_WHITE: float = 0.68

# --- Text sizes (points) -----------------------------------------------------
## Captions, overlines, notes.
const SMALL: int = 13
const BODY: int = 15
## Counters next to icons.
const NUMBER: int = 17
## Dialog and card titles.
const TITLE: int = 21
## Scores and other hero numbers.
const DISPLAY: int = 32

# --- Shapes (points) ---------------------------------------------------------
const BORDER: float = 2.0
const PANEL_RADIUS: float = 10.0
const BUTTON_RADIUS: float = 8.0
const INSET_RADIUS: float = 6.0
## Offset of the hard shadow under buttons and chips / under panels.
const SHADOW: float = 2.0
const PANEL_SHADOW: float = 4.0
## Padding inside panels, and the usual gap between things in one.
const PAD: float = 14.0
const GAP: float = 8.0
## A tighter gap for lines that belong together.
const TIGHT_GAP: float = 4.0
## Height of bars and meters.
const BAR: float = 12.0
## Gap between floating UI (HUD, sheets, toasts) and the screen's edge.
const SCREEN_MARGIN: float = 10.0
## Icons beside small text, body text, and standing on their own.
const ICON_SMALL: float = 16.0
const ICON: float = 20.0
const ICON_LARGE: float = 26.0

# --- Touch -------------------------------------------------------------------
## Smallest touch target in points, and never fewer logical units than this.
const TOUCH_POINTS: float = 44.0
const MIN_TOUCH_UNITS: float = 48.0

# --- Density -----------------------------------------------------------------
## Logical units per point by the shorter window side in CSS pixels: the
## first row whose x is larger applies. Chosen so that one point comes out
## at about one CSS pixel on every device at the Medium interface size.
const DENSITY_STEPS: Array[Vector2] = [
	Vector2(600.0, 720.0 / 390.0),  # phones
	Vector2(860.0, 1.21),  # small tablets and windows
	Vector2(INF, 1100.0 / 1024.0),  # large tablets, laptops, monitors
]
## The density ui/theme/main_theme.tres is generated at.
const BUILD_DENSITY: float = 1100.0 / 1024.0

## Logical units per point right now. Set by [code]UiScale[/code] only.
static var density: float = BUILD_DENSITY
static var _fonts: Dictionary = {}


# --- Sizes -------------------------------------------------------------------

## [param points] in logical units.
static func px(points: float) -> float:
	return points * density


## [param points] in whole logical units (text sizes, theme constants).
static func pxi(points: float) -> int:
	return roundi(points * density)


## A size in points as a size in logical units.
static func size(points: Vector2) -> Vector2:
	return points * density


## Smallest side of anything the player taps, in logical units.
static func touch() -> float:
	return maxf(px(TOUCH_POINTS), MIN_TOUCH_UNITS)


## Units per point for a window whose shorter side is [param css_short] CSS pixels.
static func density_for(css_short: float) -> float:
	for step: Vector2 in DENSITY_STEPS:
		if css_short < step.x:
			return step.y
	return BUILD_DENSITY


# --- Text --------------------------------------------------------------------

## Dialog and mini-game titles are written in capitals, like shop signs.
static func heading(text: String) -> String:
	return text.to_upper()


## The font for [param cut].
static func font(cut: Cut) -> Font:
	if _fonts.has(cut):
		return _fonts[cut]
	var path: String = DISPLAY_FONT_PATH if cut in DISPLAY_CUTS else BODY_FONT_PATH
	if not path.is_empty() and ResourceLoader.exists(path):
		_fonts[cut] = load(path)
		return _fonts[cut]
	var recipe: Vector3 = CUT_RECIPES[cut]
	var variation: FontVariation = FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.variation_embolden = recipe.x
	variation.variation_transform = Transform2D(Vector2(recipe.y, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	variation.spacing_glyph = int(recipe.z)
	_fonts[cut] = variation
	return variation


## Unhooks the engine font from every cut, for saving them in a file.
static func detach_engine_font() -> void:
	for made: Font in _fonts.values():
		if made is FontVariation:
			(made as FontVariation).base_font = null
	_fonts.clear()


## [param colour] mixed into the paper, for tags and quiet highlights.
static func tint(colour: Color) -> Color:
	return colour.lerp(SURFACE, TINT_WHITE)
