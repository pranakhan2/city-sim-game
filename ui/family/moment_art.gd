## The little drawn animation at the top of a [MomentCard] (procedural,
## no image assets).
##
## Two soft discs stand for the people the moment is about (in their
## colours), with a gentle effect around them: hearts rising for a
## wedding, sparkles for a new child or someone growing up, a warm glow
## for a newcomer or someone moving in, and slowly drifting petals in
## muted tones for a farewell. Everything loops calmly until the card goes.
class_name MomentArt
extends Control

## How many particles float about, and how long one takes to cross.
const PARTICLE_COUNT: int = 14
const PARTICLE_SECONDS: float = 4.0

## People discs: radius, gap between them, and their gentle sway.
const PERSON_RADIUS: float = 26.0
const PERSON_GAP: float = 64.0
const SWAY_PIXELS: float = 3.0
const SWAY_SPEED: float = 1.6

## Particle sizes.
const HEART_SIZE: float = 14.0
const SPARKLE_SIZE: float = 7.0
const PETAL_SIZE: float = 6.0

## Colours.
const HEART_COLOUR: Color = Color(0.93, 0.36, 0.48)
const SPARKLE_COLOUR: Color = Color(1.0, 0.82, 0.3)
const GLOW_COLOUR: Color = Color(1.0, 0.9, 0.6, 0.35)
const PETAL_COLOURS: Array[Color] = [Color(0.86, 0.8, 0.88), Color(0.8, 0.84, 0.9), Color(0.92, 0.88, 0.8)]
const FALLBACK_PERSON: Color = Color(0.6, 0.65, 0.75)
const HEAD_LIGHTEN: float = 0.35
const FAREWELL_FADE: float = 0.55

var _kind: String = ""
var _colours: Array[Color] = []
var _time: float = 0.0
## Per particle: a random lane (0..1) and phase (0..1).
var _lanes: PackedFloat32Array = PackedFloat32Array()
var _phases: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	for _index: int in PARTICLE_COUNT:
		_lanes.append(rng.randf())
		_phases.append(rng.randf())


## Starts the animation for a moment of [param kind] ([constant MomentCard.KIND_WEDDING]...).
func play(kind: String, colours: Array[Color]) -> void:
	_kind = kind
	_colours = colours
	_time = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size / 2.0
	if _kind == MomentCard.KIND_NEWCOMER or _kind == MomentCard.KIND_MOVED_IN:
		draw_circle(centre, PERSON_RADIUS * 2.6 + sin(_time * SWAY_SPEED) * SWAY_PIXELS * 2.0, GLOW_COLOUR)
	_draw_particles(false)
	_draw_people(centre)
	_draw_particles(true)


func _draw_people(centre: Vector2) -> void:
	var people: Array[Color] = _colours if not _colours.is_empty() else [FALLBACK_PERSON]
	var count: int = mini(people.size(), 3)
	for index: int in count:
		var x: float = (index - (count - 1) / 2.0) * PERSON_GAP
		var sway: float = sin(_time * SWAY_SPEED + index) * SWAY_PIXELS
		var body: Color = people[index]
		if _kind == MomentCard.KIND_FAREWELL:
			body = body.lerp(Color.WHITE, FAREWELL_FADE)
		var base: Vector2 = centre + Vector2(x, PERSON_RADIUS * 0.6 + sway)
		draw_circle(base, PERSON_RADIUS, body)
		draw_circle(base - Vector2(0.0, PERSON_RADIUS * 1.35), PERSON_RADIUS * 0.6, body.lightened(HEAD_LIGHTEN))


## Particles behind ([param front] false) or in front of the people.
func _draw_particles(front: bool) -> void:
	for index: int in PARTICLE_COUNT:
		if (index % 2 == 0) != front:
			continue
		var phase: float = fposmod(_phases[index] + _time / PARTICLE_SECONDS, 1.0)
		var x: float = _lanes[index] * size.x
		var fade: float = sin(phase * PI)
		match _kind:
			MomentCard.KIND_WEDDING:
				_draw_heart(Vector2(x + sin(phase * TAU) * 8.0, size.y * (1.0 - phase)), HEART_SIZE, Color(HEART_COLOUR, fade))
			MomentCard.KIND_FAREWELL:
				var colour: Color = PETAL_COLOURS[index % PETAL_COLOURS.size()]
				draw_circle(Vector2(x + sin(phase * TAU + index) * 14.0, size.y * phase), PETAL_SIZE, Color(colour, fade * 0.8))
			_:
				_draw_sparkle(Vector2(x, size.y * (0.9 - phase * 0.8)), SPARKLE_SIZE * (0.6 + fade * 0.6), Color(SPARKLE_COLOUR, fade))


func _draw_heart(at: Vector2, heart_size: float, colour: Color) -> void:
	var lobe: float = heart_size * 0.3
	draw_circle(at + Vector2(-lobe, 0.0), lobe, colour)
	draw_circle(at + Vector2(lobe, 0.0), lobe, colour)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-lobe * 2.0, lobe * 0.3), at + Vector2(lobe * 2.0, lobe * 0.3), at + Vector2(0.0, lobe * 2.6)]), colour)


func _draw_sparkle(at: Vector2, radius: float, colour: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 8:
		var length: float = radius if corner % 2 == 0 else radius * 0.35
		points.append(at + Vector2.UP.rotated(corner * PI / 4.0) * length)
	draw_colored_polygon(points, colour)
