## Kerbside parking bays along the city's straight roads - no nodes, no
## autoloads (smoke-tested in tests/test_traffic.gd).
##
## A bay is a paved lay-by let into the pavement on the right-hand side of
## a lane, two road cells long: enough for one car to pull in, stand
## completely off the road and pull out again, always driving forwards.
## Bays are worked out from the map alone ([method find]), so everybody
## agrees on them: the art ([RoadExtras]), the cars that park there
## ([CarTraffic]) and the people, who walk round behind the parked car
## ([Walkways]). They never take up a buildable cell: a bay appears when
## there is room for one near a building people visit, and goes away again
## when something is built that leaves no room to walk behind it.
class_name ParkingBays
extends RefCounted

## Where a parked car's middle line is, from the road's centre line, and
## where its rear axle is, from the middle of the bay (towards the front).
const PARKED_OFFSET: float = 0.78
const PARKED_AXLE: float = 0.25
## People walk this far from the road's centre line behind a bay.
const WALK_LINE: float = 1.17
## Free frontage needed next to the road (from the cell edge to the walls)
## for people to pass behind a parked car.
const MIN_FRONTAGE: float = 0.29
## No building's door may open between these distances from the middle of
## the bay (along the traffic): people would step out into the parked car.
const DOOR_KEEP_CLEAR: Vector2 = Vector2(-0.4, 1.35)
## A bay belongs to a building when it is at most this many cells away
## from the building's entrance.
const MAX_CELLS_FROM_ENTRANCE: float = 5.5
## A bay across the road counts as this much further away.
const OTHER_SIDE_PENALTY: float = 1.0

## Building categories that get a bay (not decor or roads).
const VISIT_CATEGORIES: Array[String] = ["home", "shop", "fun"]
## Decor that leaves room to walk between it and the road.
const ROOMY_STYLES: Array[String] = ["tree", "bench", "flowers"]
## Styles whose front has an awning over the pavement.
const AWNING_STYLES: Array[String] = ["shop"]


## One bay.
class Bay:
	extends RefCounted
	## The two road cells it lies along, in driving order.
	var first: Vector2i
	var second: Vector2i
	## Direction of the lane beside it; the bay is on the right of it.
	var heading: int

	## Unique key (also stable while the map changes elsewhere).
	func key() -> Vector3i:
		return Vector3i(first.x, first.y, heading)

	## Side of the road the bay is on (a direction).
	func side() -> int:
		return (heading + 1) % RoadLanes.DIRECTION_COUNT


## The bays of [param grid], at most [param max_bays]. [param masks] is
## every road cell's open sides ([method Walkways.effective_mask]) and
## [param mid_crossings] the cells with a zebra across them.
static func find(grid: CityGrid, masks: Dictionary, mid_crossings: Dictionary, max_bays: int) -> Array[Bay]:
	var bays: Array[Bay] = []
	if max_bays <= 0:
		return bays
	var candidates: Array[Bay] = _candidates(grid, masks, mid_crossings)
	var taken: Dictionary = {}
	for building: Dictionary in _sorted_visit_buildings(grid):
		var entrance: Vector2i = grid.get_entrance_cell(building)
		if entrance == CityGrid.NO_CELL:
			continue
		var best: Bay = null
		var best_distance: float = MAX_CELLS_FROM_ENTRANCE
		for bay: Bay in candidates:
			if taken.has(bay.first) or taken.has(bay.second):
				continue
			var distance: float = ((Vector2(bay.first) + Vector2(bay.second)) / 2.0).distance_to(Vector2(entrance))
			if grid.get_building_at(entrance + CityGrid.NEIGHBOUR_OFFSETS[bay.side()]) != building:
				distance += OTHER_SIDE_PENALTY
			if distance < best_distance:
				best_distance = distance
				best = bay
		if best != null:
			taken[best.first] = true
			taken[best.second] = true
			bays.append(best)
			if bays.size() >= max_bays:
				break
	return bays


# --- Internals -------------------------------------------------------------------------

## Every place on the map a bay would fit.
static func _candidates(grid: CityGrid, masks: Dictionary, mid_crossings: Dictionary) -> Array[Bay]:
	var found: Array[Bay] = []
	var cells: Array = masks.keys()
	cells.sort()
	for cell: Vector2i in cells:
		for heading: int in RoadLanes.DIRECTION_COUNT:
			var bay: Bay = Bay.new()
			bay.first = cell
			bay.second = cell + CityGrid.NEIGHBOUR_OFFSETS[heading]
			bay.heading = heading
			var straight: int = (1 << heading) | (1 << RoadLanes.reverse(heading))
			if int(masks[cell]) != straight or int(masks.get(bay.second, 0)) != straight:
				continue
			if mid_crossings.has(bay.first) or mid_crossings.has(bay.second):
				continue
			if _has_room(grid, bay, bay.first) and _has_room(grid, bay, bay.second):
				found.append(bay)
	return found


## True if people can pass between [param bay] and whatever stands next to
## its road cell [param cell], and no door opens onto the parked car.
static func _has_room(grid: CityGrid, bay: Bay, cell: Vector2i) -> bool:
	var building: Dictionary = grid.get_building_at(cell + CityGrid.NEIGHBOUR_OFFSETS[bay.side()])
	if building.is_empty():
		return true
	var style: String = String(grid.get_definition(building["id"]).get("style", ""))
	if ROOMY_STYLES.has(style):
		return true
	var footprint: Vector2i = grid.get_footprint_size(building["id"], building["rotation"])
	var towards: Vector2i = CityGrid.NEIGHBOUR_OFFSETS[bay.side()]
	var depth: int = footprint.x if towards.x != 0 else footprint.y
	if depth * PlaceholderArt.CELL_SIZE * (1.0 - PlaceholderArt.BUILDING_FOOTPRINT_FILL) / 2.0 < MIN_FRONTAGE:
		return false
	if CityGrid.get_front_direction(building["rotation"]) != -towards:
		return true
	if AWNING_STYLES.has(style):
		return false
	var middle: Vector2 = (Vector2(bay.first) + Vector2(bay.second) + Vector2.ONE) / 2.0
	var door: float = (grid.get_door_position(building) - middle).dot(RoadLanes.direction_vector(bay.heading)) * PlaceholderArt.CELL_SIZE
	return door < DOOR_KEEP_CLEAR.x or door > DOOR_KEEP_CLEAR.y


## Buildings people visit, in map order (so the result never depends on
## the order they were built in).
static func _sorted_visit_buildings(grid: CityGrid) -> Array[Dictionary]:
	var visited: Array[Dictionary] = []
	for building: Dictionary in grid.get_buildings():
		if VISIT_CATEGORIES.has(String(grid.get_definition(building["id"]).get("category", ""))):
			visited.append(building)
	visited.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["cell"] as Vector2i) < (b["cell"] as Vector2i))
	return visited
