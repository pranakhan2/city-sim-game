## The game's logo, drawn procedurally: a little row of cosy rooftops (with
## chimney smoke, a clock-tower flag and windows that light up) over the
## game's title lettering. Used by the splash screen and the main menu.
##
## Everything is drawn in a fixed design space ([constant DESIGN_SIZE]) and
## scaled uniformly to fit the control's size, centred - so give the control
## any size with roughly that aspect ratio. The title comes from
## [method GameInfo.get_title] and shrinks to fit if the game is renamed to
## something longer.
##
## Animation: [method play_reveal] grows the buildings out of the ground one
## after another, lights the windows, then drops the title letters in;
## [method show_revealed] skips straight to the finished logo. Once a
## building is up its smoke and flag keep moving gently (idle animation).
##
## Once revealed, everything that stands still is drawn into a texture once
## (by a second GameLogo in a SubViewport), so the finished logo costs a
## handful of draw calls a frame instead of well over a hundred.
## The look is a "sticker": flat fills with a dark outline, so it reads both
## on the dark splash and over the bright 3D menu backdrop.
class_name GameLogo
extends Control

## Emitted once the reveal animation has finished (or was skipped).
signal revealed

## Size of the design space every shape below is drawn in.
const DESIGN_SIZE: Vector2 = Vector2(760, 360)

## Total length of the reveal animation in seconds.
const REVEAL_SECONDS: float = 1.9

# --- Palette (matches ui/theme/theme_builder.gd and PlaceholderArt) ------------
const OUTLINE_COLOUR: Color = UiStyle.INK
const TITLE_FILL_COLOUR: Color = UiStyle.SURFACE
const TITLE_SHADOW_COLOUR: Color = UiStyle.INK
const GROUND_COLOUR: Color = Color(0.49, 0.75, 0.43)
const TRUNK_COLOUR: Color = Color(0.45, 0.31, 0.2)
const TREE_COLOUR: Color = Color(0.3, 0.6, 0.33)
const TREE_LIGHT_COLOUR: Color = Color(0.42, 0.7, 0.4)
const ROOF_TILE_COLOUR: Color = Color(0.72, 0.35, 0.29)
const ROOF_BLUE_COLOUR: Color = Color(0.36, 0.62, 0.86)
const DOOR_COLOUR: Color = Color(0.36, 0.24, 0.18)
const WINDOW_DARK_COLOUR: Color = Color(0.32, 0.36, 0.5)
const WINDOW_LIT_COLOUR: Color = Color(1.0, 0.84, 0.42)
const SMOKE_COLOUR: Color = Color(0.86, 0.84, 0.88, 0.85)
const FLAG_COLOUR: Color = UiStyle.ACCENT
const AWNING_STRIPE_COLOUR: Color = Color(1.0, 0.97, 0.9)
const CLOCK_FACE_COLOUR: Color = Color(1.0, 0.98, 0.92)
const HOUSE_PEACH_COLOUR: Color = Color(0.91, 0.66, 0.49)
const TOWNHOUSE_COLOUR: Color = Color(0.79, 0.48, 0.39)
const TOWER_COLOUR: Color = Color(0.96, 0.92, 0.84)
const SHOP_COLOUR: Color = Color(0.85, 0.33, 0.31)
const COTTAGE_COLOUR: Color = Color(0.95, 0.82, 0.54)
const LIBRARY_COLOUR: Color = Color(0.45, 0.58, 0.78)

# --- Shapes (design-space units) ------------------------------------------------
## Outline width of every shape.
const OUTLINE_WIDTH: float = 4.0
## The ground strip the buildings stand on: y of its top edge, horizontal
## extent, thickness and corner roundness.
const BASELINE_Y: float = 200.0
const GROUND_LEFT: float = 74.0
const GROUND_RIGHT: float = 686.0
const GROUND_THICKNESS: float = 16.0
## Window size and the gap between window rows / columns.
const WINDOW_SIZE: Vector2 = Vector2(14, 16)
const WINDOW_GAP: Vector2 = Vector2(10, 12)
## Door size.
const DOOR_SIZE: Vector2 = Vector2(18, 28)
## Arc segments used for circles (enough to look round at large sizes).
const CIRCLE_SEGMENTS: int = 32

# --- Title lettering ---------------------------------------------------------------
## Title font size in design units, before shrinking a long title to fit.
const TITLE_FONT_SIZE: float = 92.0
## The title never gets wider than this (design units).
const TITLE_MAX_WIDTH: float = 720.0
## Baseline of the title text.
const TITLE_BASELINE_Y: float = 318.0
## Thickness of the letter outline and the drop-shadow offset.
const TITLE_OUTLINE_SIZE: float = 16.0
const TITLE_SHADOW_OFFSET: Vector2 = Vector2(0, 7)
## Extra weight added to the engine font so the title feels chunky.
const TITLE_EMBOLDEN: float = 0.9
## Extra space between letters (design units).
const TITLE_LETTER_SPACING: float = 2.0

# --- Reveal timing (seconds from the start of the reveal) -------------------------
const GROUND_START: float = 0.0
const GROUND_SECONDS: float = 0.3
const BUILDINGS_START: float = 0.12
const BUILDING_STAGGER: float = 0.07
const BUILDING_RISE_SECONDS: float = 0.4
const WINDOWS_START: float = 0.65
const WINDOW_STAGGER: float = 0.025
const LETTERS_START: float = 0.8
const LETTER_STAGGER: float = 0.05
const LETTER_SECONDS: float = 0.42
## How far (design units) each letter drops from, and its starting scale.
const LETTER_DROP: float = 60.0
const LETTER_START_SCALE: float = 0.4

# --- Idle animation ----------------------------------------------------------------
## Chimney smoke: puffs in flight, seconds per puff, how high it rises,
## start / end radius.
const SMOKE_PUFFS: int = 3
const SMOKE_CYCLE_SECONDS: float = 2.6
const SMOKE_RISE: float = 46.0
const SMOKE_START_RADIUS: float = 5.0
const SMOKE_END_RADIUS: float = 12.0
const SMOKE_DRIFT: float = 14.0
## Flag waving speed (radians per second) and amplitude (design units).
const FLAG_WAVE_SPEED: float = 5.0
const FLAG_WAVE_AMOUNT: float = 3.0

## Kinds of skyline pieces drawn by [method _draw_piece].
enum Piece { TREE_ROUND, HOUSE, TOWNHOUSE, CLOCK_TOWER, SHOP, COTTAGE, LIBRARY, TREE_TALL, TREE_SMALL }

## The skyline, left to right: kind, centre x and size (width, wall height).
## Order here is also the order they pop up in.
const SKYLINE: Array[Dictionary] = [
	{"piece": Piece.TREE_ROUND, "x": 112.0, "size": Vector2(52, 46)},
	{"piece": Piece.HOUSE, "x": 186.0, "size": Vector2(78, 52)},
	{"piece": Piece.TOWNHOUSE, "x": 262.0, "size": Vector2(60, 98)},
	{"piece": Piece.CLOCK_TOWER, "x": 322.0, "size": Vector2(46, 120)},
	{"piece": Piece.SHOP, "x": 402.0, "size": Vector2(96, 58)},
	{"piece": Piece.COTTAGE, "x": 490.0, "size": Vector2(70, 46)},
	{"piece": Piece.LIBRARY, "x": 566.0, "size": Vector2(62, 80)},
	{"piece": Piece.TREE_TALL, "x": 627.0, "size": Vector2(40, 86)},
	{"piece": Piece.TREE_SMALL, "x": 664.0, "size": Vector2(30, 40)},
]

## Pitched roof height as a share of the wall width.
const ROOF_PITCH_RATIO: float = 0.48
## Clock tower spire height as a share of its width.
const SPIRE_RATIO: float = 0.95

## Frames to wait before the still picture can be shown.
const STILL_FRAMES: int = 2

## Seconds since the reveal started ([constant REVEAL_SECONDS] or more = done).
var _elapsed: float = REVEAL_SECONDS
## Seconds of idle animation (smoke, flag), always running. Copy it from
## another logo to continue its smoke and flag seamlessly (the splash does
## this when it hands over to the menu's logo).
var idle_time: float = 0.0
var _revealing: bool = false
## True on the copy that paints the still picture: no smoke, no flag.
var _paints_still: bool = false
## Renders the still picture (null until the logo is revealed).
var _still: SubViewport
## Canvas size the picture was painted for, and whether it is ready.
var _still_size: Vector2 = Vector2.ZERO
var _still_ready: bool = false
var _title_font: FontVariation
## Index of the next window to be drawn this frame (windows light in this order).
var _window_counter: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_font = FontVariation.new()
	_title_font.base_font = get_theme_default_font()
	_title_font.variation_embolden = TITLE_EMBOLDEN
	resized.connect(queue_redraw)
	set_process(not _paints_still)


func _process(delta: float) -> void:
	idle_time += delta
	if _revealing:
		_elapsed += delta
		if _elapsed >= REVEAL_SECONDS:
			_elapsed = REVEAL_SECONDS
			_revealing = false
			revealed.emit()
	if is_visible_in_tree():
		if is_revealed() and _still_size != size:
			_paint_still()
		queue_redraw()


## Starts the reveal animation from an empty frame.
func play_reveal() -> void:
	_elapsed = 0.0
	_revealing = true
	queue_redraw()


## Jumps to the finished logo (emits [signal revealed] if a reveal was running).
func show_revealed() -> void:
	_elapsed = REVEAL_SECONDS
	if _revealing:
		_revealing = false
		revealed.emit()
	queue_redraw()


## True once the logo is fully drawn.
func is_revealed() -> bool:
	return not _revealing and _elapsed >= REVEAL_SECONDS


## Scale from design units to this control's pixels.
func get_design_scale() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.0
	return minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)


func _draw() -> void:
	var design_scale: float = get_design_scale()
	if design_scale <= 0.0:
		return
	var origin: Vector2 = (size - DESIGN_SIZE * design_scale) / 2.0
	_window_counter = 0
	if is_revealed() and _still_ready:
		_draw_moving_parts(origin, design_scale)
		draw_texture_rect(_still.get_texture(), Rect2(Vector2.ZERO, size), false)
		return
	_draw_ground(origin, design_scale)
	for index: int in SKYLINE.size():
		var rise: float = _rise_amount(index)
		if rise <= 0.0:
			continue
		var entry: Dictionary = SKYLINE[index]
		# Each piece is drawn around (0, 0) = its centre on the ground line,
		# squashed vertically while it grows.
		var anchor: Vector2 = origin + Vector2(float(entry["x"]), BASELINE_Y) * design_scale
		draw_set_transform(anchor, 0.0, Vector2(design_scale, design_scale * rise))
		_draw_piece(int(entry["piece"]) as Piece, entry["size"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_title(origin, design_scale)


# --- The still picture -------------------------------------------------------------

## Paints the finished logo into a texture at the screen's own resolution.
## Until it is ready the logo goes on drawing itself shape by shape.
func _paint_still() -> void:
	_still_size = size
	_still_ready = false
	if size.x < 1.0 or size.y < 1.0:
		return
	if _still != null:
		_still.queue_free()
	var pixels_per_unit: float = get_viewport().get_final_transform().get_scale().x
	var painting: SubViewport = SubViewport.new()
	painting.transparent_bg = true
	painting.size = Vector2i((size * pixels_per_unit).ceil())
	painting.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy: GameLogo = GameLogo.new()
	copy._paints_still = true
	copy.size = size * pixels_per_unit
	painting.add_child(copy)
	_still = painting
	add_child(painting)
	# Rendered during the next frame, so it can be shown from the one after.
	for _frame: int in STILL_FRAMES:
		await get_tree().process_frame
	_still_ready = _still == painting


## What keeps moving once the logo is up; it all sits behind the buildings.
func _draw_moving_parts(origin: Vector2, design_scale: float) -> void:
	for entry: Dictionary in SKYLINE:
		draw_set_transform(origin + Vector2(float(entry["x"]), BASELINE_Y) * design_scale, 0.0, Vector2.ONE * design_scale)
		var piece_size: Vector2 = entry["size"]
		match int(entry["piece"]):
			Piece.HOUSE:
				var chimney: Rect2 = _chimney_rect(piece_size)
				_draw_smoke(Vector2(chimney.get_center().x, chimney.position.y))
			Piece.CLOCK_TOWER:
				_draw_flag(Vector2(0.0, -piece_size.y - piece_size.x * SPIRE_RATIO))
	draw_set_transform(Vector2.ZERO)


# --- Animation curves -----------------------------------------------------------

## 0..1 progress of something that starts at [param start] and lasts [param duration].
func _progress(start: float, duration: float) -> float:
	return clampf((_elapsed - start) / duration, 0.0, 1.0)


## Vertical scale of skyline piece [param index] (overshoots a little, then settles).
func _rise_amount(index: int) -> float:
	var t: float = _progress(BUILDINGS_START + index * BUILDING_STAGGER, BUILDING_RISE_SECONDS)
	return Tween.interpolate_value(0.0, 1.0, t, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)


# --- Ground and skyline ----------------------------------------------------------

func _draw_ground(origin: Vector2, design_scale: float) -> void:
	var t: float = _progress(GROUND_START, GROUND_SECONDS)
	if t <= 0.0:
		return
	var eased: float = Tween.interpolate_value(0.0, 1.0, t, 1.0, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	var centre_x: float = (GROUND_LEFT + GROUND_RIGHT) / 2.0
	var half_width: float = (GROUND_RIGHT - GROUND_LEFT) / 2.0 * eased
	draw_set_transform(origin, 0.0, Vector2(design_scale, design_scale))
	var rect: Rect2 = Rect2(centre_x - half_width, BASELINE_Y - OUTLINE_WIDTH / 2.0, half_width * 2.0, GROUND_THICKNESS)
	_rounded_bar(rect, GROUND_COLOUR)


func _draw_piece(piece: Piece, piece_size: Vector2) -> void:
	match piece:
		Piece.TREE_ROUND:
			_draw_tree(piece_size, false)
		Piece.TREE_TALL:
			_draw_tree(piece_size, true)
		Piece.TREE_SMALL:
			_draw_tree(piece_size, false)
		Piece.HOUSE:
			_draw_house(piece_size, HOUSE_PEACH_COLOUR, ROOF_TILE_COLOUR, true)
		Piece.COTTAGE:
			_draw_house(piece_size, COTTAGE_COLOUR, ROOF_BLUE_COLOUR, false)
		Piece.TOWNHOUSE:
			_draw_flat_roof_block(piece_size, TOWNHOUSE_COLOUR, Vector2i(2, 3))
		Piece.LIBRARY:
			_draw_flat_roof_block(piece_size, LIBRARY_COLOUR, Vector2i(2, 2))
		Piece.CLOCK_TOWER:
			_draw_clock_tower(piece_size)
		Piece.SHOP:
			_draw_shop(piece_size)


## A tree: trunk plus a round (or tall oval) canopy with a lighter highlight.
func _draw_tree(piece_size: Vector2, tall: bool) -> void:
	var trunk_height: float = piece_size.y * 0.35
	_box(Rect2(-4.0, -trunk_height, 8.0, trunk_height), TRUNK_COLOUR)
	var radius: float = piece_size.x / 2.0
	var canopy_centre: Vector2 = Vector2(0.0, -trunk_height - (piece_size.y - trunk_height) / 2.0)
	if tall:
		var points: PackedVector2Array = _ellipse(canopy_centre, Vector2(radius, (piece_size.y - trunk_height) / 2.0 + 4.0))
		_poly(points, TREE_COLOUR)
		draw_circle(canopy_centre + Vector2(-radius * 0.3, -radius * 0.5), radius * 0.28, TREE_LIGHT_COLOUR)
	else:
		_circle(canopy_centre, radius, TREE_COLOUR)
		draw_circle(canopy_centre + Vector2(-radius * 0.32, -radius * 0.3), radius * 0.32, TREE_LIGHT_COLOUR)


## A house: walls, pitched roof, door, one window and (optionally) a
## chimney with drifting smoke.
func _draw_house(piece_size: Vector2, wall_colour: Color, roof_colour: Color, chimney: bool) -> void:
	var half: float = piece_size.x / 2.0
	var roof_height: float = piece_size.x * ROOF_PITCH_RATIO
	var roof_top: float = -piece_size.y - roof_height
	if chimney:
		var chimney_rect: Rect2 = _chimney_rect(piece_size)
		if not _paints_still:
			_draw_smoke(Vector2(chimney_rect.get_center().x, chimney_rect.position.y))
		_box(chimney_rect, ROOF_TILE_COLOUR.darkened(0.15))
	_box(Rect2(-half, -piece_size.y, piece_size.x, piece_size.y), wall_colour)
	var overhang: float = 6.0
	_poly(PackedVector2Array([
		Vector2(-half - overhang, -piece_size.y),
		Vector2(0.0, roof_top),
		Vector2(half + overhang, -piece_size.y),
	]), roof_colour)
	_box(Rect2(-half * 0.55 - DOOR_SIZE.x / 2.0, -DOOR_SIZE.y, DOOR_SIZE.x, DOOR_SIZE.y), DOOR_COLOUR)
	_window(Vector2(half * 0.42, -piece_size.y * 0.55))


func _chimney_rect(piece_size: Vector2) -> Rect2:
	var roof_height: float = piece_size.x * ROOF_PITCH_RATIO
	return Rect2(piece_size.x / 2.0 * 0.35, -piece_size.y - roof_height * 0.75, 12.0, roof_height * 0.6)


## A flat-roofed block (townhouse, library) with a grid of windows.
func _draw_flat_roof_block(piece_size: Vector2, wall_colour: Color, windows: Vector2i) -> void:
	var half: float = piece_size.x / 2.0
	_box(Rect2(-half, -piece_size.y, piece_size.x, piece_size.y), wall_colour)
	# Cornice along the roof line.
	_box(Rect2(-half - 4.0, -piece_size.y - 8.0, piece_size.x + 8.0, 8.0), wall_colour.darkened(0.25))
	var grid_width: float = windows.x * WINDOW_SIZE.x + (windows.x - 1) * WINDOW_GAP.x
	var top: float = -piece_size.y + 14.0
	for row: int in windows.y:
		for column: int in windows.x:
			var x: float = -grid_width / 2.0 + column * (WINDOW_SIZE.x + WINDOW_GAP.x) + WINDOW_SIZE.x / 2.0
			_window(Vector2(x, top + row * (WINDOW_SIZE.y + WINDOW_GAP.y) + WINDOW_SIZE.y / 2.0))


## The town's clock tower: tall body, clock face, pointed spire and a waving flag.
func _draw_clock_tower(piece_size: Vector2) -> void:
	var half: float = piece_size.x / 2.0
	var spire_top: float = -piece_size.y - piece_size.x * SPIRE_RATIO
	if not _paints_still:
		_draw_flag(Vector2(0.0, spire_top))
	_box(Rect2(-half, -piece_size.y, piece_size.x, piece_size.y), TOWER_COLOUR)
	_poly(PackedVector2Array([
		Vector2(-half - 5.0, -piece_size.y),
		Vector2(0.0, spire_top),
		Vector2(half + 5.0, -piece_size.y),
	]), ROOF_BLUE_COLOUR)
	var clock_centre: Vector2 = Vector2(0.0, -piece_size.y + 22.0)
	_circle(clock_centre, 12.0, CLOCK_FACE_COLOUR)
	draw_line(clock_centre, clock_centre + Vector2(0, -7), OUTLINE_COLOUR, 2.5, true)
	draw_line(clock_centre, clock_centre + Vector2(5, 2), OUTLINE_COLOUR, 2.5, true)
	_window(Vector2(0.0, -piece_size.y * 0.5))
	_box(Rect2(-DOOR_SIZE.x / 2.0, -DOOR_SIZE.y, DOOR_SIZE.x, DOOR_SIZE.y), DOOR_COLOUR)


## A shop with a striped awning and a wide shop window.
func _draw_shop(piece_size: Vector2) -> void:
	var half: float = piece_size.x / 2.0
	_box(Rect2(-half, -piece_size.y, piece_size.x, piece_size.y), SHOP_COLOUR)
	_box(Rect2(-half - 4.0, -piece_size.y - 7.0, piece_size.x + 8.0, 7.0), SHOP_COLOUR.darkened(0.3))
	# Awning: a strip of alternating stripes with a scalloped look from the outline.
	var awning_top: float = -piece_size.y + 12.0
	var awning_height: float = 14.0
	var stripes: int = 6
	var stripe_width: float = (piece_size.x + 8.0) / stripes
	for stripe: int in stripes:
		var colour: Color = FLAG_COLOUR if stripe % 2 == 0 else AWNING_STRIPE_COLOUR
		draw_rect(Rect2(-half - 4.0 + stripe * stripe_width, awning_top, stripe_width, awning_height), colour)
	_outline_rect(Rect2(-half - 4.0, awning_top, piece_size.x + 8.0, awning_height))
	# Wide shop window and the door.
	var window_rect: Rect2 = Rect2(-half + 10.0, awning_top + awning_height + 8.0, piece_size.x * 0.45, piece_size.y * 0.38)
	_box(window_rect, _next_window_colour())
	_box(Rect2(half - 12.0 - DOOR_SIZE.x, -DOOR_SIZE.y, DOOR_SIZE.x, DOOR_SIZE.y), DOOR_COLOUR)


## Smoke puffs rising from [param top] (the chimney's top centre).
func _draw_smoke(top: Vector2) -> void:
	for puff: int in SMOKE_PUFFS:
		var phase: float = fposmod(idle_time / SMOKE_CYCLE_SECONDS + float(puff) / SMOKE_PUFFS, 1.0)
		var radius: float = lerpf(SMOKE_START_RADIUS, SMOKE_END_RADIUS, phase)
		var position_offset: Vector2 = Vector2(phase * SMOKE_DRIFT, -phase * SMOKE_RISE - SMOKE_START_RADIUS)
		var colour: Color = SMOKE_COLOUR
		colour.a *= 1.0 - phase
		draw_circle(top + position_offset, radius, colour, true, -1.0, true)


## A little pennant on a pole whose tip waves.
func _draw_flag(pole_bottom: Vector2) -> void:
	var pole_top: Vector2 = pole_bottom + Vector2(0, -26)
	draw_line(pole_bottom, pole_top, OUTLINE_COLOUR, 3.0, true)
	var wave: float = sin(idle_time * FLAG_WAVE_SPEED) * FLAG_WAVE_AMOUNT
	_poly(PackedVector2Array([
		pole_top,
		pole_top + Vector2(22, 5 + wave),
		pole_top + Vector2(0, 12),
	]), FLAG_COLOUR)


# --- Title ------------------------------------------------------------------------

## The title, one letter at a time so each can drop in on its own.
func _draw_title(origin: Vector2, design_scale: float) -> void:
	var title: String = GameInfo.get_title()
	var font_size: int = _fit_title_font_size(title, design_scale)
	if font_size <= 0:
		return
	var spacing: float = TITLE_LETTER_SPACING * design_scale
	var advances: Array[float] = []
	var total_width: float = 0.0
	for index: int in title.length():
		var advance: float = _title_font.get_char_size(title.unicode_at(index), font_size).x
		advances.append(advance)
		total_width += advance + (spacing if index > 0 else 0.0)
	var pen: Vector2 = origin + Vector2(DESIGN_SIZE.x / 2.0, TITLE_BASELINE_Y) * design_scale
	pen.x -= total_width / 2.0
	var outline: int = roundi(TITLE_OUTLINE_SIZE * design_scale)
	for index: int in title.length():
		var letter: String = title[index]
		if letter != " ":
			_draw_letter(letter, index, pen, advances[index], font_size, outline, design_scale)
		pen.x += advances[index] + spacing
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Largest font size (pixels) at which [param title] fits the logo width.
func _fit_title_font_size(title: String, design_scale: float) -> int:
	var wanted: float = TITLE_FONT_SIZE * design_scale
	var width: float = _title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(wanted)).x
	var max_width: float = TITLE_MAX_WIDTH * design_scale
	if width > max_width and width > 0.0:
		wanted *= max_width / width
	return floori(wanted)


func _draw_letter(letter: String, index: int, pen: Vector2, advance: float, font_size: int, outline: int, design_scale: float) -> void:
	var t: float = _progress(LETTERS_START + index * LETTER_STAGGER, LETTER_SECONDS)
	if t <= 0.0:
		return
	var drop: float = Tween.interpolate_value(-LETTER_DROP, LETTER_DROP, t, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	var letter_scale: float = Tween.interpolate_value(LETTER_START_SCALE, 1.0 - LETTER_START_SCALE, t, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	var alpha: float = clampf(t * 3.0, 0.0, 1.0)
	# Scale each letter about its own centre so it "pops" into place.
	var centre: Vector2 = pen + Vector2(advance / 2.0, -font_size * 0.35 + drop * design_scale)
	draw_set_transform(centre, 0.0, Vector2(letter_scale, letter_scale))
	var local_pen: Vector2 = Vector2(-advance / 2.0, font_size * 0.35)
	var shadow: Color = TITLE_SHADOW_COLOUR
	shadow.a = alpha
	var fill: Color = TITLE_FILL_COLOUR
	fill.a = alpha
	var shadow_offset: Vector2 = TITLE_SHADOW_OFFSET * design_scale
	draw_char_outline(_title_font, local_pen + shadow_offset, letter, font_size, outline, shadow)
	draw_char_outline(_title_font, local_pen, letter, font_size, outline, shadow)
	draw_char(_title_font, local_pen, letter, font_size, fill)


# --- Drawing helpers (design units) ---------------------------------------------

## A window; windows light up one by one during the reveal.
func _window(centre: Vector2) -> void:
	_box(Rect2(centre - WINDOW_SIZE / 2.0, WINDOW_SIZE), _next_window_colour())


## Colour of the next window drawn this frame: dark until its turn to light up.
func _next_window_colour() -> Color:
	var lit_at: float = WINDOWS_START + _window_counter * WINDOW_STAGGER
	_window_counter += 1
	return WINDOW_LIT_COLOUR if _elapsed >= lit_at else WINDOW_DARK_COLOUR


func _box(rect: Rect2, fill: Color) -> void:
	draw_rect(rect, fill)
	_outline_rect(rect)


func _outline_rect(rect: Rect2) -> void:
	draw_rect(rect, OUTLINE_COLOUR, false, OUTLINE_WIDTH, true)


func _poly(points: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(points, fill)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, OUTLINE_COLOUR, OUTLINE_WIDTH, true)


func _circle(centre: Vector2, radius: float, fill: Color) -> void:
	draw_circle(centre, radius, fill, true, -1.0, true)
	draw_arc(centre, radius, 0.0, TAU, CIRCLE_SEGMENTS, OUTLINE_COLOUR, OUTLINE_WIDTH, true)


## A bar with fully rounded ends (the ground strip).
func _rounded_bar(rect: Rect2, fill: Color) -> void:
	var radius: float = rect.size.y / 2.0
	var points: PackedVector2Array = PackedVector2Array()
	var half_segments: int = CIRCLE_SEGMENTS / 2
	for step: int in half_segments + 1:
		var angle: float = PI / 2.0 + PI * step / half_segments
		points.append(Vector2(rect.position.x + radius, rect.get_center().y) + Vector2.from_angle(angle) * radius)
	for step: int in half_segments + 1:
		var angle: float = -PI / 2.0 + PI * step / half_segments
		points.append(Vector2(rect.end.x - radius, rect.get_center().y) + Vector2.from_angle(angle) * radius)
	_poly(points, fill)


func _ellipse(centre: Vector2, radii: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for step: int in CIRCLE_SEGMENTS:
		points.append(centre + Vector2.from_angle(TAU * step / CIRCLE_SEGMENTS) * radii)
	return points
