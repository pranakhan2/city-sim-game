## A StyleBox made of several [StyleBoxFlat]s on top of each other, so one
## theme entry can have a moulded lip and a highlight (toybox look) or an
## inner ornamental frame (lantern look).
@tool
class_name LayeredStyleBox
extends StyleBox

## Boxes drawn back to front.
@export var layers: Array[StyleBoxFlat] = []
## Inset of each layer: left, top, right, bottom.
@export var insets: Array[Vector4] = []
## Height of each layer as a share of its inset rect (1 = all of it).
@export var heights: Array[float] = []
## Inner hairline frame with stepped corners (transparent = none).
@export var ornament_colour: Color = Color.TRANSPARENT
## Distance of that frame from the edge, and the size of its corner steps.
@export var ornament_inset: float = 5.0
@export var ornament_step: float = 7.0


## Adds [param box] in front of the others.
func add_layer(box: StyleBoxFlat, inset: Vector4 = Vector4.ZERO, height: float = 1.0) -> void:
	layers.append(box)
	insets.append(inset)
	heights.append(height)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	for index: int in layers.size():
		var inset: Vector4 = insets[index]
		var area: Rect2 = rect.grow_individual(-inset.x, -inset.y, -inset.z, -inset.w)
		area.size.y *= heights[index]
		if area.size.x > 0.0 and area.size.y > 0.0:
			layers[index].draw(to_canvas_item, area)
	if ornament_colour.a > 0.0:
		_draw_ornament(to_canvas_item, rect.grow(-ornament_inset))


func _draw_ornament(item: RID, rect: Rect2) -> void:
	var s: float = ornament_step
	var a: Vector2 = rect.position
	var b: Vector2 = rect.end
	var points: PackedVector2Array = [
		Vector2(a.x + s, a.y), Vector2(b.x - s, a.y), Vector2(b.x - s, a.y + s), Vector2(b.x, a.y + s),
		Vector2(b.x, b.y - s), Vector2(b.x - s, b.y - s), Vector2(b.x - s, b.y), Vector2(a.x + s, b.y),
		Vector2(a.x + s, b.y - s), Vector2(a.x, b.y - s), Vector2(a.x, a.y + s), Vector2(a.x + s, a.y + s), Vector2(a.x + s, a.y)]
	RenderingServer.canvas_item_add_polyline(item, points, PackedColorArray([ornament_colour]), 1.0, true)
	for corner: Vector2 in [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]:
		var towards: Vector2 = (rect.get_center() - corner).sign()
		RenderingServer.canvas_item_add_circle(item, corner + towards * s * 0.35, 1.3, ornament_colour, true)
