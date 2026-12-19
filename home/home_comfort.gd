## How the furniture in the home turns into what the family house does for
## the family - no nodes, no autoloads (smoke-tested in tests/test_home.gd).
##
## The family house in the city "serves" needs like any building
## (data/buildings.json): one standard visit restores that many points.
## For the house those amounts come from here instead of buildings.json:
## 1. Start from [code]base_serves[/code] (an empty home still lets you nap).
## 2. For each need, take every placed item's boost for it, biggest first;
##    the 1st counts fully, each further one [code]diminishing_factor[/code]
##    of the one before (x1, x0.5, x0.25...), so ten lamps are not ten
##    times as cosy as one.
## 3. Clamp to the need's cap, so the home can never make the city's
##    shops and parks pointless.
## All numbers live in data/home.json "comfort"; boosts in data/furniture.json.
class_name HomeComfort
extends RefCounted

## Fallback when data/home.json lacks a value.
const DEFAULT_DIMINISHING_FACTOR: float = 0.5
const DEFAULT_CAP: int = 50
const DEFAULT_RATING_LABEL: String = ""

## Need ids in display order (from data/needs.json).
var need_ids: Array[String] = []

var _definitions: Dictionary = {}
var _base_serves: Dictionary = {}
var _caps: Dictionary = {}
var _diminishing_factor: float = DEFAULT_DIMINISHING_FACTOR
## Rating labels, highest "min" first.
var _rating_labels: Array[Dictionary] = []


## [param comfort_rules] is data/home.json "comfort"; [param definitions]
## maps furniture id -> definition (for "boosts"); [param needs] lists the
## need ids in display order.
func _init(comfort_rules: Dictionary, definitions: Dictionary, needs: Array[String]) -> void:
	need_ids = needs.duplicate()
	_definitions = definitions
	_base_serves = comfort_rules.get("base_serves", {})
	_caps = comfort_rules.get("caps", {})
	_diminishing_factor = clampf(float(comfort_rules.get("diminishing_factor", DEFAULT_DIMINISHING_FACTOR)), 0.0, 1.0)
	for entry: Variant in comfort_rules.get("rating_labels", []):
		if entry is Dictionary:
			_rating_labels.append(entry)
	_rating_labels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("min", 0.0)) > float(b.get("min", 0.0)))


# --- The house's restore amounts ----------------------------------------------------

## What the house restores per standard visit with [param item_ids]
## placed: need id -> whole points, only needs above 0 (the same shape as a
## building's "serves" in buildings.json).
func compute_serves(item_ids: Array[String]) -> Dictionary:
	var serves: Dictionary = {}
	for need: String in need_ids:
		var amount: int = compute_need(item_ids, need)
		if amount > 0:
			serves[need] = amount
	return serves


## The house's restore amount for one [param need] with [param item_ids] placed.
func compute_need(item_ids: Array[String], need: String) -> int:
	var boosts: Array[float] = []
	for item_id: String in item_ids:
		var boost: float = get_boost(item_id, need)
		if boost > 0.0:
			boosts.append(boost)
	boosts.sort()
	boosts.reverse()
	var total: float = float(_base_serves.get(need, 0))
	var weight: float = 1.0
	for boost: float in boosts:
		total += boost * weight
		weight *= _diminishing_factor
	return mini(roundi(total), get_cap(need))


## Change per need ({need: delta}, non-zero only) if [param new_item_id]
## were added to [param item_ids]. Used to preview a purchase.
func preview_add(item_ids: Array[String], new_item_id: String) -> Dictionary:
	var with_item: Array[String] = item_ids.duplicate()
	with_item.append(new_item_id)
	return _difference(compute_serves(with_item), compute_serves(item_ids))


## Change per need if one [param item_id] were taken away (selling it).
func preview_remove(item_ids: Array[String], item_id: String) -> Dictionary:
	var without_item: Array[String] = item_ids.duplicate()
	without_item.erase(item_id)
	return _difference(compute_serves(without_item), compute_serves(item_ids))


# --- Ratings for the "Home comfort" summary ----------------------------------------

## The most the house can restore for [param need].
func get_cap(need: String) -> int:
	return int(_caps.get(need, DEFAULT_CAP))


## How much [param item_id] boosts [param need] before diminishing returns.
func get_boost(item_id: String, need: String) -> float:
	return float(Dictionary(Dictionary(_definitions.get(item_id, {})).get("boosts", {})).get(need, 0.0))


## [param amount] as a share of the need's cap, 0..1.
func get_rating(need: String, amount: int) -> float:
	var cap: int = get_cap(need)
	return clampf(float(amount) / float(cap), 0.0, 1.0) if cap > 0 else 0.0


## Player-facing word for a 0..1 [param rating] ("Basic", "Cosy"...).
func get_rating_label(rating: float) -> String:
	for entry: Dictionary in _rating_labels:
		if rating >= float(entry.get("min", 0.0)):
			return String(entry.get("name", DEFAULT_RATING_LABEL))
	return DEFAULT_RATING_LABEL


func _difference(after: Dictionary, before: Dictionary) -> Dictionary:
	var delta: Dictionary = {}
	for need: String in need_ids:
		var change: int = int(after.get(need, 0)) - int(before.get(need, 0))
		if change != 0:
			delta[need] = change
	return delta
