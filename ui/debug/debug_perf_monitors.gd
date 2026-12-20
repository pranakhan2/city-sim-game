## Reads the performance numbers the debug readout and snapshot show
## (static helpers over [Performance] monitors).
##
## Availability: static memory is only tracked by debug builds (release and
## web exports report 0, shown as "n/a"); video memory is reported by the
## GL Compatibility renderer on desktop but may be 0 on the web and some
## phones (also "n/a"). On the web the browser's JS heap size is added when
## the browser exposes it (Chromium's performance.memory).
class_name DebugPerfMonitors
extends RefCounted

## Bytes per mebibyte, for memory figures.
const BYTES_PER_MIB: float = 1048576.0

## Shown for a monitor this platform does not report.
const NOT_AVAILABLE: String = "n/a"

## JavaScript returning the JS heap size in bytes (0 if unknown).
const JS_HEAP_SCRIPT: String = "(function(){try{return (performance.memory&&performance.memory.usedJSHeapSize)||0;}catch(e){return 0;}})()"


## The current numbers as a dictionary of display strings, in display order:
## fps, frame (avg/worst ms), draws, objects, primitives, nodes, memory, video.
static func read(stats: DebugFrameStats) -> Dictionary:
	var values: Dictionary = {}
	values["FPS"] = "%d" % roundi(Performance.get_monitor(Performance.TIME_FPS))
	values["Frame"] = "%.1f ms avg / %.1f worst" % [stats.get_average_ms(), stats.get_worst_ms()]
	values["Draw calls"] = _whole(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	values["Objects"] = _whole(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	values["Primitives"] = _whole(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	values["Nodes"] = _whole(Performance.OBJECT_NODE_COUNT)
	values["Static mem"] = _mebibytes(Performance.get_monitor(Performance.MEMORY_STATIC))
	values["Video mem"] = _mebibytes(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	if OS.has_feature("web"):
		values["JS heap"] = _mebibytes(float(JavaScriptBridge.eval(JS_HEAP_SCRIPT, true)))
	return values


## One block of text with every number plus platform details, for pasting
## back into a bug report.
static func snapshot_text(stats: DebugFrameStats) -> String:
	var lines: PackedStringArray = ["=== %s %s performance snapshot ===" % [GameInfo.get_title(), GameInfo.get_version_label()]]
	var values: Dictionary = read(stats)
	for key: Variant in values:
		lines.append("%s: %s" % [key, values[key]])
	var scene: Node = Engine.get_main_loop().current_scene if Engine.get_main_loop() is SceneTree else null
	lines.append("Scene: %s" % (scene.scene_file_path if scene != null else "?"))
	lines.append("Platform: %s" % platform_summary())
	lines.append("Renderer: %s" % renderer_summary())
	lines.append("Viewport: %s  window: %s" % [str(Vector2i(scene.get_viewport().get_visible_rect().size)) if scene != null else "?",
		str(DisplayServer.window_get_size())])
	lines.append("Time scale: %sx  time: %s" % [str(Engine.time_scale), Time.get_datetime_string_from_system()])
	lines.append("=== end snapshot ===")
	return "\n".join(lines)


## e.g. "Linux, debug build, desktop" / "Web, release build, mobile, no threads".
static func platform_summary() -> String:
	var parts: PackedStringArray = [OS.get_name(), "debug build" if OS.is_debug_build() else "release build"]
	parts.append("mobile" if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") else "desktop")
	if not OS.has_feature("threads"):
		parts.append("no threads")
	parts.append("%d cpus" % OS.get_processor_count())
	return ", ".join(parts)


## e.g. "gl_compatibility - llvmpipe (Mesa) - OpenGL 4.5".
static func renderer_summary() -> String:
	return "%s - %s (%s) - %s" % [RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_api_version()]


static func _whole(monitor: Performance.Monitor) -> String:
	return Hud.format_amount(roundi(Performance.get_monitor(monitor)))


static func _mebibytes(bytes: float) -> String:
	if bytes <= 0.0:
		return NOT_AVAILABLE
	return "%.1f MiB" % (bytes / BYTES_PER_MIB)
