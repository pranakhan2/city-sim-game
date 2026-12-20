## The floating, draggable "bug" button that opens the debug panel.
##
## Tap it to open the panel (it hides while the panel is open; the panel
## has its own Close button); drag it anywhere (it remembers where,
## as a share of the screen, so it lands in the same place in portrait and
## landscape). It always stays inside the screen's safe area. Starts on the
## right edge, below the middle, out of the way of the HUD bar at the top.
##
## One gesture = one action: events go through [MinigamePointer], which
## ignores the emulated mouse / touch copies of each press.
class_name DebugBugButton
extends Control

## Tapped (not dragged): open or close the panel.
signal tapped

## Diameter of the button (comfortably above the 48 px touch minimum).
const BUTTON_SIZE: Vector2 = Vector2(64, 64)

## Default spot as a share of the screen: right edge, a little below centre.
const DEFAULT_POSITION: Vector2 = Vector2(1.0, 0.62)

## A press that moves further than this (pixels) is a drag, not a tap.
const DRAG_THRESHOLD: float = 14.0

## Gap kept from the safe area's edges.
const EDGE_MARGIN: float = 8.0

## Look.
const FILL_COLOUR: Color = Color(0.85, 0.22, 0.25, 0.85)
const RIM_COLOUR: Color = Color(1, 1, 1, 0.9)
const BUG_COLOUR: Color = Color(1, 1, 1)
const RIM_WIDTH: float = 3.0

var _pointer: MinigamePointer = MinigamePointer.new()
var _press_position: Vector2 = Vector2.ZERO
var _grab_offset: Vector2 = Vector2.ZERO
var _dragging: bool = false


func _ready() -> void:
	custom_minimum_size = BUTTON_SIZE
	size = BUTTON_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Debug tools (F3)"
	get_viewport().size_changed.connect(_restore_position)
	_restore_position()


func _gui_input(event: InputEvent) -> void:
	if not MinigamePointer.is_pointer_event(event):
		return
	accept_event()
	# Positions from the pointer are local; work in screen space so moving
	# the button mid-drag does not feed back into the next position.
	var phase: MinigamePointer.Phase = _pointer.read(event)
	var screen_point: Vector2 = position + _pointer.position
	match phase:
		MinigamePointer.Phase.PRESS:
			_press_position = screen_point
			_grab_offset = _pointer.position
			_dragging = false
		MinigamePointer.Phase.MOVE:
			if not _dragging and screen_point.distance_to(_press_position) > DRAG_THRESHOLD:
				_dragging = true
			if _dragging:
				position = _clamped(screen_point - _grab_offset)
		MinigamePointer.Phase.RELEASE:
			if _dragging:
				_dragging = false
				_remember_position()
			else:
				tapped.emit()
		MinigamePointer.Phase.CANCEL:
			_dragging = false


func _draw() -> void:
	var centre: Vector2 = size / 2.0
	var radius: float = minf(size.x, size.y) / 2.0 - RIM_WIDTH
	draw_circle(centre, radius, FILL_COLOUR)
	draw_arc(centre, radius, 0.0, TAU, 40, RIM_COLOUR, RIM_WIDTH, true)
	_draw_bug(centre, radius * 0.5)


## A little beetle: body, head, six legs and two feelers.
func _draw_bug(centre: Vector2, scale_px: float) -> void:
	var body: Vector2 = centre + Vector2(0, scale_px * 0.2)
	draw_set_transform(body, 0.0, Vector2(0.8, 1.0))
	draw_circle(Vector2.ZERO, scale_px * 0.75, BUG_COLOUR)
	draw_set_transform(Vector2.ZERO)
	draw_circle(centre + Vector2(0, -scale_px * 0.75), scale_px * 0.35, BUG_COLOUR)
	for row: int in 3:
		var y: float = body.y + (row - 1) * scale_px * 0.5
		for side: float in [-1.0, 1.0]:
			var start: Vector2 = Vector2(centre.x + side * scale_px * 0.5, y)
			draw_line(start, start + Vector2(side * scale_px * 0.55, (row - 1) * scale_px * 0.25), BUG_COLOUR, 2.0, true)
	for side: float in [-1.0, 1.0]:
		var base: Vector2 = centre + Vector2(side * scale_px * 0.15, -scale_px * 1.0)
		draw_line(base, base + Vector2(side * scale_px * 0.35, -scale_px * 0.4), BUG_COLOUR, 2.0, true)


## Puts the button back at its remembered share of the screen.
func _restore_position() -> void:
	var share: Vector2 = DebugMode.get_button_position(DEFAULT_POSITION)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	position = _clamped(share * screen - size / 2.0)


func _remember_position() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	DebugMode.set_button_position((position + size / 2.0) / screen)


## [param top_left] moved inside the safe area.
func _clamped(top_left: Vector2) -> Vector2:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	var low: Vector2 = Vector2(float(insets["left"]), float(insets["top"])) + Vector2.ONE * EDGE_MARGIN
	var high: Vector2 = screen - Vector2(float(insets["right"]), float(insets["bottom"])) - size - Vector2.ONE * EDGE_MARGIN
	return top_left.clamp(low, high.max(low))
