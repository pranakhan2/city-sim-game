## The boot splash: the game logo builds itself on a twilight background
## over a scalloped strip of paper (the main menu's paper sheets),
## then glides into its place on the main menu while the background fades
## away to reveal the menu.
##
## The main menu adds this as its top-most child the first time it opens
## after the game starts ([method should_play]); it never replays when the
## player comes back to the menu from the city. It lasts about 2.5 seconds
## and any click, tap, key or gamepad button skips straight to the glide.
##
## Web: browsers keep audio locked until the first user gesture.
## [code]AudioManager[/code] watches raw input (_input) before the GUI sees
## it, so tapping the splash to skip also unlocks the music.
##
## The background colour matches the engine boot splash
## ([code]application/boot_splash/bg_color[/code]) so there is no flash
## between the engine starting and the first frame.
class_name SplashScreen
extends Control

## The reveal is done and the glide into the menu has begun.
signal outro_started
## The splash is finished; it frees itself right after emitting this.
signal finished

## Background colour - keep equal to application/boot_splash/bg_color.
const BACKGROUND_COLOUR: Color = Color(0.13, 0.15, 0.25)
## Colour of the soft glow behind the logo.
const GLOW_COLOUR: Color = Color(0.36, 0.33, 0.55, 0.8)
## Star colour (alpha twinkles).
const STAR_COLOUR: Color = Color(1.0, 0.95, 0.8)

## Frames rendered before the animation starts. The first frames compile
## shaders and build the menu's 3D backdrop behind the splash; starting
## the clock after them keeps the animation from stuttering.
const WARM_UP_FRAMES: int = 3
## How long the finished logo is held before gliding to the menu.
const HOLD_SECONDS: float = 0.45
## Length of the glide into the menu (normal, and after a skip).
const OUTRO_SECONDS: float = 0.7
const OUTRO_SKIP_SECONDS: float = 0.45
## Logo width as a share of the screen width, and its largest width (points).
const LOGO_WIDTH_RATIO: float = 0.84
const LOGO_MAX_WIDTH: float = 640.0
## Glow size as a multiple of the logo width, and its fade-in time.
const GLOW_SIZE_RATIO: float = 1.5
const GLOW_FADE_SECONDS: float = 0.6

## Stars: how many, the random seed (same sky every time), the share of
## the screen height they appear in (top part), size range and twinkle speed.
const STAR_COUNT: int = 46
const STAR_SEED: int = 20261220
const STAR_AREA_HEIGHT_RATIO: float = 0.75
const STAR_MIN_RADIUS: float = 1.2
const STAR_MAX_RADIUS: float = 2.8
const STAR_TWINKLE_SPEED: float = 2.2

## The paper hill along the bottom: how much of the screen it covers, and
## how far (points) it slides up from below while the logo builds itself.
const PAPER_HEIGHT_RATIO: float = 0.16
const PAPER_RISE: float = 90.0

## Set once the splash has been shown in this run of the game.
static var _has_played: bool = false

var _background: Control
var _glow: TextureRect
var _paper: Control
var _logo: GameLogo
## Where the logo should end up (the menu's own logo).
var _target_logo: GameLogo
var _star_points: Array[Vector3] = []
var _time: float = 0.0
var _outro_running: bool = false
var _started: bool = false


## True if the splash should play for [param menu]: only the first time in
## this run, and only when the menu is the scene the game booted into (not
## when a tool or test instances the menu inside another scene).
static func should_play(menu: Node) -> bool:
	return not _has_played and menu.is_inside_tree() and menu.get_tree().current_scene == menu


func _ready() -> void:
	_has_played = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Swallow every click and tap so nothing underneath is pressed by accident.
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_background()
	_logo = GameLogo.new()
	add_child(_logo)
	_make_stars()
	resized.connect(_layout)
	_layout()


## Plays the splash, ending with the logo landing on [param target_logo]
## (the menu's logo, which should be hidden until [signal finished]).
func play(target_logo: GameLogo) -> void:
	_target_logo = target_logo
	for _frame: int in WARM_UP_FRAMES:
		await get_tree().process_frame
	_started = true
	var glow_tween: Tween = create_tween()
	glow_tween.tween_property(_glow, "modulate:a", 1.0, GLOW_FADE_SECONDS)
	_logo.play_reveal()
	await _logo.revealed
	if _outro_running:
		return
	await get_tree().create_timer(HOLD_SECONDS).timeout
	_start_outro(OUTRO_SECONDS)


## Skips to the end of the reveal and starts the glide into the menu.
func skip() -> void:
	if _outro_running:
		return
	_logo.show_revealed()
	_start_outro(OUTRO_SKIP_SECONDS)


func _process(delta: float) -> void:
	_time += delta
	_background.queue_redraw()
	_paper.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var is_press: bool = (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed()
	if is_press:
		accept_event()
		skip()


func _unhandled_input(event: InputEvent) -> void:
	var is_press: bool = (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo()
	if is_press:
		get_viewport().set_input_as_handled()
		skip()


# --- Building --------------------------------------------------------------------

func _build_background() -> void:
	_background = Control.new()
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.draw.connect(_draw_background)
	add_child(_background)
	_glow = TextureRect.new()
	_glow.texture = _make_glow_texture()
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.modulate.a = 0.0
	_background.add_child(_glow)
	_paper = Control.new()
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_paper)
	_background.add_child(_paper)


func _make_glow_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, GLOW_COLOUR)
	var edge: Color = GLOW_COLOUR
	edge.a = 0.0
	gradient.set_color(1, edge)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


## Random but repeatable star positions: x, y (0..1 of the screen) and radius.
func _make_stars() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = STAR_SEED
	for _star: int in STAR_COUNT:
		_star_points.append(Vector3(rng.randf(), rng.randf() * STAR_AREA_HEIGHT_RATIO, rng.randf_range(STAR_MIN_RADIUS, STAR_MAX_RADIUS)))


## Centres the logo (and its glow) on screen at a size that fits.
func _layout() -> void:
	if _outro_running:
		return
	var screen: Vector2 = size
	var width: float = minf(screen.x * LOGO_WIDTH_RATIO, UiStyle.px(LOGO_MAX_WIDTH))
	var logo_size: Vector2 = GameLogo.DESIGN_SIZE * (width / GameLogo.DESIGN_SIZE.x)
	_logo.size = logo_size
	_logo.position = (screen - logo_size) / 2.0
	var glow_size: Vector2 = Vector2.ONE * width * GLOW_SIZE_RATIO
	_glow.size = glow_size
	_glow.position = (screen - glow_size) / 2.0


func _draw_background() -> void:
	_background.draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOUR)
	if not _started:
		return
	for index: int in _star_points.size():
		var star: Vector3 = _star_points[index]
		var colour: Color = STAR_COLOUR
		# Each star twinkles at its own phase, and they fade in with the glow.
		colour.a = (0.45 + 0.55 * sin(_time * STAR_TWINKLE_SPEED + index * 1.7)) * _glow.modulate.a
		_background.draw_circle(Vector2(star.x, star.y) * size, UiStyle.px(star.z), colour, true, -1.0, true)


func _draw_paper() -> void:
	var paper_top: float = size.y * (1.0 - PAPER_HEIGHT_RATIO) + UiStyle.px(PAPER_RISE) * (1.0 - _glow.modulate.a)
	PaperEdge.draw_sheet(_paper, PaperEdge.Covers.BOTTOM, paper_top, size)


# --- Outro -----------------------------------------------------------------------

## Glides the logo onto the menu's logo while the background fades out.
func _start_outro(seconds: float) -> void:
	_outro_running = true
	# The menu underneath can be used as soon as the glide starts.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	outro_started.emit()
	var tween: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_background, "modulate:a", 0.0, seconds)
	if is_instance_valid(_target_logo) and _target_logo.get_design_scale() > 0.0:
		var target: Rect2 = _drawn_logo_rect(_target_logo)
		var logo_scale: float = target.size.x / _logo.size.x
		tween.tween_property(_logo, "position", target.position, seconds)
		tween.tween_property(_logo, "scale", Vector2.ONE * logo_scale, seconds)
	else:
		tween.tween_property(_logo, "modulate:a", 0.0, seconds)
	await tween.finished
	if is_instance_valid(_target_logo):
		_target_logo.idle_time = _logo.idle_time
	finished.emit()
	queue_free()


## The rectangle (in this control's coordinates) where [param logo] actually
## draws: logos keep their aspect ratio and centre inside their own rect.
func _drawn_logo_rect(logo: GameLogo) -> Rect2:
	var drawn_size: Vector2 = GameLogo.DESIGN_SIZE * logo.get_design_scale()
	var global_top_left: Vector2 = logo.global_position + (logo.size - drawn_size) / 2.0
	return Rect2(global_top_left - global_position, drawn_size)
