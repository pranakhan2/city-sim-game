## Gameplay tunables for "Tinker Bench" (the Workshop's merge puzzle), in one place.
##
## Designers: everything that changes how a round plays or scores lives here.
## Look-and-feel numbers (animation times, sizes, colours) live in the view
## scripts because they do not affect balance. Index 0 of the per-tier arrays
## is unused so that [code]ARRAY[tier][/code] reads naturally (tiers start at 1).
class_name MergeTuning
extends RefCounted

## Columns on the workbench.
const BOARD_WIDTH: int = 5

## Rows on the workbench.
const BOARD_HEIGHT: int = 5

## Highest tier in the crafting chain. Making one ships it straight away as a
## "masterpiece" (bonus points, and its bench cell is freed).
const MAX_TIER: int = 8

## Player-facing name of each tier (index = tier).
const TIER_NAMES: Array[String] = [
	"",
	"Nail",
	"Nut",
	"Plank",
	"Gear",
	"Toolbox",
	"Chair",
	"Lamp",
	"Cottage",
]

## Length of one round in seconds.
const ROUND_SECONDS: float = 120.0

## Items already on the bench when a round starts (tier 1 or 2, as the supply).
const STARTING_ITEMS: int = 6

## Chance that the supply crate hands out a tier-2 part instead of a tier-1 one.
const SUPPLY_TIER_TWO_CHANCE: float = 0.2

## Points for creating an item of each tier by merging (index = new tier).
## Doubles per tier, which pays the same per supply part at every tier:
## merging is steady small change, orders are where the big points are.
const MERGE_POINTS: Array[int] = [0, 0, 5, 10, 20, 40, 80, 160, 320]

## Extra points when a [constant MAX_TIER] masterpiece ships.
const MASTERPIECE_BONUS: int = 1500

## Number of customer order slots shown at once.
const ORDER_SLOTS: int = 3

## Points for delivering an order, by the tier it asks for (index = tier).
## Worth several times the merges that built the item, and slightly more per
## supply part the higher the tier (t2 = 20 per part ... t6 = 37), so the
## decision is "deliver the small order now" versus "build up for the big one
## before that customer runs out of patience".
const ORDER_POINTS: Array[int] = [0, 0, 40, 100, 250, 550, 1200, 2400, 0]

## Lowest tier an order can ask for.
const ORDER_MIN_TIER: int = 2

## Highest tier the first orders ask for; rises as orders are completed.
const ORDER_START_MAX_TIER: int = 3

## Highest tier any order can ask for.
const ORDER_CAP_TIER: int = 6

## Completed orders needed for the requested tier range to grow by one.
const ORDERS_PER_DIFFICULTY_STEP: int = 2

## Seconds a customer waits before the order is withdrawn (no penalty).
const ORDER_PATIENCE_SECONDS: float = 45.0

## Seconds before an empty order slot gets a new customer.
const ORDER_REFILL_SECONDS: float = 2.5

## Minimum score for 1, 2 and 3 stars. One star is always earned for
## finishing (there are no failure states in this game).
## Tuning notes (300 headless simulated rounds per strategy and pace; the bot
## always merges the lowest pair and taps the crate when it cannot):
## - delivers every order, one action per 1.4 s: median ~2,250 (p25 ~2,150)
## - same, one action per 1.1 s: median ~2,900 (p90 ~3,130)
## - only delivers tier 3+, builds the rest up, 1.1 s: median ~3,350
## - never delivers, 1.1 s: ~1,300 (orders matter!)
## So a relaxed player who fills orders gets 2 stars, and 3 stars needs
## quick hands plus saving parts for the bigger orders.
const STAR_THRESHOLDS: Array[int] = [0, 2000, 3200]
