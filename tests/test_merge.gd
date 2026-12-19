## Smoke tests for the Tinker Bench merge-puzzle rules (MergeBoard and
## MergeRound, no nodes): merge validity, tier-up, supply spawns, orders and
## scoring, and the no-moves (soft-lock) guard.
extends TestCase

## Fixed seed so any failure is repeatable.
const SEED: int = 4321


func _bench(rows: Array) -> MergeBoard:
	var board: MergeBoard = MergeBoard.new(rows[0].size(), rows.size(), SEED)
	board.load_tiers(rows)
	return board


func test_only_identical_items_merge_and_they_tier_up() -> void:
	var board: MergeBoard = _bench([[1, 1, 2], [0, 2, MergeTuning.MAX_TIER]])
	assert_true(board.can_merge(Vector2i(0, 0), Vector2i(1, 0)), "two nails merge")
	assert_false(board.can_merge(Vector2i(0, 0), Vector2i(2, 0)), "nail and nut do not merge")
	assert_false(board.can_merge(Vector2i(0, 0), Vector2i(0, 0)), "an item cannot merge with itself")
	assert_false(board.can_merge(Vector2i(0, 1), Vector2i(0, 0)), "an empty cell cannot merge")
	assert_eq(board.merge(Vector2i(0, 0), Vector2i(2, 0)), MergeBoard.EMPTY, "refused merge returns EMPTY")
	assert_eq(board.get_tier(Vector2i(0, 0)), 1, "refused merge changes nothing")
	# Items merge from anywhere on the bench, not only neighbours.
	assert_eq(board.merge(Vector2i(2, 0), Vector2i(1, 1)), 3, "two nuts make a plank")
	assert_eq(board.get_tier(Vector2i(2, 0)), MergeBoard.EMPTY, "the dragged item is used up")
	assert_eq(board.get_tier(Vector2i(1, 1)), 3, "the target holds the new tier")


func test_top_tier_items_do_not_merge() -> void:
	var top: int = MergeTuning.MAX_TIER
	var board: MergeBoard = _bench([[top, top]])
	assert_false(board.can_merge(Vector2i(0, 0), Vector2i(1, 0)), "masterpieces cannot merge further")
	assert_true(board.find_merge_pair().is_empty(), "no merge pair among top-tier items")


func test_move_and_swap() -> void:
	var board: MergeBoard = _bench([[1, 2, 0]])
	assert_true(board.move_or_swap(Vector2i(0, 0), Vector2i(2, 0)), "move to an empty cell")
	assert_eq(board.get_tier(Vector2i(2, 0)), 1, "item arrived")
	assert_true(board.is_empty(Vector2i(0, 0)), "old cell is free")
	assert_true(board.move_or_swap(Vector2i(1, 0), Vector2i(2, 0)), "different items swap")
	assert_eq([board.get_tier(Vector2i(1, 0)), board.get_tier(Vector2i(2, 0))], [1, 2], "swapped")
	assert_false(board.move_or_swap(Vector2i(0, 0), Vector2i(1, 0)), "cannot move an empty cell")


func test_supply_fills_only_empty_cells_until_full() -> void:
	var board: MergeBoard = MergeBoard.new(3, 2, SEED)
	var cells_seen: Dictionary = {}
	for i: int in 6:
		var cell: Vector2i = board.spawn_supply()
		assert_true(board.is_inside(cell), "spawn %d landed on the bench" % i)
		assert_false(cells_seen.has(cell), "spawn %d used a free cell" % i)
		cells_seen[cell] = true
		var tier: int = board.get_tier(cell)
		assert_true(tier == 1 or tier == 2, "supply hands out tier 1 or 2")
	assert_false(board.has_empty_cell(), "bench is full")
	assert_eq(board.spawn_supply(), MergeBoard.NO_CELL, "a full bench refuses new parts")


func test_merge_pair_hint_prefers_lowest_tier() -> void:
	var board: MergeBoard = _bench([[3, 2, 3], [2, 4, 0]])
	var pair: Array[Vector2i] = board.find_merge_pair()
	assert_eq(pair.size(), 2, "a pair is found")
	assert_eq(board.get_tier(pair[0]), 2, "lowest tier first")
	assert_true(board.can_merge(pair[0], pair[1]), "the hinted pair really merges")


func test_orders_deliver_score_and_refill() -> void:
	var board: MergeBoard = _bench([[2, 3, 1]])
	var round_state: MergeRound = MergeRound.new()
	round_state.start(board)
	assert_eq(round_state.orders.size(), MergeTuning.ORDER_SLOTS, "every slot starts with an order")
	var order: MergeRound.Order = round_state.get_order(0)
	assert_true(order.tier >= MergeTuning.ORDER_MIN_TIER and order.tier <= MergeTuning.ORDER_START_MAX_TIER, "first orders ask for low tiers")
	var wrong_tier: int = order.tier + 1
	assert_eq(round_state.deliver(0, wrong_tier), 0, "the wrong item is refused")
	assert_eq(round_state.score, 0, "refused delivery scores nothing")
	var points: int = round_state.deliver(0, order.tier)
	assert_eq(points, MergeTuning.ORDER_POINTS[order.tier], "delivery pays the order's points")
	assert_eq(round_state.score, points, "score includes the delivery")
	assert_eq(round_state.get_order(0), null, "the slot waits for a new customer")
	var tick: MergeRound.TickResult = round_state.tick(MergeTuning.ORDER_REFILL_SECONDS + 0.01)
	assert_true(tick.arrived.has(0), "a new customer arrives after the refill delay")
	assert_true(round_state.get_order(0) != null, "slot is filled again")


func test_orders_expire_and_clock_runs_out() -> void:
	var round_state: MergeRound = MergeRound.new()
	round_state.start(MergeBoard.new(2, 2, SEED))
	var tick: MergeRound.TickResult = round_state.tick(MergeTuning.ORDER_PATIENCE_SECONDS + 0.01)
	assert_eq(tick.expired.size(), MergeTuning.ORDER_SLOTS, "impatient customers leave")
	assert_false(round_state.is_time_up(), "the round is still running")
	round_state.tick(MergeTuning.ROUND_SECONDS)
	assert_true(round_state.is_time_up(), "the clock runs out")
	assert_eq(round_state.time_left, 0.0, "time never goes negative")


func test_merge_scoring_and_masterpiece_bonus() -> void:
	var round_state: MergeRound = MergeRound.new()
	round_state.start(MergeBoard.new(2, 2, SEED))
	assert_eq(round_state.score_merge(3), MergeTuning.MERGE_POINTS[3], "merge points come from the tuning table")
	assert_eq(round_state.score_masterpiece(), MergeTuning.MASTERPIECE_BONUS, "masterpiece bonus")
	assert_eq(round_state.score, MergeTuning.MERGE_POINTS[3] + MergeTuning.MASTERPIECE_BONUS, "score adds up")
	assert_eq(MergeRound.points_for_merge(99), 0, "out-of-range tiers score nothing")


func test_no_moves_is_detected() -> void:
	# A full 2x2 bench of different tiers: no pair, no free cell.
	var board: MergeBoard = _bench([[1, 2], [3, 4]])
	var round_state: MergeRound = MergeRound.new()
	round_state.start(board)
	for slot: int in round_state.orders.size():
		round_state.orders[slot] = MergeRound.Order.new(MergeTuning.MAX_TIER - 1)
	assert_false(round_state.has_any_move(board), "stuck bench is detected")
	round_state.orders[0] = MergeRound.Order.new(4)
	assert_true(round_state.has_any_move(board), "a deliverable order is a move")
	round_state.orders[0] = null
	board.set_tier(Vector2i(1, 1), 1)
	assert_true(round_state.has_any_move(board), "a pair is a move")
	board.remove(Vector2i(1, 1))
	assert_true(round_state.has_any_move(board), "a free cell (supply) is a move")


func test_standard_full_bench_always_has_a_merge() -> void:
	# Why the real game cannot lock up: 25 cells but only MAX_TIER - 1
	# mergeable tiers (masterpieces ship at once), so a full bench has a pair.
	var board: MergeBoard = MergeBoard.new(MergeTuning.BOARD_WIDTH, MergeTuning.BOARD_HEIGHT, SEED)
	var cell_index: int = 0
	for cell: Vector2i in board.all_cells():
		board.set_tier(cell, 1 + cell_index % (MergeTuning.MAX_TIER - 1))
		cell_index += 1
	assert_true(board.has_merge(), "a full standard bench holds a mergeable pair")
