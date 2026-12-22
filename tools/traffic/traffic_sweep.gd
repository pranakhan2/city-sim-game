## Long traffic simulations on every test map and several random seeds,
## printing what the cars did, the largest values seen and anything that
## would look wrong ([TrafficProbe]). Run through tools/traffic_sweep.sh.
##
## User arguments (after "--"): [steps per run] [seeds] [map name].
extends Node

const STEP_SECONDS: float = 1.0 / 60.0
const DEFAULT_STEPS: int = 20000
const DEFAULT_SEEDS: int = 4
## Cars on the road / parked per map, as the game's own targets would have it.
const POPULATIONS: Dictionary = {
	TrafficMaps.TINY: [1, 1], TrafficMaps.SMALL_TOWN: [2, 2], TrafficMaps.SMALL_GRID: [7, 4],
	TrafficMaps.BIG_CITY: [14, 8], TrafficMaps.TO_THE_EDGE: [7, 3],
}


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var steps: int = int(args[0]) if args.size() > 0 else DEFAULT_STEPS
	var seeds: int = int(args[1]) if args.size() > 1 else DEFAULT_SEEDS
	var problems: int = 0
	for map_name: String in TrafficMaps.ALL:
		if args.size() > 2 and args[2] != map_name:
			continue
		for random_seed: int in seeds:
			problems += _run(map_name, random_seed, steps)
	get_tree().quit(0 if problems == 0 else 1)


func _run(map_name: String, random_seed: int, steps: int) -> int:
	var stats_before: Dictionary = CarTraffic.stats.duplicate()
	var probe: TrafficProbe = TrafficProbe.new(TrafficMaps.build(map_name), GameData.get_table("ambient")["cars"], random_seed, Rect2(-14, -14, 28, 28))
	var population: Array = POPULATIONS[map_name]
	probe.run(steps, STEP_SECONDS, population[0], population[1])
	var given_up: int = int(CarTraffic.stats["ghost_through"]) - int(stats_before["ghost_through"])
	print("%s seed %d: %d cars (%d driving), %d bays | did %s | worst %s | gave up waiting %d | problems %s" % [
		map_name, random_seed, probe.traffic.get_count(), probe.traffic.get_driving_count(), probe.traffic.get_bay_count(),
		probe.seen, probe.worst, given_up, probe.counts if not probe.counts.is_empty() else "none"])
	for problem: String in probe.problems:
		print("    ", problem)
	probe.finish()
	return probe.counts.size() + given_up
