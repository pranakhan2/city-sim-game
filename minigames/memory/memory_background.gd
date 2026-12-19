## Backdrop for the "Library Memory" mini-game: a dim wall of bookshelves.
##
## Rows of book spines in muted colours on dark wood, drawn procedurally and
## faded back so the cards in front stay the focus. Uses a fixed seed so the
## shelves look the same every time and do not shimmer when resized.
class_name MemoryBackground
extends Control

## Wall / shelf wood colour.
const WOOD_COLOUR: Color = Color(0.25, 0.18, 0.14)

## Darker plank under each row of books.
const SHELF_COLOUR: Color = Color(0.17, 0.12, 0.09)

## Muted spine colours (books on the wall, not game pieces).
const SPINE_COLOURS: Array[Color] = [
	Color(0.42, 0.22, 0.2), Color(0.22, 0.32, 0.42), Color(0.27, 0.38, 0.27),
	Color(0.45, 0.37, 0.22), Color(0.33, 0.25, 0.37), Color(0.4, 0.4, 0.36),
]

## How strongly spines show over the wood (0 = invisible, 1 = full colour).
const SPINE_OPACITY: float = 0.4

## Height of one shelf row, including the plank.
const ROW_HEIGHT: float = 120.0

## Thickness of the shelf plank.
const PLANK_HEIGHT: float = 14.0

## Range of spine widths and heights (as a fraction of the row).
const SPINE_MIN_WIDTH: float = 14.0
const SPINE_MAX_WIDTH: float = 30.0
const SPINE_MIN_HEIGHT_RATIO: float = 0.6
const SPINE_MAX_HEIGHT_RATIO: float = 0.88

## Gap between neighbouring spines.
const SPINE_GAP: float = 2.0

## Fixed seed so the shelves are identical on every redraw.
const SHELF_SEED: int = 1337


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WOOD_COLOUR)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SHELF_SEED
	var shelf_top: float = 0.0
	while shelf_top < size.y:
		_draw_shelf_row(rng, shelf_top)
		shelf_top += ROW_HEIGHT


func _draw_shelf_row(rng: RandomNumberGenerator, top: float) -> void:
	var plank_y: float = top + ROW_HEIGHT - PLANK_HEIGHT
	var x: float = 0.0
	while x < size.x:
		var width: float = rng.randf_range(SPINE_MIN_WIDTH, SPINE_MAX_WIDTH)
		var height: float = (ROW_HEIGHT - PLANK_HEIGHT) * rng.randf_range(SPINE_MIN_HEIGHT_RATIO, SPINE_MAX_HEIGHT_RATIO)
		var colour: Color = WOOD_COLOUR.lerp(SPINE_COLOURS[rng.randi() % SPINE_COLOURS.size()], SPINE_OPACITY)
		draw_rect(Rect2(x, plank_y - height, width - SPINE_GAP, height), colour)
		x += width
	draw_rect(Rect2(0, plank_y, size.x, PLANK_HEIGHT), SHELF_COLOUR)
