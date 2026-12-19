## Clock, score and customer orders for one round of Tinker Bench (no nodes,
## smoke-tested in tests/test_merge.gd).
##
## [MergeBoard] says what was merged; this class turns that into points,
## runs the round clock and manages the order slots. Orders ask for an item
## of a given tier; delivering one removes it from the bench and pays more
## than merging it would, so the player keeps choosing between "deliver now"
## and "build up". Customers leave after a while (no penalty) and new ones
## arrive, asking for higher tiers as the player completes orders.
class_name MergeRound
extends RefCounted

## One customer order.
class Order:
	extends RefCounted
	## Tier of the item the customer wants.
	var tier: int = 0
	## Seconds until the customer gives up.
	var time_left: float = 0.0

	## A fresh order for [param wanted_tier] with full patience.
	func _init(wanted_tier: int) -> void:
		tier = wanted_tier
		time_left = MergeTuning.ORDER_PATIENCE_SECONDS

	## Remaining patience as 0..1 (drawn as a bar on the order card).
	func patience_ratio() -> float:
		return clampf(time_left / MergeTuning.ORDER_PATIENCE_SECONDS, 0.0, 1.0)


## What changed in one [method tick]: slot indices whose order expired and
## slot indices that just got a new order.
class TickResult:
	extends RefCounted
	## Slots whose customer gave up this tick.
	var expired: Array[int] = []
	## Slots that received a new order this tick.
	var arrived: Array[int] = []


## Returned by order searches that find nothing.
const NO_SLOT: int = -1

## Points earned so far this round.
var score: int = 0

## Seconds left on the round clock.
var time_left: float = MergeTuning.ROUND_SECONDS

## Orders delivered this round (raises the tiers new customers ask for).
var orders_completed: int = 0

## Masterpieces shipped this round.
var masterpieces: int = 0

## One entry per slot: an [MergeRound.Order], or null while waiting for a customer.
var orders: Array[Order] = []

## Seconds until each empty slot gets its next order (index = slot).
var _refill_timers: Array[float] = []
var _board: MergeBoard


## Resets to the start of a round. Orders are rolled with [param board]'s
## random generator so a seeded bench gives repeatable rounds.
func start(board: MergeBoard) -> void:
	_board = board
	score = 0
	time_left = MergeTuning.ROUND_SECONDS
	orders_completed = 0
	masterpieces = 0
	orders.clear()
	_refill_timers.clear()
	for slot: int in MergeTuning.ORDER_SLOTS:
		orders.append(_new_order())
		_refill_timers.append(0.0)


## Advances the clock and the orders by [param delta] seconds.
func tick(delta: float) -> TickResult:
	var result: TickResult = TickResult.new()
	time_left = maxf(0.0, time_left - delta)
	for slot: int in orders.size():
		var order: Order = orders[slot]
		if order != null:
			order.time_left -= delta
			if order.time_left <= 0.0:
				_clear_slot(slot)
				result.expired.append(slot)
		else:
			_refill_timers[slot] -= delta
			if _refill_timers[slot] <= 0.0:
				orders[slot] = _new_order()
				result.arrived.append(slot)
	return result


## True once the clock has run out.
func is_time_up() -> bool:
	return time_left <= 0.0


# --- Scoring -------------------------------------------------------------------

## Points for creating an item of [param new_tier] by merging, without adding them.
static func points_for_merge(new_tier: int) -> int:
	if new_tier < 0 or new_tier >= MergeTuning.MERGE_POINTS.size():
		return 0
	return MergeTuning.MERGE_POINTS[new_tier]


## Points for delivering an order of [param tier], without adding them.
static func points_for_order(tier: int) -> int:
	if tier < 0 or tier >= MergeTuning.ORDER_POINTS.size():
		return 0
	return MergeTuning.ORDER_POINTS[tier]


## Scores a merge that made [param new_tier]; returns the points added.
func score_merge(new_tier: int) -> int:
	var points: int = points_for_merge(new_tier)
	score += points
	return points


## Scores a shipped masterpiece; returns the points added.
func score_masterpiece() -> int:
	masterpieces += 1
	score += MergeTuning.MASTERPIECE_BONUS
	return MergeTuning.MASTERPIECE_BONUS


# --- Orders --------------------------------------------------------------------

## The order in [param slot], or null (waiting for a customer / bad slot).
func get_order(slot: int) -> Order:
	if slot < 0 or slot >= orders.size():
		return null
	return orders[slot]


## True if an item of [param tier] would complete the order in [param slot].
func can_deliver(slot: int, tier: int) -> bool:
	var order: Order = get_order(slot)
	return order != null and order.tier == tier


## The first slot whose order wants [param tier], or [constant NO_SLOT].
func find_order_for_tier(tier: int) -> int:
	for slot: int in orders.size():
		if can_deliver(slot, tier):
			return slot
	return NO_SLOT


## Completes the order in [param slot] with an item of [param tier]. Returns
## the points earned, or 0 if the item does not fit (nothing changes then).
## The bench item is removed by the caller ([method MergeBoard.remove]).
func deliver(slot: int, tier: int) -> int:
	if not can_deliver(slot, tier):
		return 0
	var points: int = points_for_order(tier)
	score += points
	orders_completed += 1
	_clear_slot(slot)
	return points


## A bench cell whose item fits any current order, as [cell, slot], or [].
func find_delivery(board: MergeBoard) -> Array:
	for cell: Vector2i in board.all_cells():
		var tier: int = board.get_tier(cell)
		if tier == MergeBoard.EMPTY:
			continue
		var slot: int = find_order_for_tier(tier)
		if slot != NO_SLOT:
			return [cell, slot]
	return []


## Highest tier new customers ask for right now.
func current_max_order_tier() -> int:
	var steps: int = orders_completed / MergeTuning.ORDERS_PER_DIFFICULTY_STEP
	return mini(MergeTuning.ORDER_CAP_TIER, MergeTuning.ORDER_START_MAX_TIER + steps)


# --- Soft-lock guard -----------------------------------------------------------

## True if the player can still do something useful on [param board]: merge
## a pair, take a part from the supply (a free cell), or deliver an order.
## When this is false the round ends early instead of leaving the player stuck.
func has_any_move(board: MergeBoard) -> bool:
	return board.has_merge() or board.has_empty_cell() or not find_delivery(board).is_empty()


# --- Internals -----------------------------------------------------------------

func _clear_slot(slot: int) -> void:
	orders[slot] = null
	_refill_timers[slot] = MergeTuning.ORDER_REFILL_SECONDS


## A new order whose tier differs from the other open orders where possible,
## so the three cards offer three different goals.
func _new_order() -> Order:
	var low: int = MergeTuning.ORDER_MIN_TIER
	var high: int = current_max_order_tier()
	var taken: Array[int] = []
	for order: Order in orders:
		if order != null:
			taken.append(order.tier)
	var choices: Array[int] = []
	for tier: int in range(low, high + 1):
		if not taken.has(tier):
			choices.append(tier)
	if choices.is_empty():
		return Order.new(_board.random_range(low, high))
	return Order.new(choices[_board.random_range(0, choices.size() - 1)])
