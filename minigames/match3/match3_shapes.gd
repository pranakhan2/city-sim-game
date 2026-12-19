## Polygon helpers shared by the Café Match drawing code (pieces, star bar).
##
## Everything is procedural so the mini-game needs no image assets.
class_name Match3Shapes
extends RefCounted

## Points around a circle used for smooth round shapes.
const ROUND_SEGMENTS: int = 32

## Points along each rounded corner of a rounded square.
const CORNER_SEGMENTS: int = 8

## How far the inner points of a star sit, relative to its outer radius.
const STAR_INNER_RATIO: float = 0.48

## Number of points on drawn stars.
const STAR_POINTS: int = 5


## Outline of a [constant STAR_POINTS]-pointed star centred on [param centre],
## pointing up.
static func star(centre: Vector2, outer_radius: float, inner_ratio: float = STAR_INNER_RATIO) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var corner_count: int = STAR_POINTS * 2
	for i: int in corner_count:
		var angle: float = -PI / 2.0 + TAU * float(i) / float(corner_count)
		var radius: float = outer_radius if i % 2 == 0 else outer_radius * inner_ratio
		points.append(centre + Vector2.from_angle(angle) * radius)
	return points


## Outline of an ellipse with radii [param radii], rotated by [param rotation] radians.
static func ellipse(centre: Vector2, radii: Vector2, rotation: float = 0.0) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in ROUND_SEGMENTS:
		var angle: float = TAU * float(i) / float(ROUND_SEGMENTS)
		var point: Vector2 = Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
		points.append(centre + point.rotated(rotation))
	return points


## Outline of a square of half-size [param half_size] with rounded corners.
static func rounded_square(centre: Vector2, half_size: float, corner_radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var inner: float = half_size - corner_radius
	var corner_steps: int = CORNER_SEGMENTS
	# Corner centres clockwise from bottom-right (y grows downwards).
	var corners: Array[Vector2] = [Vector2(inner, inner), Vector2(-inner, inner), Vector2(-inner, -inner), Vector2(inner, -inner)]
	for corner_index: int in corners.size():
		var start_angle: float = PI / 2.0 * corner_index
		for step: int in corner_steps + 1:
			var angle: float = start_angle + PI / 2.0 * float(step) / float(corner_steps)
			points.append(centre + corners[corner_index] + Vector2.from_angle(angle) * corner_radius)
	return points


## Outline of a triangle like a cake slice, apex at the top.
static func wedge(centre: Vector2, half_width: float, half_height: float) -> PackedVector2Array:
	return PackedVector2Array([
		centre + Vector2(0.0, -half_height),
		centre + Vector2(half_width, half_height),
		centre + Vector2(-half_width, half_height),
	])


## Returns [param points] scaled about [param centre] (used for outlines/highlights).
static func scaled(points: PackedVector2Array, centre: Vector2, factor: float) -> PackedVector2Array:
	var result: PackedVector2Array = []
	for point: Vector2 in points:
		result.append(centre + (point - centre) * factor)
	return result


## Draws [param points] as a filled shape with an outline on [param canvas].
static func draw_outlined(canvas: CanvasItem, points: PackedVector2Array, fill: Color, outline: Color, outline_width: float) -> void:
	canvas.draw_colored_polygon(points, fill)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, outline, outline_width, true)
