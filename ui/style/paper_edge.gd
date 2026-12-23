## Draws big sheets of paper with a scalloped, ink-lined edge, like an
## awning or a page cut with fancy scissors (the main menu and the splash).
class_name PaperEdge
extends RefCounted

## Which side of its edge a sheet covers.
enum Covers { LEFT, TOP, BOTTOM }

## Width and depth of one scallop, and the edge's hard shadow (points).
const SCALLOP_WIDTH: float = 46.0
const SCALLOP_DEPTH: float = 13.0
const SHADOW: float = 5.0
const SHADOW_ALPHA: float = 0.22
## Points along each scallop.
const STEPS: int = 12
## How far the sheet runs past the screen, so its ends are never seen (points).
const OVERHANG: float = 60.0


## Draws a sheet of [param colour] on [param canvas] covering everything on
## [param side] of [param edge] (an x for LEFT, a y for TOP and BOTTOM, in
## canvas units), on a surface of [param area].
static func draw_sheet(canvas: CanvasItem, side: Covers, edge: float, area: Vector2, colour: Color = UiStyle.SHEET) -> void:
	var length: float = area.y if side == Covers.LEFT else area.x
	var width: float = UiStyle.px(SCALLOP_WIDTH)
	var depth: float = UiStyle.px(SCALLOP_DEPTH)
	var overhang: float = UiStyle.px(OVERHANG)
	var outwards: float = -1.0 if side == Covers.BOTTOM else 1.0
	var line: PackedVector2Array = PackedVector2Array()
	var along: float = -width
	while along <= length + width:
		var out: float = edge + absf(sin(along / width * PI)) * depth * outwards
		line.append(Vector2(out, along) if side == Covers.LEFT else Vector2(along, out))
		along += width / STEPS
	var back: float = area.y + overhang if side == Covers.BOTTOM else -overhang
	var sheet: PackedVector2Array = line.duplicate()
	for end: float in [length + overhang, -overhang]:
		sheet.append(Vector2(back, end) if side == Covers.LEFT else Vector2(end, back))
	var fall: Vector2 = Vector2.RIGHT if side == Covers.LEFT else Vector2.DOWN * outwards
	canvas.draw_set_transform(fall * UiStyle.px(SHADOW))
	canvas.draw_colored_polygon(sheet, Color(UiStyle.INK, SHADOW_ALPHA))
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_colored_polygon(sheet, colour)
	canvas.draw_polyline(line, UiStyle.INK, UiStyle.px(UiStyle.BORDER), true)
