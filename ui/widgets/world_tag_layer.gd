## Draws every [WorldTag] of the scene as a small paper sign on the screen,
## above the 3D town and below all other UI.
##
## Tidying up crowds: signs are placed most important first (see
## [enum WorldTag.Priority]). One that would cover an earlier sign, or a
## mini-game badge, moves up a line at a time; if [constant LANES] lines are
## all taken it is left out until there is room. All signs are drawn by one
## control, so they cost only a few draw calls however many there are.
class_name WorldTagLayer
extends CanvasLayer

## Under the HUD (10) and everything else.
const TAG_LAYER: int = 1
## Runs after the people and the camera have moved.
const LATE_PRIORITY: int = 100

## Look, in points: padding, icon, gap, height of one line of signs, and
## the side of an icon-only bubble.
const PADDING: Vector2 = Vector2(6.0, 1.0)
const ICON_SIZE: float = 14.0
const INNER_GAP: float = 3.0
const LANE_GAP: float = 2.0
const BUBBLE_SIZE: float = 42.0
const OUTLINE: float = 1.5
## Lines a sign may move up before it is left out.
const LANES: int = 4

var _camera_rig: CameraRig
var _markers: MinigameMarkers
var _canvas: Control
## Signs to draw this frame: {"tag": WorldTag, "rect": Rect2}.
var _placed: Array[Dictionary] = []
var _box: StyleBoxFlat


## [param markers]' badges are kept clear of signs.
func setup(camera_rig: CameraRig, markers: MinigameMarkers) -> void:
	_camera_rig = camera_rig
	_markers = markers


func _ready() -> void:
	layer = TAG_LAYER
	process_priority = LATE_PRIORITY
	_box = ThemeBuilder.flat(UiStyle.SURFACE, UiStyle.INSET_RADIUS)
	_box.border_color = UiStyle.INK
	_box.set_border_width_all(maxi(1, UiStyle.pxi(OUTLINE)))
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_tags)
	add_child(_canvas)


## Number of signs on the screen right now (tools and tests).
func get_shown_count() -> int:
	return _placed.size()


func _process(_delta: float) -> void:
	var camera: Camera3D = _camera_rig.get_camera()
	if camera == null:
		return
	var had_any: bool = not _placed.is_empty()
	_placed.clear()
	var taken: Array[Rect2] = _markers.get_screen_rects()
	var screen: Rect2 = _canvas.get_viewport_rect()
	for tag: WorldTag in _tags_by_importance():
		if camera.is_position_behind(tag.global_position):
			continue
		var tip: Vector2 = camera.unproject_position(tag.global_position)
		var rect: Rect2 = _find_room(tag, tip, taken)
		if rect.has_area() and rect.intersects(screen):
			taken.append(rect)
			_placed.append({"tag": tag, "rect": rect})
	if had_any or not _placed.is_empty():
		_canvas.queue_redraw()


## Visible signs, most important first and otherwise in a fixed order.
func _tags_by_importance() -> Array[WorldTag]:
	var tags: Array[WorldTag] = []
	for node: Node in get_tree().get_nodes_in_group(WorldTag.GROUP):
		var tag: WorldTag = node as WorldTag
		if tag != null and tag.is_visible_in_tree() and not (tag.text.is_empty() and tag.icon_name.is_empty()):
			tags.append(tag)
	tags.sort_custom(func(a: WorldTag, b: WorldTag) -> bool:
		return a.priority > b.priority if a.priority != b.priority else a.get_instance_id() < b.get_instance_id())
	return tags


## Where [param tag] fits with its pointer at [param tip]: its last line if
## that is still free, else the lowest free one; an empty rect if none is.
func _find_room(tag: WorldTag, tip: Vector2, taken: Array[Rect2]) -> Rect2:
	var tag_size: Vector2 = _measure(tag)
	var step: float = tag_size.y + UiStyle.px(LANE_GAP)
	var lanes: Array = range(LANES)
	if tag.lane > 0:
		lanes.erase(tag.lane)
		# Only as a second choice, so signs come down again when there is room.
		lanes.insert(1, tag.lane)
	for lane: int in lanes:
		var rect: Rect2 = Rect2(tip - Vector2(tag_size.x / 2.0, tag_size.y + lane * step), tag_size)
		if not taken.any(func(other: Rect2) -> bool: return other.intersects(rect)):
			tag.lane = lane
			return rect
	return Rect2()


func _measure(tag: WorldTag) -> Vector2:
	if tag.text.is_empty():
		return Vector2.ONE * UiStyle.px(BUBBLE_SIZE)
	var font: Font = UiStyle.font(UiStyle.Cut.STRONG)
	var words: Vector2 = font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.pxi(UiStyle.SMALL))
	var icon_room: float = UiStyle.px(ICON_SIZE + INNER_GAP) if not tag.icon_name.is_empty() else 0.0
	return Vector2(words.x + icon_room, words.y) + UiStyle.size(PADDING) * 2.0


func _draw_tags() -> void:
	# Least important first, so what matters most ends up on top.
	for index: int in range(_placed.size() - 1, -1, -1):
		var tag: WorldTag = _placed[index]["tag"]
		if is_instance_valid(tag):
			_draw_tag(tag, _placed[index]["rect"])


func _draw_tag(tag: WorldTag, rect: Rect2) -> void:
	if tag.text.is_empty():
		_canvas.draw_texture_rect(UiIcons.get_bubble(tag.icon_name), rect, false)
		return
	_box.bg_color = UiStyle.tint(tag.colour) if tag.colour.a > 0.0 else UiStyle.SURFACE
	_canvas.draw_style_box(_box, rect)
	var left: float = rect.position.x + UiStyle.px(PADDING.x)
	if not tag.icon_name.is_empty():
		var side: float = UiStyle.px(ICON_SIZE)
		_canvas.draw_texture_rect(UiIcons.get_icon(tag.icon_name), Rect2(left, rect.get_center().y - side / 2.0, side, side), false)
		left += side + UiStyle.px(INNER_GAP)
	var font: Font = UiStyle.font(UiStyle.Cut.STRONG)
	var font_size: int = UiStyle.pxi(UiStyle.SMALL)
	var baseline: float = rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	_canvas.draw_string(font, Vector2(left, baseline), tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, UiStyle.INK)
