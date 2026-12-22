## The UI's own icon set, described as small vector drawings in code (no
## image files). Every icon is written once as a list of shapes on a 32x32
## grid and rendered three ways to suit the current [UiStyle] look:
## - paper: flat fills with a bold ink outline, like the game logo;
## - toybox: puffy shaded shapes with a highlight and no outline;
## - lantern: a single thin line weight with one glowing amber part.
##
## [method get_icon] returns a texture that stays sharp at any UI scale.
## [method create_rect] wraps one in a ready-to-place TextureRect.
class_name UiIcons
extends RefCounted

## Ink outline width (paper) and line width (lantern) on the 32 grid.
const PAPER_STROKE: float = 2.2
const PAPER_DETAIL: float = 2.0
const LANTERN_STROKE: float = 1.9
## Rendered size in points at scale 1 (the grid size).
const GRID: float = 32.0

## Icon colours for the filled looks.
const TINTS: Dictionary = {
	"gold": "#ffc531", "amber": "#f79a2c", "brick": "#e58055", "clay": "#ffa679", "brick_dark": "#cf6540", "wood": "#c98a4f", "leaf": "#57bf6c",
	"red": "#ff5d63", "pink": "#ff6d92", "blue": "#4f9df2", "sky": "#8fd0ff", "teal": "#35c4ad",
	"violet": "#8c74f0", "cream": "#fff3d9", "white": "#ffffff", "grey": "#a9b3c4", "steel": "#7e8aa0",
	"skin": "#f3c39d",
}

## Name -> shapes. A shape is [svg tag body, tint, options]. Options:
## "d" = a detail line (no fill); "a" = the amber part in the lantern
## look; "F" = keep filled in the lantern look; "s" = skip there;
## "c" = only there; "n" = no outline in the paper look.
const SHAPES: Dictionary = {
	"coins": [
		["circle cx='21.5' cy='11.5' r='7.5'", "amber", "s"],
		["path d='M15.5 7.2 A7.6 7.6 0 1 1 24.5 19'", "gold", "dca"],
		["circle cx='13' cy='18.5' r='9.5'", "gold", ""],
		["path d='M13 13.6 L17 18.5 L13 23.4 L9 18.5 Z'", "amber", "a"],
	],
	"materials": [
		["rect x='9.2' y='5' width='13.6' height='9.5' rx='2'", "clay", "a"],
		["rect x='2.5' y='16' width='13' height='10' rx='2'", "brick", ""],
		["rect x='16.5' y='16' width='13' height='10' rx='2'", "brick_dark", ""],
	],
	"supplies": [
		["circle cx='12' cy='11' r='5'", "red", "s"],
		["path d='M20 15 C16.5 9 19 5 25 4 C26 9.5 24.5 13 20 15 Z'", "leaf", "a"],
		["path d='M12.5 14 V9.5 A3.6 3.6 0 0 0 5.6 9'", "wood", "dc"],
		["path d='M3.5 14 H28.5 L25.8 26 Q25.5 27.5 24 27.5 H8 Q6.5 27.5 6.2 26 Z'", "wood", ""],
		["path d='M12 18.5 V23.5 M16 18.5 V23.5 M20 18.5 V23.5'", "wood", "d"],
	],
	"heart": [["path d='M16 27.5 C7.5 21 3.5 16.5 3.5 11.5 C3.5 7.5 6.6 5 9.9 5 C12.6 5 14.9 6.5 16 9 C17.1 6.5 19.4 5 22.1 5 C25.4 5 28.5 7.5 28.5 11.5 C28.5 16.5 24.5 21 16 27.5 Z'", "pink", "a"]],
	"build": [
		["rect x='13.8' y='12' width='4.6' height='18' rx='2.2' transform='rotate(45 16 16)'", "wood", ""],
		["path d='M7.5 5.5 H20 Q25 5.8 26.5 11 H21 V13 H7.5 Q6 13 6 11.5 V7 Q6 5.5 7.5 5.5 Z' transform='rotate(45 16 16)'", "steel", "a"],
	],
	"games": [
		["path d='M10.5 8 H21.5 C26 8 28 12 29 17.5 C30 23 28.8 26 26.2 26 C23.6 26 22.6 21.5 20.4 21.5 H11.6 C9.4 21.5 8.4 26 5.8 26 C3.2 26 2 23 3 17.5 C4 12 6 8 10.5 8 Z'", "white", ""],
		["path d='M10.7 11.8 V17.4 M7.9 14.6 H13.5'", "violet", "d"],
		["circle cx='20' cy='16' r='2'", "red", "aFn"],
		["circle cx='23.6' cy='12' r='2'", "blue", "aFn"],
	],
	"menu": [["path d='M6 9 H26 M6 16 H26 M6 23 H26'", "ink", "d"]],
	"speaker": [
		["path d='M4 12.2 H8.6 L15.5 6.2 V25.8 L8.6 19.8 H4 Z'", "ink", "F"],
		["path d='M19.8 12.3 A5.4 5.4 0 0 1 19.8 19.7 M23.4 8.6 A10.4 10.4 0 0 1 23.4 23.4'", "ink", "da"],
	],
	"mute": [
		["path d='M4 12.2 H8.6 L15.5 6.2 V25.8 L8.6 19.8 H4 Z'", "ink", "F"],
		["path d='M20.5 12.5 L27.5 19.5 M27.5 12.5 L20.5 19.5'", "ink", "da"],
	],
	"home": [
		["path d='M6.5 14 H25.5 V26 Q25.5 27.5 24 27.5 H8 Q6.5 27.5 6.5 26 Z'", "cream", "s"],
		["path d='M6.5 15.5 V26 Q6.5 27.5 8 27.5 H24 Q25.5 27.5 25.5 26 V15.5'", "cream", "dc"],
		["path d='M13 27.5 V20.5 Q13 19 14.5 19 H17.5 Q19 19 19 20.5 V27.5 Z'", "wood", "a"],
		["path d='M16 4 L29 15.5 H3 Z'", "red", "s"],
		["path d='M3 16 L16 4.5 L29 16'", "red", "dc"],
	],
	"people": [
		["circle cx='21.8' cy='10.8' r='4.2'", "skin", "s"],
		["path d='M14.5 27 V24 C14.5 19.5 17.5 17.5 21.8 17.5 C26 17.5 29.3 19.5 29.3 24 V27 Z'", "blue", "s"],
		["path d='M20.5 6.9 A4.3 4.3 0 1 1 20.8 15 M23.5 18 C27 18.6 29 21 29 26.5'", "blue", "dca"],
		["circle cx='11.5' cy='10' r='5'", "skin", ""],
		["path d='M2.7 27 V24.5 C2.7 19.5 6.5 17.3 11.5 17.3 C16.5 17.3 20.3 19.5 20.3 24.5 V27 Z'", "red", ""],
	],
	"lock": [
		["path d='M10 15 V11 A6 6 0 0 1 22 11 V15'", "steel", "d"],
		["rect x='6.5' y='14' width='19' height='14' rx='3'", "gold", ""],
		["path d='M16 19 V23'", "gold", "da"],
	],
	"close": [["path d='M8.5 8.5 L23.5 23.5 M23.5 8.5 L8.5 23.5'", "ink", "d"]],
	"back": [["path d='M19.5 7 L10.5 16 L19.5 25'", "ink", "d"]],
	"next": [["path d='M12.5 7 L21.5 16 L12.5 25'", "ink", "d"]],
	"down": [["path d='M7 12.5 L16 21.5 L25 12.5'", "ink", "d"]],
	"plus": [["path d='M16 7 V25 M7 16 H25'", "ink", "d"]],
	"minus": [["path d='M7.5 16 H24.5'", "ink", "d"]],
	"check": [["path d='M6.5 17 L13 23.5 L26 9'", "ink", "d"]],
	"pause": [["path d='M11.5 8 V24 M20.5 8 V24'", "ink", "d"]],
	"play": [["path d='M11 6.5 L25 16 L11 25.5 Z'", "ink", "F"]],
	"follow": [
		["path d='M2.5 16 C6 9.8 10.7 7 16 7 C21.3 7 26 9.8 29.5 16 C26 22.2 21.3 25 16 25 C10.7 25 6 22.2 2.5 16 Z'", "white", ""],
		["circle cx='16' cy='16' r='4.6'", "blue", "a"],
	],
	"send": [
		["path d='M16 29 C10 22 6 17.5 6 12.8 A10 10 0 0 1 26 12.8 C26 17.5 22 22 16 29 Z'", "red", ""],
		["circle cx='16' cy='12.8' r='3.6'", "white", "a"],
	],
	"hunger": [
		["path d='M12 11 C10.5 9 13.5 7.5 12 5 M18.5 11 C17 9 20 7.5 18.5 5'", "steel", "da"],
		["path d='M3.5 15 H28.5 C28.5 21.5 25 26.5 19 26.5 H13 C7 26.5 3.5 21.5 3.5 15 Z'", "amber", ""],
	],
	"energy": [["path d='M18.5 3 L6.5 18.2 H14.5 L12.5 29 L25.5 12.8 H17.2 Z'", "gold", "a"]],
	"fun": [
		["circle cx='16' cy='16' r='12.2'", "pink", ""],
		["path d='M10 18.5 C11.5 22.5 20.5 22.5 22 18.5'", "pink", "da"],
		["path d='M11.7 11.6 V13.2 M20.3 11.6 V13.2'", "pink", "da"],
	],
	"social": [
		["path d='M7 5 H25 Q29 5 29 9 V17 Q29 21 25 21 H16 L9.5 27 V21 H7 Q3 21 3 17 V9 Q3 5 7 5 Z'", "sky", ""],
		["path d='M10 13 H10.2 M16 13 H16.2 M22 13 H22.2'", "sky", "da"],
	],
	"comfort": [
		["path d='M7.5 16 V9.5 Q7.5 6 11 6 H21 Q24.5 6 24.5 9.5 V16'", "teal", ""],
		["path d='M4.8 13 Q8.5 13 8.5 17 V19 H23.5 V17 Q23.5 13 27.2 13 Q29.8 13 29.8 16 V24 H2.2 V16 Q2.2 13 4.8 13 Z'", "teal", ""],
		["path d='M7 24.5 V27.5 M25 24.5 V27.5'", "teal", "da"],
	],
	"snack": [
		["path d='M16 10 C12 7 5 9 5 16.5 C5 23 9.5 28 13 28 C14.5 28 15 27.2 16 27.2 C17 27.2 17.5 28 19 28 C22.5 28 27 23 27 16.5 C27 9 20 7 16 10 Z'", "red", ""],
		["path d='M16 9.5 C16 6 18 3.5 21 3.5'", "leaf", "da"],
	],
	"treat": [
		["path d='M9.5 15 H22.5 L16 29 Z'", "wood", ""],
		["path d='M7.5 15.5 C6.5 8 11 4 16 4 C21 4 25.5 8 24.5 15.5 Q20.2 18 16 15.5 Q11.8 18 7.5 15.5 Z'", "pink", "a"],
	],
	"cuppa": [
		["path d='M22.5 13 H25 Q28.5 13 28.5 16.5 Q28.5 20.5 24 20.5 H22'", "sky", "d"],
		["path d='M5 11 H23 V20 Q23 26.5 16.5 26.5 H11.5 Q5 26.5 5 20 Z'", "sky", ""],
		["path d='M11 7.5 V5 M17 7.5 V5'", "steel", "da"],
	],
	"gift": [
		["rect x='5' y='13.5' width='22' height='14' rx='2'", "red", ""],
		["rect x='3' y='9' width='26' height='6' rx='1.8'", "red", ""],
		["path d='M16 9 V27.5'", "gold", "da"],
		["path d='M16 9 C11 9 8.5 7.5 9.5 5 C10.8 2.8 15 4.5 16 9 C17 4.5 21.2 2.8 22.5 5 C23.5 7.5 21 9 16 9'", "gold", "da"],
	],
	"road": [
		["path d='M11.5 4 H20.5 L28.5 28 H3.5 Z'", "steel", ""],
		["path d='M16 7 V10 M16 14.5 V18 M16 22.5 V26'", "steel", "da"],
	],
	"shop": [
		["path d='M5.5 13 H26.5 V26 Q26.5 27.5 25 27.5 H7 Q5.5 27.5 5.5 26 Z'", "cream", ""],
		["path d='M14 27.5 V20 H20 V27.5'", "wood", "da"],
		["path d='M6 5 H26 L29 12 Q29 15.5 25.8 15.5 Q22.5 15.5 22.5 12.8 Q22.5 15.5 19.2 15.5 Q16 15.5 16 12.8 Q16 15.5 12.8 15.5 Q9.5 15.5 9.5 12.8 Q9.5 15.5 6.2 15.5 Q3 15.5 3 12 Z'", "red", "s"],
		["path d='M6 5 H26 L29 12 Q27.5 15 24.5 14.5 Q20 13 16 14.5 Q12 13 7.5 14.5 Q4.5 15 3 12 Z'", "red", "c"],
	],
	"park": [
		["path d='M16 21 V29'", "wood", "da"],
		["path d='M16 3 C21 3 23.5 6.5 23 9.5 C27 10.5 28 14.5 26 17.5 C24.5 20.5 21 21.5 16 21.5 C11 21.5 7.5 20.5 6 17.5 C4 14.5 5 10.5 9 9.5 C8.5 6.5 11 3 16 3 Z'", "leaf", ""],
	],
	"decor": [
		["path d='M16 18 V29 M16 26 C13 26 10.5 24.5 10 22'", "leaf", "d"],
		["path d='M16 2.8 C19 2.8 20 5.2 19.2 7.2 C21.5 6.4 24 7.8 23.6 10.6 C23.2 13.2 20.8 13.8 19 12.8 C19.8 15 18.6 17.4 16 17.4 C13.4 17.4 12.2 15 13 12.8 C11.2 13.8 8.8 13.2 8.4 10.6 C8 7.8 10.5 6.4 12.8 7.2 C12 5.2 13 2.8 16 2.8 Z'", "pink", ""],
		["circle cx='16' cy='10.2' r='2.4'", "gold", "aFn"],
	],
	"bulldoze": [
		["path d='M12 6.5 V5 Q12 3.5 13.5 3.5 H18.5 Q20 3.5 20 5 V6.5'", "steel", "d"],
		["path d='M7.5 10 H24.5 L23.3 26 Q23.2 28 21.2 28 H10.8 Q8.8 28 8.7 26 Z'", "steel", ""],
		["path d='M5 7.5 H27 V10.5 H5 Z'", "steel", "s"],
		["path d='M5 9.5 H27'", "steel", "dc"],
		["path d='M13.2 15 V23 M18.8 15 V23'", "steel", "da"],
	],
	"camera": [
		["path d='M11 9 L13 5.5 H19 L21 9 H26 Q28.5 9 28.5 11.5 V23.5 Q28.5 26 26 26 H6 Q3.5 26 3.5 23.5 V11.5 Q3.5 9 6 9 Z'", "blue", ""],
		["circle cx='16' cy='17' r='5'", "white", "a"],
	],
	"save": [
		["path d='M6 4 H22 L28 10 V26 Q28 28 26 28 H6 Q4 28 4 26 V6 Q4 4 6 4 Z'", "violet", ""],
		["rect x='9.5' y='16' width='13' height='12' rx='1'", "white", "a"],
		["path d='M10 4.5 V10 H19 V4.5'", "white", "d"],
	],
	"clock": [
		["circle cx='16' cy='16' r='12.2'", "white", ""],
		["path d='M16 9 V16 L20.5 19'", "white", "da"],
	],
	"info": [
		["circle cx='16' cy='16' r='12.2'", "sky", ""],
		["path d='M16 15 V22 M16 10 V10.2'", "sky", "da"],
	],
	"sparkle": [["path d='M16 3 L19.2 12.8 L29 16 L19.2 19.2 L16 29 L12.8 19.2 L3 16 L12.8 12.8 Z'", "gold", "a"]],
}

static var _cache: Dictionary = {}


## The texture for icon [param icon_name]. [param tint] recolours it to a
## single colour (used on coloured buttons); by default filled looks use
## their own colours and line icons use the text colour.
## [param detail] renders big icons (results stars) with more pixels.
static func get_icon(icon_name: String, tint: Color = Color.TRANSPARENT, amber: Color = Color.TRANSPARENT, detail: float = 1.0) -> Texture2D:
	var key: String = "%d|%s|%s|%s|%s" % [UiStyle.look, icon_name, tint.to_html(), amber.to_html(), detail]
	if not _cache.has(key):
		_cache[key] = from_svg(_svg(icon_name, tint, amber), detail)
	return _cache[key]


## A texture from an SVG document written in code; re-rendered sharply
## when the UI scale changes.
static func from_svg(source: String, detail: float = 1.0) -> Texture2D:
	return DPITexture.create_from_string(source, detail)


## A square TextureRect showing [param icon_name] at [param points] size.
static func create_rect(icon_name: String, points: float, tint: Color = Color.TRANSPARENT) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.set_meta(&"icon", icon_name)
	rect.texture = get_icon(icon_name, tint, tint, maxf(1.0, ceilf(points / GRID)))
	rect.custom_minimum_size = Vector2.ONE * points
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func _svg(icon_name: String, tint: Color, amber: Color) -> String:
	var shapes: Array = _shapes_for(icon_name)
	var body: String = ""
	var defs: String = ""
	for index: int in shapes.size():
		var shape: Array = shapes[index]
		var options: String = shape[2]
		if options.contains("s") if UiStyle.is_lantern() else options.contains("c"):
			continue
		match UiStyle.look:
			UiStyle.Look.PAPER:
				body += _paper_shape(shape[0], shape[1], options, tint)
			UiStyle.Look.TOYBOX:
				var gradient_id: String = "g%d" % index
				defs += _toy_gradient(gradient_id, shape[1], tint)
				body += _toy_shape(shape[0], shape[1], options, tint, gradient_id)
			_:
				body += _lantern_shape(shape[0], options, tint, amber)
	return "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32'><defs>%s</defs>%s</svg>" % [defs, body]


static func _shapes_for(icon_name: String) -> Array:
	match icon_name:
		"star":
			return [["path d='%s'" % star_path(Vector2(16, 17), 13.5, 0.54), "gold", "aF"]]
		"heart_on":
			return [[SHAPES["heart"][0][0], "pink", "aF"]]
		"star_off":
			return [["path d='%s'" % star_path(Vector2(16, 17), 13.5, 0.54), "off", "m"]]
		"gear":
			return [["path d='%s'" % _gear_path(), "steel", ""], ["circle cx='16' cy='16' r='4'", "white", "a"]]
	return SHAPES.get(icon_name, SHAPES["info"])


# --- One shape, per look ----------------------------------------------------------

static func _paper_shape(tag: String, tint_name: String, options: String, tint: Color) -> String:
	var ink: String = "#" + UiStyle.colour("ink").to_html(false)
	if tint_name == "ink" and tint.a > 0.0:
		ink = "#" + tint.to_html(false)
	if options.contains("d"):
		var width: float = 3.4 if tint_name == "ink" else PAPER_DETAIL
		# Handles, stems and shackles are drawn as an ink line with a coloured core.
		return "<%s fill='none' stroke='%s' stroke-width='%.2f' stroke-linecap='round' stroke-linejoin='round'/>" % [tag, ink, width]
	var fill: String = ink if tint_name == "ink" else _tint_hex(tint_name)
	if options.contains("n"):
		return "<%s fill='%s'/>" % [tag, fill]
	return "<%s fill='%s' stroke='%s' stroke-width='%.2f' stroke-linejoin='round'/>" % [tag, fill, ink, PAPER_STROKE]


static func _toy_gradient(id: String, tint_name: String, tint: Color) -> String:
	var base: Color = _toy_base(tint_name, tint)
	return "<linearGradient id='%s' x1='0' y1='2' x2='0' y2='30' gradientUnits='userSpaceOnUse'><stop offset='0' stop-color='#%s'/><stop offset='1' stop-color='#%s'/></linearGradient>" % [
		id, base.lightened(0.22).to_html(false), base.darkened(0.1).to_html(false)]


static func _toy_base(tint_name: String, tint: Color) -> Color:
	if tint_name == "ink":
		return tint if tint.a > 0.0 else UiStyle.colour("ink")
	return Color(_tint_hex(tint_name))


## A puffy shape: a darker copy peeking out below, the shaded face (its own
## colour as a round-joined stroke fattens it), and a soft highlight.
static func _toy_shape(tag: String, tint_name: String, options: String, tint: Color, gradient_id: String) -> String:
	var base: Color = _toy_base(tint_name, tint)
	if options.contains("d"):
		var is_ink: bool = tint_name == "ink"
		var line: Color = base if is_ink or tint_name in ["leaf", "wood", "gold"] else (Color.WHITE if options.contains("a") else base.darkened(0.25))
		if tint_name == "steel" and not is_ink:
			line = base.lightened(0.15)
		return "<%s fill='none' stroke='#%s' stroke-width='%.1f' stroke-linecap='round' stroke-linejoin='round'/>" % [tag, line.to_html(false), 4.2 if is_ink else 2.8]
	if tint_name == "ink":
		return "<%s fill='#%s' stroke='#%s' stroke-width='2.2' stroke-linejoin='round'/>" % [tag, base.to_html(false), base.to_html(false)]
	if options.contains("n"):
		return "<%s fill='#%s'/>" % [tag, base.to_html(false)]
	var shade: String = base.darkened(0.3).to_html(false)
	return "<g transform='translate(0 1.4)'><%s fill='#%s' stroke='#%s' stroke-width='1.6' stroke-linejoin='round'/></g><%s fill='url(#%s)' stroke='url(#%s)' stroke-width='1.6' stroke-linejoin='round'/>" % [
		tag, shade, shade, tag, gradient_id, gradient_id]


static func _lantern_shape(tag: String, options: String, tint: Color, amber: Color) -> String:
	var line: Color = tint if tint.a > 0.0 else UiStyle.colour("ink")
	if tag == "" or options.contains("m"):
		line = UiStyle.colour("muted")
	elif options.contains("a"):
		line = amber if amber.a > 0.0 else (tint if tint.a > 0.0 else UiStyle.colour("primary"))
	var hex: String = "#" + line.to_html(false)
	if options.contains("n"):
		return "<%s fill='%s'/>" % [tag, hex]
	var fill: String = hex if options.contains("F") else "none"
	return "<%s fill='%s' stroke='%s' stroke-width='%.2f' stroke-linecap='round' stroke-linejoin='round'/>" % [tag, fill, hex, LANTERN_STROKE]


static func _tint_hex(tint_name: String) -> String:
	if tint_name == "off":
		return "#" + UiStyle.colour("track").to_html(false)
	return String(TINTS.get(tint_name, "#a9b3c4"))


# --- Computed outlines ---------------------------------------------------------------

## SVG path of a five-pointed star.
static func star_path(centre: Vector2, radius: float, inner: float) -> String:
	var parts: PackedStringArray = []
	for index: int in 10:
		var reach: float = radius if index % 2 == 0 else radius * inner
		var point: Vector2 = centre + Vector2.UP.rotated(TAU * index / 10.0) * reach
		parts.append("%s%.2f %.2f" % ["M" if index == 0 else "L", point.x, point.y])
	return " ".join(parts) + " Z"


static func _gear_path() -> String:
	var parts: PackedStringArray = []
	for tooth: int in 8:
		var angle: float = TAU * tooth / 8.0
		for corner: Vector2 in [Vector2(-0.26, 9.8), Vector2(-0.17, 13.2), Vector2(0.17, 13.2), Vector2(0.26, 9.8)]:
			var point: Vector2 = Vector2(16, 16) + Vector2.from_angle(angle + corner.x) * corner.y
			parts.append("%s%.2f %.2f" % ["M" if parts.is_empty() else "L", point.x, point.y])
	return " ".join(parts) + " Z"


# --- Need bubbles -------------------------------------------------------------------

## The little bubble over a resident's head showing the need they have in
## mind (used on a Sprite3D in the city).
static func get_need_bubble(need_id: String) -> Texture2D:
	var key: String = "b|%d|%s" % [UiStyle.look, need_id]
	if not _cache.has(key):
		var icon: String = _svg(need_id, Color.TRANSPARENT, Color.TRANSPARENT)
		icon = icon.substr(icon.find(">") + 1).trim_suffix("</svg>")
		var face: String = "#" + UiStyle.colour("surface").to_html(false)
		var edge: Array = {
			UiStyle.Look.PAPER: ["#2b2440", 2.6], UiStyle.Look.TOYBOX: ["#cbbdea", 2.0], UiStyle.Look.LANTERN: ["#f2b75c", 1.6],
		}[UiStyle.look]
		var body: String = "<path d='M28 6 A20 20 0 0 1 35 44.7 L28 53 L21 44.7 A20 20 0 0 1 28 6 Z' fill='%s' stroke='%s' stroke-width='%s' stroke-linejoin='round'/>" % [face, edge[0], edge[1]]
		_cache[key] = from_svg("<svg xmlns='http://www.w3.org/2000/svg' width='56' height='56' viewBox='0 0 56 56'>%s<g transform='translate(14.4 12.4) scale(0.85)'>%s</g></svg>" % [body, icon], 3.0)
	return _cache[key]


# --- Portraits ------------------------------------------------------------------------

## A resident's portrait: shoulders in their clothes colour, their hair,
## and a small smile, in the current look.
static func get_portrait(clothes: Color, hair: Color, long_hair: bool) -> Texture2D:
	var key: String = "p|%d|%s|%s|%s" % [UiStyle.look, clothes.to_html(), hair.to_html(), long_hair]
	if not _cache.has(key):
		_cache[key] = from_svg(_portrait_svg(clothes, hair, long_hair))
	return _cache[key]


static func _portrait_svg(clothes: Color, hair: Color, long_hair: bool) -> String:
	var ink: String = "#" + (Color("#2b2440") if not UiStyle.is_toybox() else Color("#40305c")).to_html(false)
	var stroke: String = " stroke='%s' stroke-width='3' stroke-linejoin='round'" % ink if UiStyle.is_paper() else ""
	var backdrop: Color = clothes.lerp(Color.WHITE, 0.72)
	var ring: String = " stroke='%s' stroke-width='3'" % ink
	if UiStyle.is_toybox():
		ring = " stroke='#ffffff' stroke-width='4'"
	elif UiStyle.is_lantern():
		backdrop = clothes.lerp(Color("#152d28"), 0.62)
		ring = " stroke='#f2b75c' stroke-width='1.8'"
	var svg: String = "<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64' viewBox='0 0 64 64'><defs><clipPath id='c'><circle cx='32' cy='32' r='28.5'/></clipPath></defs>"
	svg += "<circle cx='32' cy='32' r='29' fill='#%s'/><g clip-path='url(#c)'>" % backdrop.to_html(false)
	if long_hair:
		svg += "<path d='M17 28 Q17 11 32 11 Q47 11 47 28 V46 H17 Z' fill='#%s'%s/>" % [hair.darkened(0.12).to_html(false), stroke]
	svg += "<path d='M8 66 Q8 46 32 46 Q56 46 56 66 Z' fill='#%s'%s/>" % [clothes.to_html(false), stroke]
	svg += "<rect x='27.5' y='38' width='9' height='11' rx='4' fill='#e8b48c'/>"
	svg += "<circle cx='32' cy='29.5' r='12.5' fill='#f7cba6'%s/>" % stroke
	svg += "<path d='M19 28 Q18 13.5 32 13.5 Q46 13.5 45 28 Q40 25.5 37.5 20.5 Q31 26.5 19 28 Z' fill='#%s'%s/>" % [hair.to_html(false), stroke]
	svg += "<circle cx='27.2' cy='31' r='1.8' fill='%s'/><circle cx='36.8' cy='31' r='1.8' fill='%s'/>" % [ink, ink]
	svg += "<path d='M28.6 35.6 Q32 38.6 35.4 35.6' fill='none' stroke='%s' stroke-width='1.8' stroke-linecap='round'/>" % ink
	return svg + "</g><circle cx='32' cy='32' r='29' fill='none'%s/></svg>" % ring
