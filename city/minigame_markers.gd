## Floating badges over every building that hosts a mini-game, so players
## find where to play even in a big city.
##
## One billboard per play building ([method PlaceholderArt.is_play_building]):
## a map-pin badge with that mini-game's icon ([MinigameIcon], textures
## baked once per icon and state). States:
## - playable: full colour, gently bobbing;
## - locked (needs the full game): greyed out with a padlock, still;
## - no road: amber ring with a "!" (this replaces CityView's "!" marker
##   on play buildings, so there are never two markers on one roof).
## Badges are drawn over buildings (no depth test) but under all UI
## (CanvasLayers), and keep a readable size at every zoom: the on-screen
## size eases from "points_near" to "points_far" (data/markers.json) as
## the camera pulls back, rather than shrinking with distance.
## In build mode they fade out and stop taking taps; the building being
## moved hides its badge. Nothing here is pickable by physics: city.gd
## asks [method pick] on a tap (screen distance), so a tap opens the
## building card exactly once on mouse and touch alike.
class_name MinigameMarkers
extends Node3D

## data/markers.json table.
const MARKERS_TABLE: String = "markers"

## Draw above the world (and buildings, thanks to no depth test) but below
## family bubbles (render priority 10), which are smaller and more urgent.
const RENDER_PRIORITY: int = 8

## Where the pin tip sits in the badge texture (share of its height from
## the top), and where the badge's circle centre is; see MinigameIcon.
const PIN_TIP_FRACTION: float = 0.89
const BADGE_CENTRE_FRACTION: float = 0.4

## Fallbacks when data/markers.json lacks a value.
const DEFAULTS: Dictionary = {
	"points_near": 66.0, "points_far": 46.0, "near_distance": 10.0, "far_distance": 70.0,
	"bob_ratio": 0.09, "bob_hertz": 0.8, "roof_gap": 0.7, "tap_radius_ratio": 0.45,
	"min_tap_radius_points": 24.0, "build_mode_alpha": 0.25, "texture_pixels": 128.0,
}

## Extra height for pitched roofs and signs above the data "height".
const ROOF_ALLOWANCE: float = 0.6

## One badge in the world.
class Marker:
	extends RefCounted
	## The building record it floats over.
	var building: Dictionary
	## Mini-game hosted there.
	var minigame_id: String
	## How it is drawn.
	var state: MinigameIcon.State
	## The billboard.
	var sprite: Sprite3D
	## Point the pin tip rests on (above the roof).
	var anchor: Vector3
	## Bob phase so neighbouring badges don't move in lockstep.
	var phase: float
	## On-screen height (pixels) last frame, for tap testing.
	var screen_height: float = 0.0

var _city_map: CityMap
var _camera_rig: CameraRig
var _settings: Dictionary = {}
var _markers: Array[Marker] = []
var _build_mode: bool = false
var _hidden_origin: Vector2i = CityGrid.NO_CELL
var _rebuild_queued: bool = false
var _clock: float = 0.0

## "minigame_id|state" -> Texture2D (a baked badge).
var _textures: Dictionary = {}


## Connects to the map and camera and creates the badges. Call once.
func setup(city_map: CityMap, camera_rig: CameraRig) -> void:
	_city_map = city_map
	_camera_rig = camera_rig
	_settings = GameData.get_table(MARKERS_TABLE).get("marker", {})
	_city_map.map_changed.connect(_queue_rebuild)
	EventBus.full_game_unlock_changed.connect(_queue_rebuild.unbind(1))
	rebuild()


## Recreates every badge from the map (normally automatic).
func rebuild() -> void:
	_rebuild_queued = false
	for marker: Marker in _markers:
		marker.sprite.queue_free()
	_markers.clear()
	for building: Dictionary in _city_map.get_buildings():
		var definition: Dictionary = _city_map.get_definition(building)
		if PlaceholderArt.is_play_building(definition):
			_markers.append(_create_marker(building, String(definition["hosted_minigame"])))
	_apply_visibility()


## Fades the badges and ignores taps on them while build mode is open.
func set_build_mode(active: bool) -> void:
	_build_mode = active
	_apply_visibility()


## Hides the badge of the building whose origin is [param origin] (it is
## being moved); [constant CityGrid.NO_CELL] shows all again.
func set_hidden_origin(origin: Vector2i) -> void:
	_hidden_origin = origin
	_apply_visibility()


## The building whose badge is under [param screen_position] (the nearest
## badge to the camera if several overlap), or {}. Never in build mode.
func pick(screen_position: Vector2) -> Dictionary:
	if _build_mode:
		return {}
	var camera: Camera3D = _camera_rig.get_camera()
	var best: Dictionary = {}
	var best_depth: float = INF
	for marker: Marker in _markers:
		if not marker.sprite.visible or camera.is_position_behind(marker.sprite.global_position):
			continue
		var centre: Vector2 = camera.unproject_position(marker.sprite.global_position)
		centre.y -= marker.screen_height * (0.5 - BADGE_CENTRE_FRACTION)
		var radius: float = maxf(marker.screen_height * _value("tap_radius_ratio"), UiStyle.px(_value("min_tap_radius_points")))
		var depth: float = camera.global_position.distance_to(marker.sprite.global_position)
		if centre.distance_to(screen_position) <= radius and depth < best_depth:
			best_depth = depth
			best = marker.building
	return best


## Where the visible badges are on the screen (their round part), so name
## tags can keep clear of them.
func get_screen_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var camera: Camera3D = _camera_rig.get_camera()
	for marker: Marker in _markers:
		if _build_mode or not marker.sprite.visible or camera.is_position_behind(marker.sprite.global_position):
			continue
		var centre: Vector2 = camera.unproject_position(marker.sprite.global_position)
		var side: float = marker.screen_height * MinigameIcon.PIN_BADGE_RADIUS * 2.0
		centre.y -= marker.screen_height * (0.5 - BADGE_CENTRE_FRACTION)
		rects.append(Rect2(centre - Vector2.ONE * side / 2.0, Vector2.ONE * side))
	return rects


## Number of badges (for tools/tests).
func get_marker_count() -> int:
	return _markers.size()


func _process(delta: float) -> void:
	_clock += delta
	var camera: Camera3D = _camera_rig.get_camera()
	if camera == null or _markers.is_empty():
		return
	var view_height: float = get_viewport().get_visible_rect().size.y
	var world_per_pixel_per_depth: float = 2.0 * tan(deg_to_rad(camera.fov) / 2.0) / maxf(view_height, 1.0)
	var to_camera_space: Transform3D = camera.global_transform.affine_inverse()
	for marker: Marker in _markers:
		var depth: float = maxf(-(to_camera_space * marker.anchor).z, 0.1)
		marker.screen_height = _screen_height_for(depth)
		var world_height: float = marker.screen_height * world_per_pixel_per_depth * depth
		var bob: float = 0.0
		if marker.state == MinigameIcon.State.PLAYABLE and not _build_mode:
			bob = sin((_clock * _value("bob_hertz") + marker.phase) * TAU) * _value("bob_ratio") * world_height
		# The sprite is centred; lift it so the pin tip rests on the anchor.
		marker.sprite.position = marker.anchor + Vector3.UP * (world_height * (PIN_TIP_FRACTION - 0.5) + bob)
		marker.sprite.scale = Vector3.ONE * world_height


## On-screen height (logical units) at camera depth [param depth]: big when
## close, easing to a smaller but still readable size when zoomed out.
func _screen_height_for(depth: float) -> float:
	var t: float = clampf(inverse_lerp(_value("near_distance"), _value("far_distance"), depth), 0.0, 1.0)
	return UiStyle.px(lerpf(_value("points_near"), _value("points_far"), smoothstep(0.0, 1.0, t)))


func _create_marker(building: Dictionary, minigame_id: String) -> Marker:
	var marker: Marker = Marker.new()
	marker.building = building
	marker.minigame_id = minigame_id
	marker.state = _state_for(building, minigame_id)
	var height: float = float(_city_map.get_definition(building).get("height", PlaceholderArt.DEFAULT_BUILDING_HEIGHT))
	marker.anchor = _city_map.get_building_world_centre(building) + Vector3.UP * (height + ROOF_ALLOWANCE + _value("roof_gap"))
	var cell: Vector2i = building["cell"]
	marker.phase = fposmod(cell.x * 0.37 + cell.y * 0.61, 1.0)
	marker.sprite = _create_sprite(_texture_for(minigame_id, marker.state))
	marker.sprite.name = "Marker_%d_%d" % [cell.x, cell.y]
	add_child(marker.sprite)
	return marker


## Playable, locked (full game) or warning (no road; takes precedence,
## because it also stops the building serving the family).
func _state_for(building: Dictionary, minigame_id: String) -> MinigameIcon.State:
	if not _city_map.is_connected_to_road(building):
		return MinigameIcon.State.WARNING
	var locked: bool = bool(GameData.get_minigame(minigame_id).get("requires_full_game", false)) and not GameState.full_game_unlocked
	return MinigameIcon.State.LOCKED if locked else MinigameIcon.State.PLAYABLE


func _create_sprite(texture: Texture2D) -> Sprite3D:
	var sprite: Sprite3D = Sprite3D.new()
	sprite.texture = texture
	# One world unit tall at scale 1; _process scales it to its screen size.
	sprite.pixel_size = 1.0 / _value("texture_pixels")
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.shaded = false
	sprite.double_sided = true
	sprite.render_priority = RENDER_PRIORITY
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sprite


func _apply_visibility() -> void:
	var alpha: float = _value("build_mode_alpha") if _build_mode else 1.0
	for marker: Marker in _markers:
		marker.sprite.visible = marker.building["cell"] != _hidden_origin
		marker.sprite.modulate.a = alpha


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	rebuild.call_deferred()


func _value(key: String) -> float:
	return float(_settings.get(key, DEFAULTS[key]))


# --- Badge textures --------------------------------------------------------------

## The badge texture for [param minigame_id] in [param state]. Drawn once by
## a [MinigameIcon] in a small off-screen viewport, then copied to a
## mipmapped texture (smooth when small) and the viewport freed.
func _texture_for(minigame_id: String, state: MinigameIcon.State) -> Texture2D:
	var key: String = "%s|%d" % [minigame_id, state]
	if _textures.has(key):
		return _textures[key]
	var side: int = int(_value("texture_pixels"))
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(side, side)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var icon: MinigameIcon = MinigameIcon.new()
	icon.minigame_id = minigame_id
	icon.state = state
	icon.with_pin = true
	icon.custom_minimum_size = Vector2(side, side)
	icon.size = Vector2(side, side)
	viewport.add_child(icon)
	add_child(viewport)
	_textures[key] = viewport.get_texture()
	_finish_bake.call_deferred(key, viewport)
	return _textures[key]


## After the viewport has drawn, swaps in a mipmapped copy of its image.
## (Headless runs have no renderer; the viewport texture then just stays.)
func _finish_bake(key: String, viewport: SubViewport) -> void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport) or not is_inside_tree():
		return
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	image.generate_mipmaps()
	var baked: ImageTexture = ImageTexture.create_from_image(image)
	var old: Texture2D = _textures[key]
	_textures[key] = baked
	for marker: Marker in _markers:
		if marker.sprite.texture == old:
			marker.sprite.texture = baked
	viewport.queue_free()
