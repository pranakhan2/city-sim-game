## Smoke tests for the Market Sort rules (minigames/sorting/sorting_rules.gd).
extends TestCase

## Fixed seed so every run spawns the same items.
const SEED: int = 7

## Simulation step for running the round clock.
const STEP: float = 1.0 / 60.0

var _rules: SortingRules


func before_each() -> void:
	_rules = SortingRules.new()
	_rules.start_round(SEED)


func test_pace_escalates_and_crates_open() -> void:
	var end: float = SortingRules.ROUND_SECONDS
	assert_true(SortingRules.spawn_interval_at(end) < SortingRules.spawn_interval_at(0.0), "items come faster")
	assert_true(SortingRules.belt_seconds_at(end) < SortingRules.belt_seconds_at(0.0), "belt runs faster")
	assert_eq(SortingRules.crate_count_at(0.0), SortingRules.STARTING_CRATES)
	assert_eq(SortingRules.crate_count_at(end), SortingRules.PRODUCE_COUNT, "every crate is open by the end")
	_run_for(SortingRules.CRATE_OPEN_SECONDS[1] + STEP)
	assert_eq(_rules.crate_count, SortingRules.STARTING_CRATES + 1, "a crate opened mid-round")
	var newest_kind: int = _rules.crate_count - 1
	_run_for(SortingRules.spawn_interval_at(_rules.elapsed) + STEP)
	assert_eq(_rules.items[_rules.items.size() - 1].kind, newest_kind, "the next item shows off the new kind")


func test_items_spawn_ride_and_fall_off() -> void:
	_run_for(SortingRules.FIRST_SPAWN_DELAY + STEP)
	assert_eq(_rules.items.size(), 1, "first item after the opening delay")
	var first: SortingRules.Item = _rules.items[0]
	_rules.streak = 3
	_run_for(SortingRules.BELT_SECONDS_START)
	assert_true(_rules.find_item(first.id) == null, "unsorted item fell off the end")
	assert_eq(_rules.missed_count, 1)
	assert_eq(_rules.streak, 0, "a miss breaks the streak")


func test_held_items_stay_put() -> void:
	_run_for(SortingRules.FIRST_SPAWN_DELAY + STEP)
	var item: SortingRules.Item = _rules.items[0]
	_rules.set_held(item.id, true)
	var progress: float = item.progress
	_run_for(1.0)
	assert_eq(item.progress, progress, "a held item does not move")


func test_correct_and_wrong_sorts() -> void:
	var item: SortingRules.Item = _spawn_until(func(candidate: SortingRules.Item) -> bool: return not candidate.spoiled)
	var wrong_crate: int = (item.kind + 1) % _rules.crate_count
	assert_eq(_rules.sort_item(item.id, wrong_crate), SortingRules.SortOutcome.WRONG)
	assert_true(_rules.find_item(item.id) != null, "a wrong item goes back on the belt")
	assert_eq(_rules.sort_item(item.id, SortingRules.BIN), SortingRules.SortOutcome.WRONG, "good food is not rubbish")
	assert_eq(_rules.score, 0, "the score never goes below zero")
	assert_eq(_rules.sort_item(item.id, item.kind), SortingRules.SortOutcome.CORRECT)
	assert_true(_rules.find_item(item.id) == null, "a sorted item leaves the belt")
	assert_eq(_rules.score, SortingRules.POINTS_PER_SORT)
	assert_eq(_rules.sort_item(item.id, item.kind), SortingRules.SortOutcome.IGNORED, "cannot sort twice")


func test_spoiled_items_go_in_the_bin() -> void:
	_run_for(SortingRules.SPOILED_START_SECONDS)
	var item: SortingRules.Item = _spawn_until(func(candidate: SortingRules.Item) -> bool: return candidate.spoiled)
	assert_eq(_rules.sort_item(item.id, item.kind), SortingRules.SortOutcome.WRONG, "spoiled food is not for sale")
	assert_eq(_rules.sort_item(item.id, SortingRules.BIN), SortingRules.SortOutcome.BINNED)


func test_streak_raises_multiplier_and_mistake_resets_it() -> void:
	assert_eq(SortingRules.multiplier_for_streak(0), 1)
	assert_eq(SortingRules.multiplier_for_streak(SortingRules.STREAK_PER_MULTIPLIER), 2)
	assert_eq(SortingRules.multiplier_for_streak(1000), SortingRules.MAX_MULTIPLIER, "multiplier is capped")
	_rules.streak = SortingRules.STREAK_PER_MULTIPLIER * 2
	var item: SortingRules.Item = _spawn_until(func(candidate: SortingRules.Item) -> bool: return not candidate.spoiled)
	_rules.sort_item(item.id, item.kind)
	assert_eq(_rules.last_points, SortingRules.POINTS_PER_SORT * 3, "streak 11 scores triple")
	var next: SortingRules.Item = _spawn_until(func(candidate: SortingRules.Item) -> bool: return not candidate.spoiled)
	_rules.sort_item(next.id, (next.kind + 1) % _rules.crate_count)
	assert_eq(_rules.streak, 0, "a wrong crate breaks the streak")


func test_rush_order_pays_bonus() -> void:
	_run_for(SortingRules.RUSH_FIRST_SECONDS + STEP)
	assert_true(_rules.rush != null, "a rush order starts")
	var kind: int = _rules.rush.kind
	var score_before: int = _rules.score
	for _delivery: int in SortingRules.RUSH_ITEMS_NEEDED:
		var item: SortingRules.Item = _spawn_until(func(candidate: SortingRules.Item) -> bool:
			return candidate.kind == kind and not candidate.spoiled)
		_rules.sort_item(item.id, kind)
	assert_true(_rules.rush == null, "the order is filled")
	assert_true(_rules.score >= score_before + SortingRules.RUSH_BONUS, "rush bonus paid")


func test_round_ends() -> void:
	_run_for(SortingRules.ROUND_SECONDS + 1.0)
	assert_true(_rules.is_round_over())
	assert_eq(_rules.time_left(), 0.0)
	var spawned_before: int = _rules.items.size()
	_rules.advance_time(1.0)
	assert_eq(_rules.items.size(), spawned_before, "nothing moves or spawns after the round")


# --- Helpers -----------------------------------------------------------------

func _run_for(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		_rules.advance_time(minf(STEP, left))
		left -= STEP


## Runs the clock until an item matching [param wanted] is on the belt
## (sorting nothing else), and returns it.
func _spawn_until(wanted: Callable) -> SortingRules.Item:
	for _attempt: int in 2000:
		for item: SortingRules.Item in _rules.items:
			if wanted.call(item):
				return item
		_rules.advance_time(STEP)
	assert_true(false, "no matching item spawned")
	return SortingRules.Item.new()
