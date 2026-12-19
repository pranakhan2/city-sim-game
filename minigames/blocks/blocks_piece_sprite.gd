## Draws a whole [BlocksPiece]; used for the piece being dragged.
##
## The node's position is the CENTRE of the piece, so it can be scaled up
## from tray size to board size around its middle. [method draw_piece] is
## also used directly by the tray and the board's ghost preview.
class_name BlocksPieceSprite
extends Node2D

## Opacity of the shadow drawn under a lifted piece.
const SHADOW_ALPHA: float = 0.22

## How far the shadow is offset from the piece, relative to the cell size.
const SHADOW_OFFSET_RATIO: float = 0.18

## The piece to draw.
var piece: BlocksPiece:
	set(value):
		piece = value
		queue_redraw()

## Size of one cell in pixels (at scale 1).
var cell_size: float = 64.0:
	set(value):
		cell_size = value
		queue_redraw()


## Draws [param p_piece] on [param canvas] with its top-left corner at
## [param top_left] and cells of [param p_cell_size] pixels.
## [param usable] false = greyed out; [param alpha] fades it (ghost preview).
static func draw_piece(canvas: CanvasItem, p_piece: BlocksPiece, top_left: Vector2, p_cell_size: float, usable: bool = true, alpha: float = 1.0) -> void:
	for offset: Vector2i in p_piece.cells:
		var rect: Rect2 = Rect2(top_left + Vector2(offset) * p_cell_size, Vector2.ONE * p_cell_size)
		BlocksMaterialArt.draw_block(canvas, rect, p_piece.material, usable, alpha)


## Pixel size of [param p_piece]'s bounding box at [param p_cell_size].
static func pixel_size(p_piece: BlocksPiece, p_cell_size: float) -> Vector2:
	return Vector2(p_piece.extent) * p_cell_size


func _draw() -> void:
	if piece == null:
		return
	var top_left: Vector2 = -pixel_size(piece, cell_size) / 2.0
	var shadow: Color = Color(0.0, 0.0, 0.0, SHADOW_ALPHA)
	var shadow_offset: Vector2 = Vector2.ONE * cell_size * SHADOW_OFFSET_RATIO
	for offset: Vector2i in piece.cells:
		draw_rect(Rect2(top_left + shadow_offset + Vector2(offset) * cell_size, Vector2.ONE * cell_size), shadow)
	draw_piece(self, piece, top_left, cell_size)
