## A small picture of a building or decoration, rendered once from the real
## in-game model so catalogue cards show what will be built.
class_name BuildingThumb
extends TextureRect

const RENDER_PIXELS: Vector2i = Vector2i(288, 192)

static var _cache: Dictionary = {}

var _definition: Dictionary


func _init(definition: Dictionary, points: Vector2) -> void:
	_definition = definition
	custom_minimum_size = points
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var id: String = String(_definition.get("id", ""))
	if not _cache.has(id):
		_cache[id] = await _render()
	texture = _cache[id]


func _render() -> Texture2D:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = RENDER_PIXELS
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var model: Node3D = PlaceholderArt.create_building_from_definition(_definition)
	if String(_definition.get("id", "")) == "road":
		model = PlaceholderArt.create_road_piece(10)
	viewport.add_child(model)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	viewport.add_child(sun)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.55
	viewport.add_child(world)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var footprint: Vector2 = PlaceholderArt.footprint_world_size(_definition)
	var height: float = float(_definition.get("height", 1.0))
	camera.size = (footprint.x + footprint.y) * 0.36 + height * 0.95 + 0.7
	viewport.add_child(camera)
	var target: Vector3 = Vector3(0, height * 0.5, 0)
	camera.look_at_from_position(target + Vector3(10, 9, 10), target)
	for _frame: int in 2:
		await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.generate_mipmaps()
	viewport.queue_free()
	return ImageTexture.create_from_image(image)
