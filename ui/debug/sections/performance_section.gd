## Debug panel tab "Perf": the readout switch, live numbers with a graph,
## and a snapshot you can paste back into a bug report.
class_name DebugPerformanceSection
extends RefCounted

const TITLE: String = "Perf"
const ORDER: int = 10

const READOUT_TEXT: String = "Show perf readout on screen"
const CORNER_TEXT: String = "Move readout to next corner"
const SNAPSHOT_TEXT: String = "Copy / log snapshot"
const SNAPSHOT_DONE: String = "Snapshot copied and printed to the console"
const SNAPSHOT_PRINTED: String = "Snapshot printed to the console (clipboard only if the browser allowed it)"
const NOTE_TEXT: String = "Static memory is only tracked by debug builds; video memory may be n/a on the web and phones. Frame times are real time, whatever the game speed."


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)
	DebugMode.register_toggle(TITLE, READOUT_TEXT, DebugMode.is_perf_readout_visible, DebugMode.set_perf_readout_visible)
	DebugMode.register_action(TITLE, CORNER_TEXT, DebugMode.cycle_perf_readout_corner)
	DebugMode.register_action(TITLE, SNAPSHOT_TEXT, log_snapshot)


## Prints a one-block summary (and copies it when the platform allows).
static func log_snapshot() -> void:
	var copied: bool = DebugMode.share_text(DebugPerfMonitors.snapshot_text(DebugMode.frame_stats))
	DebugMode.show_message(SNAPSHOT_DONE if copied else SNAPSHOT_PRINTED)


static func _build(container: VBoxContainer) -> void:
	DebugPanel.add_live_label(container, func() -> String:
		var lines: PackedStringArray = []
		var values: Dictionary = DebugPerfMonitors.read(DebugMode.frame_stats)
		for key: Variant in values:
			lines.append("%s: %s" % [key, values[key]])
		return "\n".join(lines))
	var graph: DebugFrameGraph = DebugFrameGraph.new()
	graph.stats = DebugMode.frame_stats
	graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(graph)
	DebugPanel.add_refresher(container, graph.queue_redraw)
	var note: Label = DebugPanel.make_label(NOTE_TEXT)
	note.modulate.a = 0.7
	container.add_child(note)
