## Opens one scene with a chosen save, lets it settle, measures it and
## prints one "BENCH {json}" line. Run through tools/benchmark_city.sh,
## which runs every scenario (headless and under xvfb) and prints a table.
##
## User arguments (after "--"): <scenario> [camera] [screenshot.png]
## - scenario: [code]city:<preset>[/code] (a [DebugPresets] id: fresh,
##   small_town, big_city, end_game), [code]menu:<preset>[/code] (main menu
##   with that save: fresh = island diorama, big_city = the player's town)
##   or [code]home:<preset>[/code] (home interior).
## - camera (city only): [code]default[/code] (the scene's start view),
##   [code]far[/code] (zoomed right out over the whole district),
##   [code]near[/code] (zoomed right in) or [code]ghost[/code] (start view
##   while placing a building, so the green/red ghost shows).
## - screenshot: if given, a PNG of the measured view is saved there
##   (absolute path), for before/after comparisons.
##
## Measured: average and worst real frame time over [constant MEASURE_FRAMES]
## frames, the render monitors of the last frame (draw calls, objects,
## primitives; 0 under the headless dummy renderer), the node count and -
## in the city - the time one placement takes (CityMap.place plus the
## CityView redraw it causes, which normally runs deferred in the same frame).
##
## Saves go to a scratch file, so benchmarks never touch real progress.
extends Node

## Where the scenario's save is written (the menu reads it to decide what to show).
const SCRATCH_SAVE_PATH: String = "user://benchmark_save.json"
## Frames to wait before measuring (scene set-up, ambient spawns, camera ease).
const SETTLE_FRAMES: int = 90
## Frames averaged for the frame time.
const MEASURE_FRAMES: int = 120
## Camera distances for the "far" and "near" views.
const FAR_CAMERA_DISTANCE: float = 70.0
const NEAR_CAMERA_DISTANCE: float = 9.0
## Building whose placement ghost the "ghost" view shows.
const GHOST_BUILDING: String = "cafe"
## Building placed (next to a road where possible) for the placement timing.
const PLACEMENT_BUILDING: String = "tree"
const PLACEMENT_ROAD: String = "road"

## The CityView part of the last timed placement (the rest is CityMap and
## everything listening to map_changed: markers, ambient life, family...).
var _last_redraw_ms: float = 0.0


func _ready() -> void:
	SaveManager.save_path = SCRATCH_SAVE_PATH
	SaveManager.autosave_enabled = false
	Engine.max_fps = 0
	# Headless runs (no window can draw) sleep this long every frame, which
	# would hide the real CPU cost.
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scenario: String = args[0] if args.size() > 0 else "city:fresh"
	var camera_mode: String = args[1] if args.size() > 1 else "default"
	var parts: PackedStringArray = scenario.split(":")
	var kind: String = parts[0]
	var preset: String = parts[1] if parts.size() > 1 else DebugPresets.FRESH
	_load_preset(preset)
	var scene_path: String = {"city": SceneRouter.CITY_SCENE, "menu": SceneRouter.MAIN_MENU_SCENE, "home": SceneRouter.HOME_SCENE}.get(kind, SceneRouter.CITY_SCENE)
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	add_child(scene)
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	if kind == "city" and camera_mode != "default":
		_set_city_view(scene, camera_mode)
		for _frame: int in SETTLE_FRAMES:
			await get_tree().process_frame
	var result: Dictionary = {"scenario": scenario, "camera": camera_mode}
	result.merge(await _measure_frames())
	if args.size() > 2:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[2])
	if kind == "city":
		result["place_road_ms"] = _time_placement(PLACEMENT_ROAD)
		result["place_building_ms"] = _time_placement(PLACEMENT_BUILDING)
		result["view_redraw_ms"] = _last_redraw_ms
	print("BENCH ", JSON.stringify(result))
	SaveManager.delete_save()
	get_tree().quit(0)


func _load_preset(preset: String) -> void:
	GameState.load_from_save_dict(DebugPresets.build_state(preset))
	SaveManager.save_game()


## Average / worst frame time and the render monitors of the last frame.
func _measure_frames() -> Dictionary:
	var total_usec: int = 0
	var worst_usec: int = 0
	var last: int = Time.get_ticks_usec()
	for _frame: int in MEASURE_FRAMES:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		total_usec += now - last
		worst_usec = maxi(worst_usec, now - last)
		last = now
	return {
		"frame_ms": snappedf(total_usec / 1000.0 / MEASURE_FRAMES, 0.01),
		"worst_ms": snappedf(worst_usec / 1000.0, 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		# The total also counts 2D (UI) draws; these split out the 3D passes.
		"draws_scene": _render_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draws_shadow": _render_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives_shadow": _render_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
	}


func _render_info(type: RenderingServer.ViewportRenderInfoType, info: RenderingServer.ViewportRenderInfo) -> int:
	return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), type, info)


## Milliseconds for one placement of [param building_id] on the first free
## cell next to a road (or any free cell), including the view redraw.
## -1 if nothing could be placed.
func _time_placement(building_id: String) -> float:
	var map: CityMap = CityMap.find_in_tree(get_tree())
	var cell: Vector2i = _find_free_cell(map, building_id)
	if map == null or cell == CityGrid.NO_CELL:
		return -1.0
	var views: Array[Node] = get_tree().root.find_children("*", "CityView", true, false)
	var start: int = Time.get_ticks_usec()
	if not map.place(building_id, cell, 0):
		return -1.0
	var redraw_start: int = Time.get_ticks_usec()
	for view: Node in views:
		(view as CityView).redraw()
	var end: int = Time.get_ticks_usec()
	_last_redraw_ms = snappedf((end - redraw_start) / 1000.0, 0.01)
	return snappedf((end - start) / 1000.0, 0.01)


static func _find_free_cell(map: CityMap, building_id: String) -> Vector2i:
	if map == null:
		return CityGrid.NO_CELL
	var fallback: Vector2i = CityGrid.NO_CELL
	var size: Vector2i = map.get_district_size()
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not map.can_place(building_id, cell, 0).ok:
				continue
			for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if map.is_in_bounds(cell + side) and map.is_road(cell + side):
					return cell
			if fallback == CityGrid.NO_CELL:
				fallback = cell
	return fallback


## Sets up the "far" / "near" / "ghost" city views. The camera has no
## public zoom setter; a benchmark tool may reach into it so every run
## frames the city the same way.
static func _set_city_view(scene: Node, camera_mode: String) -> void:
	if camera_mode == "ghost":
		var build: BuildController = scene.get_node_or_null("BuildController") as BuildController
		if build != null:
			build.begin_placement(GHOST_BUILDING)
		return
	var rig: CameraRig = scene.get_node_or_null("CameraRig") as CameraRig
	if rig == null:
		return
	var distance: float = FAR_CAMERA_DISTANCE if camera_mode == "far" else NEAR_CAMERA_DISTANCE
	rig.set("_target_distance", distance)
	rig.set("_distance", distance)
