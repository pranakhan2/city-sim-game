## Pure rules for the "Market Sort" mini-game (no nodes).
##
## Produce rides a conveyor belt from left to right. The player sorts each
## item into the crate for its kind (apples into the apple crate, ...) and
## throws spoiled items into the bin. Correct sorts grow a streak that
## raises the points multiplier; a wrong crate or an item that falls off the
## end of the belt breaks the streak. There are no lives and no failure:
## mistakes only cost points.
##
## The round speeds up as it goes: items arrive more often, the belt runs
## faster and extra crates open (3, then 4, then 5 kinds). Every so often a
## "rush order" asks for a few items of one kind quickly for a bonus, which
## gives the player a reason to pick items out of order.
##
## The scene ([code]sorting.gd[/code]) only animates what this class decides,
## so everything here can be smoke-tested headlessly
## ([code]tests/test_sorting.gd[/code]). All balancing numbers are the named
## constants in the "Tunables" section.
class_name SortingRules
extends RefCounted

## A new item appeared at the start of the belt.
signal item_spawned(item: SortingRules.Item)

## [param item] reached the end of the belt unsorted (and was removed).
signal item_missed(item: SortingRules.Item)

## A new crate opened; [param crate_index] is its index (= its produce kind).
signal crate_added(crate_index: int)

## A rush order began (read it from [member rush]).
signal rush_started(order: SortingRules.RushOrder)

## The rush order was filled in time and paid [param bonus] points.
signal rush_completed(order: SortingRules.RushOrder, bonus: int)

## The rush order ran out of time unfilled.
signal rush_expired(order: SortingRules.RushOrder)

## Kinds of produce. The value is also the index of the crate that takes it.
enum Produce { APPLE, BREAD, CHEESE, FISH, FLOWER }

## What happened when the player dropped an item on a target.
enum SortOutcome {
	IGNORED, ## Not allowed (unknown item, round over, bad target...).
	CORRECT, ## Good produce into its own crate.
	BINNED, ## A spoiled item into the bin.
	WRONG, ## Wrong crate (or good produce into the bin). The item goes back on the belt.
}

## One piece of produce on the belt.
class Item:
	extends RefCounted
	## Unique id within the round (the scene keys its views by it).
	var id: int = 0
	## A [enum Produce] value.
	var kind: int = Produce.APPLE
	## Spoiled items belong in the bin, not in a crate.
	var spoiled: bool = false
	## 0 at the start of the belt, 1 at the end (where it falls off).
	var progress: float = 0.0
	## While held (being dragged) the item does not move along the belt.
	var held: bool = false


## A timed request for [member needed] items of one kind.
class RushOrder:
	extends RefCounted
	## The [enum Produce] kind (and crate index) wanted.
	var kind: int = Produce.APPLE
	## Items needed to fill the order.
	var needed: int = 0
	## Items delivered so far.
	var delivered: int = 0
	## Seconds left to fill it.
	var time_left: float = 0.0
	## Length of the order, for drawing a countdown bar.
	var duration: float = 0.0

	## Fraction of the order's time still left (1 = just started).
	func time_fraction() -> float:
		return time_left / duration if duration > 0.0 else 0.0

# --- Tunables ----------------------------------------------------------------

## Length of one round, in seconds.
const ROUND_SECONDS: float = 80.0

## Seconds before the first item appears, so the player can get their bearings.
const FIRST_SPAWN_DELAY: float = 0.6

## Seconds between new items at the start and at the very end of the round
## (linearly in between).
const SPAWN_INTERVAL_START: float = 1.7
const SPAWN_INTERVAL_END: float = 0.85

## Seconds an item takes to ride the whole belt at the start and at the end.
const BELT_SECONDS_START: float = 7.5
const BELT_SECONDS_END: float = 4.8

## Most items allowed on the belt at once (spawning waits when it is full).
const MAX_ITEMS_ON_BELT: int = 8

## Round time (seconds elapsed) at which each crate count begins: entry i
## means "from this time on there are [constant STARTING_CRATES] + i crates".
const CRATE_OPEN_SECONDS: Array[float] = [0.0, 22.0, 45.0]

## Crates open at the start of the round.
const STARTING_CRATES: int = 3

## Spoiled items start appearing after this many seconds...
const SPOILED_START_SECONDS: float = 12.0

## ...with this chance per new item.
const SPOILED_CHANCE: float = 0.12

## The first rush order starts this many seconds into the round...
const RUSH_FIRST_SECONDS: float = 16.0

## ...and the next one this many seconds after the previous one ends.
const RUSH_GAP_SECONDS: float = 9.0

## Items a rush order needs, and the seconds the player has to deliver them.
const RUSH_ITEMS_NEEDED: int = 3
const RUSH_SECONDS: float = 12.0

## Flat bonus for filling a rush order.
const RUSH_BONUS: int = 150

## No new rush order starts with fewer than this many seconds left.
const RUSH_LATEST_START_SECONDS_LEFT: float = 8.0

## While a rush order runs, this share of new (good) items is the wanted kind,
## so the order can always be filled by a quick player.
const RUSH_KIND_CHANCE: float = 0.45

## Points for a correct sort and for binning a spoiled item (before the multiplier).
const POINTS_PER_SORT: int = 10
const POINTS_PER_BIN: int = 10

## Points lost for a wrong crate (the score never drops below zero).
const WRONG_PENALTY: int = 5

## Correct sorts in a row needed for each step up of the multiplier.
const STREAK_PER_MULTIPLIER: int = 5

## Highest points multiplier.
const MAX_MULTIPLIER: int = 4

## Minimum scores for 1, 2 and 3 stars. Calibrated by simulating players
## who sort the oldest item (rush items first) at a steady pace, 20 seeded
## rounds each (median, range): slow and sloppy (~1.5 s per item, 85% right)
## ~1100 (900-1800); typical (~1.1 s, 92%) ~2000 (1350-2800); quick and
## careful (~0.8 s, 97%) ~2650 (1950-3100); flawless (~0.6 s) ~2900.
const STAR_THRESHOLDS: Array[int] = [0, 1300, 2400]

# --- Other constants ---------------------------------------------------------

## Pass to [method start_round] to use a random seed.
const RANDOM_SEED: int = -1

## Target id of the bin (crates use their index 0..crate_count-1).
const BIN: int = -1

## Number of produce kinds (and the most crates a round can open).
const PRODUCE_COUNT: int = 5

# --- State -------------------------------------------------------------------

## Items currently on the belt (including held ones), oldest first.
var items: Array[Item] = []

## Crates open right now (crate i takes [enum Produce] i).
var crate_count: int = STARTING_CRATES

## Score so far this round (never negative).
var score: int = 0

## Correct sorts in a row (0 after a mistake or a miss).
var streak: int = 0

## Longest streak this round.
var best_streak: int = 0

## Totals for the round, handy for the results and for tuning.
var sorted_count: int = 0
var wrong_count: int = 0
var missed_count: int = 0

## Seconds played so far this round.
var elapsed: float = 0.0

## The active rush order, or null.
var rush: RushOrder = null

## Points the most recent correct sort / bin earned (after the multiplier).
var last_points: int = 0

var _next_item_id: int = 1
var _spawn_countdown: float = FIRST_SPAWN_DELAY
## Seconds until the next rush order may start (counts down while none runs).
var _rush_countdown: float = RUSH_FIRST_SECONDS
## Kind to spawn next regardless of chance (-1 = none); used to show off a
## newly opened crate straight away.
var _forced_kind: int = -1
var _last_rush_kind: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Resets everything for a new round. Pass a fixed [param seed_value] for a
## repeatable round (tests), or [constant RANDOM_SEED].
func start_round(seed_value: int = RANDOM_SEED) -> void:
	if seed_value == RANDOM_SEED:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	items.clear()
	crate_count = STARTING_CRATES
	score = 0
	streak = 0
	best_streak = 0
	sorted_count = 0
	wrong_count = 0
	missed_count = 0
	elapsed = 0.0
	rush = null
	last_points = 0
	_next_item_id = 1
	_spawn_countdown = FIRST_SPAWN_DELAY
	_rush_countdown = RUSH_FIRST_SECONDS
	_forced_kind = -1
	_last_rush_kind = -1


## Runs the round forward by [param delta] seconds: moves the belt, drops
## items off the end, spawns new ones, opens crates and runs rush orders.
func advance_time(delta: float) -> void:
	if is_round_over() or delta <= 0.0:
		return
	elapsed = minf(elapsed + delta, ROUND_SECONDS)
	_move_belt(delta)
	_update_crates()
	_update_spawning(delta)
	_update_rush(delta)


## The player dropped item [param item_id] on [param target] (a crate index
## or [constant BIN]). Scores it and reports what happened. A correct sort or
## bin removes the item; a wrong one puts it back on the belt.
func sort_item(item_id: int, target: int) -> SortOutcome:
	var item: Item = find_item(item_id)
	if item == null or is_round_over() or not is_valid_target(target):
		return SortOutcome.IGNORED
	item.held = false
	if item.spoiled != (target == BIN) or (not item.spoiled and target != item.kind):
		_score_wrong()
		return SortOutcome.WRONG
	items.erase(item)
	_score_right(item.spoiled)
	if not item.spoiled:
		_deliver_to_rush(item.kind)
	return SortOutcome.BINNED if item.spoiled else SortOutcome.CORRECT


## Marks item [param item_id] as held (picked up) or released. Held items
## stay where they are on the belt.
func set_held(item_id: int, held: bool) -> void:
	var item: Item = find_item(item_id)
	if item != null:
		item.held = held


## The item with [param item_id], or null if it is no longer on the belt.
func find_item(item_id: int) -> Item:
	for item: Item in items:
		if item.id == item_id:
			return item
	return null


## True for an open crate index or the bin.
func is_valid_target(target: int) -> bool:
	return target == BIN or (target >= 0 and target < crate_count)


## Seconds left in the round.
func time_left() -> float:
	return ROUND_SECONDS - elapsed


## True when the round clock has run out.
func is_round_over() -> bool:
	return elapsed >= ROUND_SECONDS


## Current points multiplier (1 .. [constant MAX_MULTIPLIER]).
func multiplier() -> int:
	return multiplier_for_streak(streak)


## Multiplier earned by a streak of [param streak_length] correct sorts.
static func multiplier_for_streak(streak_length: int) -> int:
	return mini(1 + streak_length / STREAK_PER_MULTIPLIER, MAX_MULTIPLIER)


## Seconds between new items [param at_seconds] into the round.
static func spawn_interval_at(at_seconds: float) -> float:
	return lerpf(SPAWN_INTERVAL_START, SPAWN_INTERVAL_END, _round_fraction(at_seconds))


## Seconds an item needs to ride the whole belt [param at_seconds] into the round.
static func belt_seconds_at(at_seconds: float) -> float:
	return lerpf(BELT_SECONDS_START, BELT_SECONDS_END, _round_fraction(at_seconds))


## Number of crates open [param at_seconds] into the round.
static func crate_count_at(at_seconds: float) -> int:
	var count: int = STARTING_CRATES
	for index: int in range(1, CRATE_OPEN_SECONDS.size()):
		if at_seconds >= CRATE_OPEN_SECONDS[index]:
			count = STARTING_CRATES + index
	return mini(count, PRODUCE_COUNT)


## Smallest gap between two neighbouring new items over the whole round, as
## a fraction of the belt length (the view sizes items so they never overlap).
static func min_spacing_fraction() -> float:
	# Both timings change linearly, so the ratio is smallest at one of the ends.
	return minf(SPAWN_INTERVAL_START / BELT_SECONDS_START, SPAWN_INTERVAL_END / BELT_SECONDS_END)


# --- Internals ---------------------------------------------------------------

static func _round_fraction(at_seconds: float) -> float:
	return clampf(at_seconds / ROUND_SECONDS, 0.0, 1.0)


func _move_belt(delta: float) -> void:
	var step: float = delta / belt_seconds_at(elapsed)
	# Iterate over a copy: items that fall off are removed as we go.
	for item: Item in items.duplicate():
		if item.held:
			continue
		item.progress += step
		if item.progress >= 1.0:
			items.erase(item)
			missed_count += 1
			streak = 0
			item_missed.emit(item)


func _update_crates() -> void:
	var wanted: int = crate_count_at(elapsed)
	while crate_count < wanted:
		crate_count += 1
		# Show the new kind straight away so the player learns where it goes.
		_forced_kind = crate_count - 1
		crate_added.emit(crate_count - 1)


func _update_spawning(delta: float) -> void:
	_spawn_countdown -= delta
	if _spawn_countdown > 0.0:
		return
	if items.size() >= MAX_ITEMS_ON_BELT:
		_spawn_countdown = 0.0  # Try again next frame, once space frees up.
		return
	_spawn_countdown += spawn_interval_at(elapsed)
	_spawn_item()


func _spawn_item() -> void:
	var item: Item = Item.new()
	item.id = _next_item_id
	_next_item_id += 1
	if _forced_kind >= 0:
		item.kind = _forced_kind
		_forced_kind = -1
	else:
		item.spoiled = elapsed >= SPOILED_START_SECONDS and _rng.randf() < SPOILED_CHANCE
		item.kind = _pick_kind()
	items.append(item)
	item_spawned.emit(item)


func _pick_kind() -> int:
	if rush != null and _rng.randf() < RUSH_KIND_CHANCE:
		return rush.kind
	return _rng.randi_range(0, crate_count - 1)


func _update_rush(delta: float) -> void:
	if rush != null:
		rush.time_left -= delta
		if rush.time_left <= 0.0 or is_round_over():
			var expired: RushOrder = rush
			rush = null
			_rush_countdown = RUSH_GAP_SECONDS
			rush_expired.emit(expired)
		return
	_rush_countdown -= delta
	if _rush_countdown <= 0.0 and time_left() >= RUSH_LATEST_START_SECONDS_LEFT:
		_start_rush()


func _start_rush() -> void:
	rush = RushOrder.new()
	rush.kind = _rng.randi_range(0, crate_count - 1)
	if rush.kind == _last_rush_kind:
		# Never ask for the same thing twice in a row.
		rush.kind = (rush.kind + 1) % crate_count
	_last_rush_kind = rush.kind
	rush.needed = RUSH_ITEMS_NEEDED
	rush.duration = RUSH_SECONDS
	rush.time_left = RUSH_SECONDS
	rush_started.emit(rush)


func _deliver_to_rush(kind: int) -> void:
	if rush == null or rush.kind != kind:
		return
	rush.delivered += 1
	if rush.delivered < rush.needed:
		return
	var filled: RushOrder = rush
	rush = null
	_rush_countdown = RUSH_GAP_SECONDS
	score += RUSH_BONUS
	rush_completed.emit(filled, RUSH_BONUS)


func _score_right(spoiled: bool) -> void:
	streak += 1
	best_streak = maxi(best_streak, streak)
	sorted_count += 1
	var base: int = POINTS_PER_BIN if spoiled else POINTS_PER_SORT
	last_points = base * multiplier()
	score += last_points


func _score_wrong() -> void:
	streak = 0
	wrong_count += 1
	last_points = 0
	score = maxi(0, score - WRONG_PENALTY)
