## A small picture of something the player can buy (a building, a decoration,
## a piece of furniture), rendered once from the real in-game model so
## catalogue cards show exactly what will be placed.
##
## Pictures are kept for the whole session; a thumb that was already
## rendered costs nothing.
class_name ModelThumb
extends TextureRect

## Size of the rendered picture (twice the size it is shown at on an iPad).
const RENDER_PIXELS: Vector2i = Vector2i(240, 176)
## Where the camera looks from, relative to the middle of the model.
const VIEW_DIRECTION: Vector3 = Vector3(10.0, 9.0, 10.0)
const SUN_ROTATION: Vector3 = Vector3(-50.0, -30.0, 0.0)
const AMBIENT_ENERGY: float = 0.55
## Orthographic view size: share of footprint and height, plus a margin
## in proportion to the model.
const FOOTPRINT_SHARE: float = 0.4
const HEIGHT_SHARE: float = 0.9
const VIEW_MARGIN: float = 1.12
const MIN_VIEW_SIZE: float = 0.6

## Picture key -> Texture2D.
static var _cache: Dictionary = {}

var _key: String
var _create_model: Callable


## [param key] identifies the picture; [param create_model] () -> Node3D
## builds the model if it has not been rendered yet; [param points] is the
## size it is shown at.
func _init(key: String, create_model: Callable, points: Vector2) -> void:
	_key = key
	_create_model = create_model
	custom_minimum_size = UiStyle.size(points)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if _cache.has(_key):
		texture = _cache[_key]
	elif DisplayServer.get_name() != "headless":
		_render()


## Draws the model in an off-screen viewport, keeps a copy of the picture
## and throws the viewport away.
func _render() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = RENDER_PIXELS
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var model: Node3D = _create_model.call()
	viewport.add_child(model)
	_light(viewport)
	_aim_camera(viewport, _get_bounds(model, Transform3D.IDENTITY))
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport) or not is_inside_tree():
		return
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null or image.is_empty():
		return
	image.generate_mipmaps()
	_cache[_key] = ImageTexture.create_from_image(image)
	texture = _cache[_key]


func _light(viewport: SubViewport) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROTATION
	viewport.add_child(sun)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = AMBIENT_ENERGY
	viewport.add_child(world)


func _aim_camera(viewport: SubViewport, bounds: AABB) -> void:
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var view_size: float = (bounds.size.x + bounds.size.z) * FOOTPRINT_SHARE + bounds.size.y * HEIGHT_SHARE
	camera.size = maxf(view_size * VIEW_MARGIN, MIN_VIEW_SIZE)
	viewport.add_child(camera)
	camera.look_at_from_position(bounds.get_center() + VIEW_DIRECTION, bounds.get_center())


## Box around every visible mesh under [param node].
static func _get_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var here: Transform3D = parent_transform * node.transform
	var bounds: AABB = AABB()
	if node is VisualInstance3D:
		bounds = here * (node as VisualInstance3D).get_aabb()
	for child: Node in node.get_children():
		if child is Node3D and (child as Node3D).visible:
			var inner: AABB = _get_bounds(child as Node3D, here)
			if inner.has_surface() or inner.has_volume():
				bounds = bounds.merge(inner) if bounds.has_surface() or bounds.has_volume() else inner
	return bounds
