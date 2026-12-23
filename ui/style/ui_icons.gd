## The interface's own icon set, described as small vector drawings in code
## (no image files): flat fills with a bold ink outline, like the game logo.
##
## Every icon is a list of shapes on a 32x32 grid ([constant SHAPES]).
## [method get_icon] returns a texture that stays sharp at any UI scale;
## [method create_rect] wraps one in a ready-to-place TextureRect. The need
## bubbles and residents' portraits are drawn the same way.
##
## To add an icon: draw it on a 32x32 grid, keep 3 units free at the edges,
## and add its shapes here, back to front.
class_name UiIcons
extends RefCounted

## Outline width, detail lines, lines of line-only icons, thin ink lines (32 grid).
const STROKE: float = 2.2
const DETAIL_STROKE: float = 2.0
const LINE_STROKE: float = 3.4
const THIN_STROKE: float = 2.4
## Side of the drawing grid.
const GRID: float = 32.0
## Shown for a name that does not exist.
const FALLBACK_ICON: String = "info"
## How bright the inner drawing of a disabled or empty icon stays.
const FADED_ALPHA: float = 0.38

## Icon fill colours.
const TINTS: Dictionary = {
	"gold": "#ffc531", "amber": "#f79a2c", "brick": "#e58055", "clay": "#ffa679", "brick_dark": "#cf6540",
	"wood": "#c98a4f", "leaf": "#57bf6c", "red": "#ff5d63", "pink": "#ff6d92", "blue": "#4f9df2",
	"sky": "#8fd0ff", "teal": "#35c4ad", "violet": "#8c74f0", "cream": "#fff3d9", "white": "#ffffff",
	"steel": "#7e8aa0", "skin": "#f3c39d", "track": "#e9ddc2",
}

## Name -> shapes. A shape is [svg tag body, tint, options]. Options:
## "d" = a line in ink (no fill); "t" = a thinner such line; "n" = a fill
## without an outline. The tint "ink" is the text colour.
const SHAPES: Dictionary = {
	"coins": [
		["circle cx='21.5' cy='11.5' r='7.5'", "amber", ""],
		["circle cx='13' cy='18.5' r='9.5'", "gold", ""],
		["path d='M13 13.6 L17 18.5 L13 23.4 L9 18.5 Z'", "amber", ""],
	],
	"materials": [
		["rect x='9.2' y='5' width='13.6' height='9.5' rx='2'", "clay", ""],
		["rect x='2.5' y='16' width='13' height='10' rx='2'", "brick", ""],
		["rect x='16.5' y='16' width='13' height='10' rx='2'", "brick_dark", ""],
	],
	"supplies": [
		["circle cx='12' cy='11' r='5'", "red", ""],
		["path d='M20 15 C16.5 9 19 5 25 4 C26 9.5 24.5 13 20 15 Z'", "leaf", ""],
		["path d='M3.5 14 H28.5 L25.8 26 Q25.5 27.5 24 27.5 H8 Q6.5 27.5 6.2 26 Z'", "wood", ""],
		["path d='M12 18.5 V23.5 M16 18.5 V23.5 M20 18.5 V23.5'", "wood", "d"],
	],
	"heart": [["path d='M16 27.5 C7.5 21 3.5 16.5 3.5 11.5 C3.5 7.5 6.6 5 9.9 5 C12.6 5 14.9 6.5 16 9 C17.1 6.5 19.4 5 22.1 5 C25.4 5 28.5 7.5 28.5 11.5 C28.5 16.5 24.5 21 16 27.5 Z'", "pink", ""]],
	"build": [
		["rect x='13.8' y='12' width='4.6' height='18' rx='2.2' transform='rotate(45 16 16)'", "wood", ""],
		["path d='M7.5 5.5 H20 Q25 5.8 26.5 11 H21 V13 H7.5 Q6 13 6 11.5 V7 Q6 5.5 7.5 5.5 Z' transform='rotate(45 16 16)'", "steel", ""],
	],
	"games": [
		["path d='M10.5 8 H21.5 C26 8 28 12 29 17.5 C30 23 28.8 26 26.2 26 C23.6 26 22.6 21.5 20.4 21.5 H11.6 C9.4 21.5 8.4 26 5.8 26 C3.2 26 2 23 3 17.5 C4 12 6 8 10.5 8 Z'", "white", ""],
		["path d='M10.7 11.8 V17.4 M7.9 14.6 H13.5'", "violet", "d"],
		["circle cx='20' cy='16' r='2'", "red", "n"],
		["circle cx='23.6' cy='12' r='2'", "blue", "n"],
	],
	"menu": [["path d='M6 9 H26 M6 16 H26 M6 23 H26'", "ink", "d"]],
	"speaker": [
		["path d='M4 12.2 H8.6 L15.5 6.2 V25.8 L8.6 19.8 H4 Z'", "ink", ""],
		["path d='M19.8 12.3 A5.4 5.4 0 0 1 19.8 19.7 M23.4 8.6 A10.4 10.4 0 0 1 23.4 23.4'", "ink", "d"],
	],
	"mute": [
		["path d='M4 12.2 H8.6 L15.5 6.2 V25.8 L8.6 19.8 H4 Z'", "ink", ""],
		["path d='M20.5 12.5 L27.5 19.5 M27.5 12.5 L20.5 19.5'", "ink", "d"],
	],
	"home": [
		["path d='M6.5 14 H25.5 V26 Q25.5 27.5 24 27.5 H8 Q6.5 27.5 6.5 26 Z'", "cream", ""],
		["path d='M13 27.5 V20.5 Q13 19 14.5 19 H17.5 Q19 19 19 20.5 V27.5 Z'", "wood", ""],
		["path d='M16 4 L29 15.5 H3 Z'", "red", ""],
	],
	"people": [
		["circle cx='21.8' cy='10.8' r='4.2'", "skin", ""],
		["path d='M14.5 27 V24 C14.5 19.5 17.5 17.5 21.8 17.5 C26 17.5 29.3 19.5 29.3 24 V27 Z'", "blue", ""],
		["circle cx='11.5' cy='10' r='5'", "skin", ""],
		["path d='M2.7 27 V24.5 C2.7 19.5 6.5 17.3 11.5 17.3 C16.5 17.3 20.3 19.5 20.3 24.5 V27 Z'", "red", ""],
	],
	"lock": [
		["path d='M10 15 V11 A6 6 0 0 1 22 11 V15'", "steel", "d"],
		["rect x='6.5' y='14' width='19' height='14' rx='3'", "gold", ""],
		["path d='M16 19 V23'", "gold", "d"],
	],
	"close": [["path d='M8.5 8.5 L23.5 23.5 M23.5 8.5 L8.5 23.5'", "ink", "d"]],
	"back": [["path d='M19.5 7 L10.5 16 L19.5 25'", "ink", "d"]],
	"next": [["path d='M12.5 7 L21.5 16 L12.5 25'", "ink", "d"]],
	"down": [["path d='M7 12.5 L16 21.5 L25 12.5'", "ink", "d"]],
	"plus": [["path d='M16 7 V25 M7 16 H25'", "ink", "d"]],
	"minus": [["path d='M7.5 16 H24.5'", "ink", "d"]],
	"check": [["path d='M6.5 17 L13 23.5 L26 9'", "ink", "d"]],
	"pause": [["path d='M11.5 8 V24 M20.5 8 V24'", "ink", "d"]],
	"play": [["path d='M11 6.5 L25 16 L11 25.5 Z'", "ink", ""]],
	"follow": [
		["path d='M2.5 16 C6 9.8 10.7 7 16 7 C21.3 7 26 9.8 29.5 16 C26 22.2 21.3 25 16 25 C10.7 25 6 22.2 2.5 16 Z'", "white", ""],
		["circle cx='16' cy='16' r='4.6'", "blue", ""],
	],
	"send": [
		["path d='M16 29 C10 22 6 17.5 6 12.8 A10 10 0 0 1 26 12.8 C26 17.5 22 22 16 29 Z'", "red", ""],
		["circle cx='16' cy='12.8' r='3.6'", "white", ""],
	],
	"hunger": [
		["path d='M12 11 C10.5 9 13.5 7.5 12 5 M18.5 11 C17 9 20 7.5 18.5 5'", "steel", "d"],
		["path d='M3.5 15 H28.5 C28.5 21.5 25 26.5 19 26.5 H13 C7 26.5 3.5 21.5 3.5 15 Z'", "amber", ""],
	],
	"energy": [["path d='M18.5 3 L6.5 18.2 H14.5 L12.5 29 L25.5 12.8 H17.2 Z'", "gold", ""]],
	"fun": [
		["circle cx='16' cy='16' r='12.2'", "pink", ""],
		["path d='M10 18.5 C11.5 22.5 20.5 22.5 22 18.5'", "pink", "d"],
		["path d='M11.7 11.6 V13.2 M20.3 11.6 V13.2'", "pink", "d"],
	],
	"social": [
		["path d='M7 5 H25 Q29 5 29 9 V17 Q29 21 25 21 H16 L9.5 27 V21 H7 Q3 21 3 17 V9 Q3 5 7 5 Z'", "sky", ""],
		["path d='M10 13 H10.2 M16 13 H16.2 M22 13 H22.2'", "sky", "d"],
	],
	"comfort": [
		["path d='M7.5 16 V9.5 Q7.5 6 11 6 H21 Q24.5 6 24.5 9.5 V16'", "teal", ""],
		["path d='M4.8 13 Q8.5 13 8.5 17 V19 H23.5 V17 Q23.5 13 27.2 13 Q29.8 13 29.8 16 V24 H2.2 V16 Q2.2 13 4.8 13 Z'", "teal", ""],
		["path d='M7 24.5 V27.5 M25 24.5 V27.5'", "teal", "d"],
	],
	"snack": [
		["path d='M16 10 C12 7 5 9 5 16.5 C5 23 9.5 28 13 28 C14.5 28 15 27.2 16 27.2 C17 27.2 17.5 28 19 28 C22.5 28 27 23 27 16.5 C27 9 20 7 16 10 Z'", "red", ""],
		["path d='M16 9.5 C16 6 18 3.5 21 3.5'", "leaf", "d"],
	],
	"treat": [
		["path d='M9.5 15 H22.5 L16 29 Z'", "wood", ""],
		["path d='M7.5 15.5 C6.5 8 11 4 16 4 C21 4 25.5 8 24.5 15.5 Q20.2 18 16 15.5 Q11.8 18 7.5 15.5 Z'", "pink", ""],
	],
	"cuppa": [
		["path d='M22.5 13 H25 Q28.5 13 28.5 16.5 Q28.5 20.5 24 20.5 H22'", "sky", "d"],
		["path d='M5 11 H23 V20 Q23 26.5 16.5 26.5 H11.5 Q5 26.5 5 20 Z'", "sky", ""],
		["path d='M11 7.5 V5 M17 7.5 V5'", "steel", "d"],
	],
	"gift": [
		["rect x='5' y='13.5' width='22' height='14' rx='2'", "red", ""],
		["rect x='3' y='9' width='26' height='6' rx='1.8'", "red", ""],
		["path d='M16 9 V27.5'", "gold", "d"],
		["path d='M16 9 C11 9 8.5 7.5 9.5 5 C10.8 2.8 15 4.5 16 9 C17 4.5 21.2 2.8 22.5 5 C23.5 7.5 21 9 16 9'", "gold", "d"],
	],
	"road": [
		["path d='M11.5 4 H20.5 L28.5 28 H3.5 Z'", "steel", ""],
		["path d='M16 7 V10 M16 14.5 V18 M16 22.5 V26'", "steel", "d"],
	],
	"shop": [
		["path d='M5.5 13 H26.5 V26 Q26.5 27.5 25 27.5 H7 Q5.5 27.5 5.5 26 Z'", "cream", ""],
		["path d='M14 27.5 V20 H20 V27.5'", "wood", "d"],
		["path d='M6 5 H26 L29 12 Q29 15.5 25.8 15.5 Q22.5 15.5 22.5 12.8 Q22.5 15.5 19.2 15.5 Q16 15.5 16 12.8 Q16 15.5 12.8 15.5 Q9.5 15.5 9.5 12.8 Q9.5 15.5 6.2 15.5 Q3 15.5 3 12 Z'", "red", ""],
	],
	"park": [
		["path d='M16 21 V29'", "wood", "d"],
		["path d='M16 3 C21 3 23.5 6.5 23 9.5 C27 10.5 28 14.5 26 17.5 C24.5 20.5 21 21.5 16 21.5 C11 21.5 7.5 20.5 6 17.5 C4 14.5 5 10.5 9 9.5 C8.5 6.5 11 3 16 3 Z'", "leaf", ""],
	],
	"decor": [
		["path d='M16 18 V29 M16 26 C13 26 10.5 24.5 10 22'", "leaf", "d"],
		["path d='M16 2.8 C19 2.8 20 5.2 19.2 7.2 C21.5 6.4 24 7.8 23.6 10.6 C23.2 13.2 20.8 13.8 19 12.8 C19.8 15 18.6 17.4 16 17.4 C13.4 17.4 12.2 15 13 12.8 C11.2 13.8 8.8 13.2 8.4 10.6 C8 7.8 10.5 6.4 12.8 7.2 C12 5.2 13 2.8 16 2.8 Z'", "pink", ""],
		["circle cx='16' cy='10.2' r='2.4'", "gold", "n"],
	],
	"bulldoze": [
		["path d='M12 6.5 V5 Q12 3.5 13.5 3.5 H18.5 Q20 3.5 20 5 V6.5'", "steel", "d"],
		["path d='M7.5 10 H24.5 L23.3 26 Q23.2 28 21.2 28 H10.8 Q8.8 28 8.7 26 Z'", "steel", ""],
		["path d='M5 7.5 H27 V10.5 H5 Z'", "steel", ""],
		["path d='M13.2 15 V23 M18.8 15 V23'", "steel", "d"],
	],
	"camera": [
		["path d='M11 9 L13 5.5 H19 L21 9 H26 Q28.5 9 28.5 11.5 V23.5 Q28.5 26 26 26 H6 Q3.5 26 3.5 23.5 V11.5 Q3.5 9 6 9 Z'", "blue", ""],
		["circle cx='16' cy='17' r='5'", "white", ""],
	],
	"save": [
		["path d='M6 4 H22 L28 10 V26 Q28 28 26 28 H6 Q4 28 4 26 V6 Q4 4 6 4 Z'", "violet", ""],
		["rect x='9.5' y='16' width='13' height='12' rx='1'", "white", ""],
		["path d='M10 4.5 V10 H19 V4.5'", "white", "d"],
	],
	"clock": [
		["circle cx='16' cy='16' r='12.2'", "white", ""],
		["path d='M16 9 V16 L20.5 19'", "white", "d"],
	],
	"info": [
		["circle cx='16' cy='16' r='12.2'", "sky", ""],
		["path d='M16 15 V22 M16 10 V10.2'", "sky", "d"],
	],
	"sparkle": [["path d='M16 3 L19.2 12.8 L29 16 L19.2 19.2 L16 29 L12.8 19.2 L3 16 L12.8 12.8 Z'", "gold", ""]],
	"rotate": [
		["path d='M25.5 11.5 A11 11 0 1 0 27 17.5'", "ink", "d"],
		["path d='M26.5 4.5 V12 H19'", "ink", "d"],
	],
	"move": [
		["path d='M16 4.5 V27.5 M4.5 16 H27.5'", "ink", "d"],
		["path d='M12.5 8 L16 4.5 L19.5 8 M12.5 24 L16 27.5 L19.5 24 M8 12.5 L4.5 16 L8 19.5 M24 12.5 L27.5 16 L24 19.5'", "ink", "d"],
	],
	"dice": [
		["rect x='4.5' y='4.5' width='23' height='23' rx='5'", "white", ""],
		["circle cx='11' cy='11' r='2.2'", "red", "n"],
		["circle cx='21' cy='11' r='2.2'", "red", "n"],
		["circle cx='16' cy='16' r='2.2'", "red", "n"],
		["circle cx='11' cy='21' r='2.2'", "red", "n"],
		["circle cx='21' cy='21' r='2.2'", "red", "n"],
	],
	"tree": [
		["path d='M16 11 V17 M8 21 V17 H24 V21'", "ink", "d"],
		["rect x='10.5' y='3.5' width='11' height='8.5' rx='2'", "gold", ""],
		["rect x='3' y='20' width='10' height='8.5' rx='2'", "sky", ""],
		["rect x='19' y='20' width='10' height='8.5' rx='2'", "pink", ""],
	],
	"warning": [
		["path d='M16 4 L29 26.5 Q29.3 28 27.8 28 H4.2 Q2.7 28 3 26.5 Z'", "gold", ""],
		["path d='M16 12.5 V19 M16 23.4 V23.6'", "gold", "d"],
	],
	"city": [
		["path d='M4 28 V12 H13 V28 Z'", "sky", ""],
		["path d='M13 28 V5 H22 V28 Z'", "cream", ""],
		["path d='M22 28 V15 H28.5 V28 Z'", "brick", ""],
		["path d='M7.5 17 H9.5 M7.5 22 H9.5 M16.5 10 H18.5 M16.5 15 H18.5 M16.5 20 H18.5'", "ink", "t"],
	],
	"sofa": [
		["path d='M7.5 16 V9.5 Q7.5 6 11 6 H21 Q24.5 6 24.5 9.5 V16'", "teal", ""],
		["path d='M4.8 13 Q8.5 13 8.5 17 V19 H23.5 V17 Q23.5 13 27.2 13 Q29.8 13 29.8 16 V24 H2.2 V16 Q2.2 13 4.8 13 Z'", "teal", ""],
		["path d='M7 24.5 V27.5 M25 24.5 V27.5'", "teal", "d"],
	],
	"bed": [
		["path d='M4 6 V27 M28 17 V27'", "wood", "d"],
		["path d='M4 15 H23 Q28 15 28 20 V23 H4 Z'", "blue", ""],
		["rect x='6' y='10' width='8.5' height='6' rx='2.4'", "white", ""],
	],
	"kitchen": [
		["path d='M5 12 H24 V22 Q24 26.5 19.5 26.5 H9.5 Q5 26.5 5 22 Z'", "steel", ""],
		["path d='M24 14.5 H30'", "steel", "d"],
		["path d='M10.5 8 V5 M18.5 8 V5'", "steel", "d"],
	],
	"lamp": [
		["path d='M16 14 V27 M10.5 27.5 H21.5'", "wood", "d"],
		["path d='M11 4 H21 L25.5 15 H6.5 Z'", "gold", ""],
	],
	"plant": [
		["path d='M16 19 C16 12 10.5 9 4.5 9.5 C5 15.5 9.5 19 16 19 Z'", "leaf", ""],
		["path d='M16 19 C16 10.5 20.5 5 27 4.5 C28 12 23.5 18.5 16 19 Z'", "leaf", ""],
		["path d='M9 19 H23 L21.2 27 Q21 28.2 19.8 28.2 H12.2 Q11 28.2 10.8 27 Z'", "brick", ""],
	],
	"trophy": [
		["path d='M9 7 H4.5 Q4.5 14.5 10.5 15 M23 7 H27.5 Q27.5 14.5 21.5 15'", "gold", "d"],
		["path d='M9 4.5 H23 V11 Q23 18.5 16 18.5 Q9 18.5 9 11 Z'", "gold", ""],
		["path d='M16 18.5 V23'", "gold", "d"],
		["rect x='9.5' y='23' width='13' height='5' rx='1.5'", "wood", ""],
	],
	"door": [
		["path d='M8 28 V6 Q8 4 10 4 H22 Q24 4 24 6 V28 Z'", "wood", ""],
		["path d='M4.5 28 H27.5'", "ink", "t"],
		["circle cx='19.6' cy='17' r='1.7'", "gold", ""],
	],
	"bug": [
		["path d='M4.5 9.5 L9 13 M27.5 9.5 L23 13 M3 18 H8 M29 18 H24 M5 27 L9.5 23 M27 27 L22.5 23'", "ink", "t"],
		["path d='M11 9 Q11 4 16 4 Q21 4 21 9 Z'", "steel", ""],
		["path d='M16 8.5 Q25 8.5 25 18 Q25 28 16 28 Q7 28 7 18 Q7 8.5 16 8.5 Z'", "red", ""],
		["path d='M16 9 V27.5'", "red", "d"],
	],
	"chat": [
		["path d='M6 5.5 H26 Q29 5.5 29 8.5 V19 Q29 22 26 22 H15 L8.5 28 V22 H6 Q3 22 3 19 V8.5 Q3 5.5 6 5.5 Z'", "white", ""],
		["circle cx='10.5' cy='14' r='1.9'", "ink", "n"],
		["circle cx='16' cy='14' r='1.9'", "ink", "n"],
		["circle cx='21.5' cy='14' r='1.9'", "ink", "n"],
	],
	"size": [
		["path d='M3.5 25 L9.5 9 L15.5 25 M5.7 19.8 H13.3'", "ink", "t"],
		["path d='M17.5 25 L22.8 12.5 L28.2 25 M19.6 20.6 H26'", "ink", "t"],
	],
}


static var _cache: Dictionary = {}


## Forgets every rendered icon ([member UiStyle.density] changed).
static func clear_cache() -> void:
	_cache.clear()


## The texture for [param icon_name], [param points] points across when
## drawn at its own size (it stays sharp when stretched to other sizes).
static func get_icon(icon_name: String, points: float = GRID) -> Texture2D:
	var key: String = "%s|%s" % [icon_name, points]
	if not _cache.has(key):
		_cache[key] = from_svg(_document(GRID, _icon_body(icon_name)), points / GRID)
	return _cache[key]


## True if there is a drawing called [param icon_name].
static func has_icon(icon_name: String) -> bool:
	return SHAPES.has(icon_name) or icon_name in ["star", "star_off", "gear"]


## A texture from an SVG document whose pixels are points, [param detail]
## times larger; re-rendered sharply when the UI scale changes.
static func from_svg(source: String, detail: float = 1.0) -> Texture2D:
	return DPITexture.create_from_string(source, detail * UiStyle.density)


## A square TextureRect showing [param icon_name] at [param points] size.
static func create_rect(icon_name: String, points: float = UiStyle.ICON) -> TextureRect:
	return create_texture_rect(get_icon(icon_name, maxf(points, GRID)), Vector2.ONE * points)


## A TextureRect showing [param texture] at [param points] size.
static func create_texture_rect(texture: Texture2D, points: Vector2) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = UiStyle.size(points)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# --- Drawing icons ----------------------------------------------------------------

static func _document(side: float, body: String) -> String:
	return "<svg xmlns='http://www.w3.org/2000/svg' width='%s' height='%s' viewBox='0 0 %s %s'>%s</svg>" % [side, side, side, side, body]


static func _icon_body(icon_name: String) -> String:
	var body: String = ""
	for shape: Array in _shapes_for(icon_name):
		body += _draw_shape(shape[0], shape[1], shape[2])
	return body


static func _shapes_for(icon_name: String) -> Array:
	match icon_name:
		"star":
			return [["path d='%s'" % _star_path(), "gold", ""]]
		"star_off":
			return [["path d='%s'" % _star_path(), "track", ""]]
		"gear":
			return [["path d='%s'" % _gear_path(), "steel", ""], ["circle cx='16' cy='16' r='4'", "white", ""]]
	return SHAPES.get(icon_name, SHAPES[FALLBACK_ICON])


static func _draw_shape(tag: String, tint_name: String, options: String) -> String:
	var ink: String = _hex(UiStyle.INK)
	if options.contains("d") or options.contains("t"):
		var width: float = THIN_STROKE if options.contains("t") else (LINE_STROKE if tint_name == "ink" else DETAIL_STROKE)
		return "<%s fill='none' stroke='%s' stroke-width='%.2f' stroke-linecap='round' stroke-linejoin='round'/>" % [tag, ink, width]
	var fill: String = ink if tint_name == "ink" else String(TINTS[tint_name])
	if options.contains("n"):
		return "<%s fill='%s'/>" % [tag, fill]
	return "<%s fill='%s' stroke='%s' stroke-width='%.2f' stroke-linejoin='round'/>" % [tag, fill, ink, STROKE]


static func _hex(colour: Color) -> String:
	return "#" + colour.to_html(false)


## SVG path of a five-pointed star.
static func _star_path() -> String:
	const CENTRE: Vector2 = Vector2(16, 17)
	const RADIUS: float = 13.5
	const INNER_RATIO: float = 0.54
	const CORNERS: int = 10
	var points: PackedVector2Array = []
	for index: int in CORNERS:
		var reach: float = RADIUS if index % 2 == 0 else RADIUS * INNER_RATIO
		points.append(CENTRE + Vector2.UP.rotated(TAU * index / CORNERS) * reach)
	return _closed_path(points)


## SVG path of an eight-toothed cog.
static func _gear_path() -> String:
	const TEETH: int = 8
	## Corners of one tooth: x = angle from its middle, y = distance out.
	const TOOTH: Array[Vector2] = [Vector2(-0.26, 9.8), Vector2(-0.17, 13.2), Vector2(0.17, 13.2), Vector2(0.26, 9.8)]
	var points: PackedVector2Array = []
	for tooth: int in TEETH:
		for corner: Vector2 in TOOTH:
			points.append(Vector2.ONE * GRID / 2.0 + Vector2.from_angle(TAU * tooth / TEETH + corner.x) * corner.y)
	return _closed_path(points)


static func _closed_path(points: PackedVector2Array) -> String:
	var parts: PackedStringArray = []
	for point: Vector2 in points:
		parts.append("%s%.2f %.2f" % ["M" if parts.is_empty() else "L", point.x, point.y])
	return " ".join(parts) + " Z"


# --- Bubbles over people -------------------------------------------------------------

## The little bubble over a resident's head showing [param icon_name] (a
## need they have in mind, or where they are), for a Sprite3D in the city.
static func get_bubble(icon_name: String) -> Texture2D:
	const SIDE: float = 56.0
	const DETAIL: float = 3.0
	const OUTLINE: String = "M28 6 A20 20 0 0 1 35 44.7 L28 53 L21 44.7 A20 20 0 0 1 28 6 Z"
	var key: String = "bubble|" + icon_name
	if not _cache.has(key):
		var body: String = "<path d='%s' fill='%s' stroke='%s' stroke-width='2.6' stroke-linejoin='round'/>" % [OUTLINE, _hex(UiStyle.SURFACE), _hex(UiStyle.INK)]
		body += "<g transform='translate(14.4 12.4) scale(0.85)'>%s</g>" % _icon_body(icon_name)
		# Not multiplied by the density: 3D sprites have their own pixel size.
		_cache[key] = DPITexture.create_from_string(_document(SIDE, body), DETAIL)
	return _cache[key]


# --- Portraits ------------------------------------------------------------------------

## A resident's portrait: shoulders in their [param clothes] colour, their
## hair, and a small smile.
static func get_portrait(clothes: Color, hair: Color, long_hair: bool) -> Texture2D:
	var key: String = "portrait|%s|%s|%s" % [clothes.to_html(), hair.to_html(), long_hair]
	if not _cache.has(key):
		_cache[key] = from_svg(_portrait_svg(clothes, hair, long_hair))
	return _cache[key]


static func _portrait_svg(clothes: Color, hair: Color, long_hair: bool) -> String:
	const SIDE: float = 64.0
	const BACKDROP_WHITE: float = 0.72
	const BACK_HAIR_DARKEN: float = 0.12
	var ink: String = _hex(UiStyle.INK)
	var stroke: String = " stroke='%s' stroke-width='3' stroke-linejoin='round'" % ink
	var svg: String = "<defs><clipPath id='c'><circle cx='32' cy='32' r='28.5'/></clipPath></defs>"
	svg += "<circle cx='32' cy='32' r='29' fill='%s'/><g clip-path='url(#c)'>" % _hex(clothes.lerp(Color.WHITE, BACKDROP_WHITE))
	if long_hair:
		svg += "<path d='M17 28 Q17 11 32 11 Q47 11 47 28 V46 H17 Z' fill='%s'%s/>" % [_hex(hair.darkened(BACK_HAIR_DARKEN)), stroke]
	svg += "<path d='M8 66 Q8 46 32 46 Q56 46 56 66 Z' fill='%s'%s/>" % [_hex(clothes), stroke]
	svg += "<rect x='27.5' y='38' width='9' height='11' rx='4' fill='#e8b48c'/>"
	svg += "<circle cx='32' cy='29.5' r='12.5' fill='#f7cba6'%s/>" % stroke
	svg += "<path d='M19 28 Q18 13.5 32 13.5 Q46 13.5 45 28 Q40 25.5 37.5 20.5 Q31 26.5 19 28 Z' fill='%s'%s/>" % [_hex(hair), stroke]
	svg += "<circle cx='27.2' cy='31' r='1.8' fill='%s'/><circle cx='36.8' cy='31' r='1.8' fill='%s'/>" % [ink, ink]
	svg += "<path d='M28.6 35.6 Q32 38.6 35.4 35.6' fill='none' stroke='%s' stroke-width='1.8' stroke-linecap='round'/>" % ink
	svg += "</g><circle cx='32' cy='32' r='29' fill='none' stroke='%s' stroke-width='3'/>" % ink
	return _document(SIDE, svg)
