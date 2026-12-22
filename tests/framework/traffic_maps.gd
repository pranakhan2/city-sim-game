## Road maps for the traffic tests and sweeps, laid out with the game's own
## building definitions.
class_name TrafficMaps
extends RefCounted

## A new game's town: one short street, both ends dead, one house.
const TINY: String = "tiny"
## The "small town" debug preset: one longer street with shops.
const SMALL_TOWN: String = "small_town"
## Two blocks: bends, T junctions and one dead-end spur.
const SMALL_GRID: String = "small_grid"
## The "big city" debug preset.
const BIG_CITY: String = "big_city"
## A crossroads whose roads run into three district edges.
const TO_THE_EDGE: String = "to_the_edge"

const ALL: Array[String] = [TINY, SMALL_TOWN, SMALL_GRID, BIG_CITY, TO_THE_EDGE]


## The map called [param map_name].
static func build(map_name: String) -> CityGrid:
	var grid: CityGrid = DebugPresets._new_grid()
	match map_name:
		TINY:
			_road(grid, Vector2i(7, 13), Vector2i(16, 13))
			grid.add_building("house", Vector2i(10, 11))
			grid.add_building("tree", Vector2i(9, 11))
			grid.add_building("tree", Vector2i(12, 12))
		SMALL_TOWN, BIG_CITY:
			for building: Dictionary in DebugPresets.build_state(map_name)["buildings"]:
				grid.add_building(building["id"], Vector2i(building["cell"][0], building["cell"][1]), int(building["rotation"]))
		SMALL_GRID:
			for row: int in [6, 13]:
				_road(grid, Vector2i(4, row), Vector2i(18, row))
			for column: int in [4, 11, 18]:
				_road(grid, Vector2i(column, 6), Vector2i(column, 13))
			_road(grid, Vector2i(11, 14), Vector2i(11, 18))
			_houses(grid)
		TO_THE_EDGE:
			_road(grid, Vector2i(0, 12), Vector2i(23, 12))
			_road(grid, Vector2i(12, 0), Vector2i(12, 18))
			_houses(grid)
	return grid


static func _road(grid: CityGrid, from: Vector2i, to: Vector2i) -> void:
	DebugPresets._lay_road(grid, from, to)


## Cottages and shops wherever they fit along the roads.
static func _houses(grid: CityGrid) -> void:
	for origin: Vector2i in [Vector2i(6, 4), Vector2i(14, 4), Vector2i(6, 11), Vector2i(14, 11), Vector2i(7, 14), Vector2i(14, 14), Vector2i(6, 8), Vector2i(2, 10), Vector2i(17, 10), Vector2i(9, 4)]:
		for id: String in ["cottage", "grocer"]:
			if grid.check_placement(id, origin, 0).ok:
				grid.add_building(id, origin, 0)
				break
