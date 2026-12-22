## How many cars and townsfolk a city of a given size should have - no
## nodes, so the scaling is smoke-tested (tests/test_ambient.gd).
##
## Each kind ("cars", "pedestrians" in data/ambient.json) has a target:
## per_road_cell x road cells + per_building x road-connected buildings
## + per_level x (city level - 1), capped at "max", and zero below
## "min_road_cells". A brand-new town (one house, a short road) gets a
## fraction of one car: [method should_spawn] turns that fraction into an
## occasional visitor rather than a permanent resident.
class_name AmbientPopulation
extends RefCounted

## Target population (may be fractional) for one kind's [param settings].
static func target(settings: Dictionary, road_cells: int, connected_buildings: int, level: int) -> float:
	if road_cells < int(settings.get("min_road_cells", 1)):
		return 0.0
	var wanted: float = float(settings.get("per_road_cell", 0.0)) * road_cells \
		+ float(settings.get("per_building", 0.0)) * connected_buildings \
		+ float(settings.get("per_level", 0.0)) * maxi(level - 1, 0)
	return clampf(wanted, 0.0, float(settings.get("max", 0)))


## How many cars should stand parked with [param bays] parking bays in
## town: [code]parked_share[/code] of them (at least one car if there is a
## bay at all; the rest stay free to park in), capped at "max_parked".
static func parked_target(settings: Dictionary, bays: int) -> int:
	if bays <= 0:
		return 0
	return clampi(roundi(bays * float(settings.get("parked_share", 0.5))), 1, int(settings.get("max_parked", 10)))


## Whether to add one more now, checked every [param interval] seconds:
## always while below the whole part of [param target_count]; for the
## fractional part, by chance - on average one visitor per
## [param visitor_period] seconds at a fraction of 1. [param roll] is a
## random number in [0, 1).
static func should_spawn(count: int, target_count: float, roll: float, interval: float, visitor_period: float) -> bool:
	if count < floori(target_count):
		return true
	if count >= ceili(target_count):
		return false
	var fraction: float = target_count - floorf(target_count)
	return roll < fraction * interval / maxf(visitor_period, interval)
