## The rules of family needs, with no nodes (so they can be smoke-tested
## headlessly - see tests/test_family_needs.gd).
##
## Built from data/needs.json. Need values live in plain dictionaries
## (need id -> float 0..100) owned by [FamilyMember]; this class only
## reads and changes them by the rules:
## - [method decay] lowers needs over time (per-member trait multipliers).
## - [method needs_to_seek] says which needs a member should go and fix,
##   most urgent first.
## - [method visit_restore] / [method is_visit_over] drive a building visit.
## - [method restore] adds to needs, always clamped to 0..100.
## - [method member_mood] / [method family_happiness] summarise how
##   everyone feels; happiness feeds progression through
##   [method tick_happy_xp], [method is_satisfy_bonus_due] and
##   [method cap_to_daily_allowance].
## The only state it keeps is the happy-xp clock.
class_name NeedsLogic
extends RefCounted

## Lowest and highest possible need value.
const MIN_VALUE: float = 0.0
const MAX_VALUE: float = 100.0

## Seconds per minute (decay rates in data are per minute).
const SECONDS_PER_MINUTE: float = 60.0

## Fallbacks used when needs.json lacks a value.
const DEFAULT_SEEK_THRESHOLD: float = 60.0
const DEFAULT_SATISFIED_VALUE: float = 90.0
const DEFAULT_STANDARD_VISIT_SECONDS: float = 8.0
const DEFAULT_MIN_VISIT_SECONDS: float = 4.0
const DEFAULT_MAX_VISIT_SECONDS: float = 18.0
const DEFAULT_MOOD_NAME: String = "Content"

## Data table name (data/needs.json).
const NEEDS_TABLE: String = "needs"

## Below this a member goes looking for something to fix the need.
var seek_threshold: float = DEFAULT_SEEK_THRESHOLD

## A visit ends early once the need it was for reaches this.
var satisfied_value: float = DEFAULT_SATISFIED_VALUE

## Tuning for member behaviour (walk speed, idle times...), straight from
## needs.json "behaviour". Read-only.
var behaviour: Dictionary = {}

## Need definitions in display order (id, name, icon_text, colour, decay_per_minute).
var _needs: Array[Dictionary] = []
var _needs_by_id: Dictionary = {}
var _moods: Array[Dictionary] = []
var _care_actions: Array[Dictionary] = []
var _progression: Dictionary = {}
var _standard_visit_seconds: float = DEFAULT_STANDARD_VISIT_SECONDS
var _min_visit_seconds: float = DEFAULT_MIN_VISIT_SECONDS
var _max_visit_seconds: float = DEFAULT_MAX_VISIT_SECONDS

## Seconds of happy time not yet turned into xp (see [method tick_happy_xp]).
var _happy_seconds: float = 0.0


## Reads the rules from [param table] (the contents of data/needs.json).
func _init(table: Dictionary) -> void:
	for entry: Variant in table.get("needs", []):
		if entry is Dictionary:
			_needs.append(entry)
			_needs_by_id[String(entry.get("id", ""))] = entry
	for entry: Variant in table.get("moods", []):
		if entry is Dictionary:
			_moods.append(entry)
	# Highest threshold first, so the first match is the right mood.
	_moods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("min", 0)) > float(b.get("min", 0)))
	for entry: Variant in table.get("care_actions", []):
		if entry is Dictionary:
			_care_actions.append(entry)
	seek_threshold = float(table.get("seek_threshold", DEFAULT_SEEK_THRESHOLD))
	satisfied_value = float(table.get("satisfied_value", DEFAULT_SATISFIED_VALUE))
	var visit: Dictionary = table.get("visit", {})
	_standard_visit_seconds = maxf(0.1, float(visit.get("standard_seconds", DEFAULT_STANDARD_VISIT_SECONDS)))
	_min_visit_seconds = float(visit.get("min_seconds", DEFAULT_MIN_VISIT_SECONDS))
	_max_visit_seconds = float(visit.get("max_seconds", DEFAULT_MAX_VISIT_SECONDS))
	_progression = table.get("progression", {})
	behaviour = table.get("behaviour", {})


## Rules built from the game's data/needs.json (needs the GameData autoload).
static func from_game_data() -> NeedsLogic:
	return NeedsLogic.new(GameData.get_table(NEEDS_TABLE))


# --- Need definitions --------------------------------------------------------------

## Need ids in display order ("hunger", "energy", "fun", "social", "comfort").
func get_need_ids() -> Array[String]:
	var ids: Array[String] = []
	for definition: Dictionary in _needs:
		ids.append(String(definition.get("id", "")))
	return ids


## The needs.json entry for [param need] ({} if unknown).
func get_need_definition(need: String) -> Dictionary:
	return _needs_by_id.get(need, {})


## Player-facing name ("Hunger").
func get_need_name(need: String) -> String:
	return String(get_need_definition(need).get("name", need.capitalize()))


## Short word for bubbles ("Food").
func get_need_icon_text(need: String) -> String:
	return String(get_need_definition(need).get("icon_text", get_need_name(need)))


## Phrase for what the member is after ("something to eat").
func get_need_want_text(need: String) -> String:
	return String(get_need_definition(need).get("want_text", get_need_name(need).to_lower()))


## Bar / bubble colour of [param need].
func get_need_colour(need: String) -> Color:
	return Color.from_string(String(get_need_definition(need).get("colour", "")), Color.GRAY)


## A complete needs dictionary: every need from [param start_values]
## (clamped), missing ones at [param default_value].
func make_needs(start_values: Dictionary, default_value: float) -> Dictionary:
	var needs: Dictionary = {}
	for need: String in get_need_ids():
		needs[need] = clampf(float(start_values.get(need, default_value)), MIN_VALUE, MAX_VALUE)
	return needs


# --- Changing needs ----------------------------------------------------------------

## Lowers every need for [param seconds] of open-city time. A member's
## trait can make a need drop faster or slower: [param multipliers] maps
## need id -> factor (missing = 1.0).
func decay(needs: Dictionary, seconds: float, multipliers: Dictionary = {}) -> void:
	for definition: Dictionary in _needs:
		var need: String = String(definition.get("id", ""))
		var rate: float = float(definition.get("decay_per_minute", 0.0)) * float(multipliers.get(need, 1.0))
		needs[need] = clampf(float(needs.get(need, MAX_VALUE)) - rate * seconds / SECONDS_PER_MINUTE, MIN_VALUE, MAX_VALUE)


## Adds [param amounts] (need id -> points) to [param needs], clamped to
## 0..100. Unknown need ids are ignored.
func restore(needs: Dictionary, amounts: Dictionary) -> void:
	for key: Variant in amounts:
		var need: String = String(key)
		if not _needs_by_id.has(need):
			continue
		needs[need] = clampf(float(needs.get(need, MIN_VALUE)) + float(amounts[key]), MIN_VALUE, MAX_VALUE)


# --- Decisions ---------------------------------------------------------------------

## Needs below the seek threshold, most urgent (lowest) first. A member
## tries them in this order and goes to the first one a building can fix.
func needs_to_seek(needs: Dictionary) -> Array[String]:
	var low: Array[String] = []
	for need: String in get_need_ids():
		if float(needs.get(need, MAX_VALUE)) < seek_threshold:
			low.append(need)
	low.sort_custom(func(a: String, b: String) -> bool:
		return float(needs[a]) < float(needs[b]))
	return low


## The member's lowest need id ("" if [param needs] is empty).
func lowest_need(needs: Dictionary) -> String:
	var lowest: String = ""
	for need: String in get_need_ids():
		if needs.has(need) and (lowest.is_empty() or float(needs[need]) < float(needs[lowest])):
			lowest = need
	return lowest


## Points restored during [param seconds] of a visit to a building whose
## buildings.json "serves" is [param serves]: one standard visit restores
## the full serves amount, spread evenly over its length.
func visit_restore(serves: Dictionary, seconds: float) -> Dictionary:
	var amounts: Dictionary = {}
	for need: Variant in serves:
		amounts[String(need)] = float(serves[need]) * seconds / _standard_visit_seconds
	return amounts


## True when a visit that has lasted [param elapsed_seconds] should end.
## [param target_need] is the need the member came for ("" for a visit the
## player asked for): reaching [member satisfied_value] ends the visit
## once the minimum time is up. Without a target, a standard visit is made.
func is_visit_over(elapsed_seconds: float, needs: Dictionary, target_need: String) -> bool:
	if elapsed_seconds >= _max_visit_seconds:
		return true
	if elapsed_seconds < _min_visit_seconds:
		return false
	if target_need.is_empty():
		return elapsed_seconds >= _standard_visit_seconds
	return float(needs.get(target_need, MAX_VALUE)) >= satisfied_value


# --- Mood and happiness ------------------------------------------------------------

## Average of one member's needs (0..100).
func member_score(needs: Dictionary) -> float:
	if needs.is_empty():
		return MIN_VALUE
	var total: float = 0.0
	for need: Variant in needs:
		total += float(needs[need])
	return total / float(needs.size())


## Mood label ("Joyful", "Content"...) for one member's needs.
func member_mood(needs: Dictionary) -> String:
	return mood_for_score(member_score(needs))


## Mood label for a 0..100 score (also used for the family as a whole).
func mood_for_score(score: float) -> String:
	for mood: Dictionary in _moods:
		if score >= float(mood.get("min", 0)):
			return String(mood.get("name", DEFAULT_MOOD_NAME))
	return DEFAULT_MOOD_NAME


## Family happiness: the average of every member's need average (0..100,
## 0 for an empty family). [param needs_list] holds each member's needs.
func family_happiness(needs_list: Array) -> float:
	if needs_list.is_empty():
		return MIN_VALUE
	var total: float = 0.0
	for needs: Variant in needs_list:
		total += member_score(needs)
	return total / float(needs_list.size())


# --- Progression -------------------------------------------------------------------

## Advances the happy-xp clock by [param seconds] of open-city time and
## returns the xp earned (0 most frames). Time only counts while
## [param happiness] is at least the data's happy_threshold; it is kept
## (not reset) while the family is less happy.
func tick_happy_xp(seconds: float, happiness: float) -> int:
	if happiness < float(_progression.get("happy_threshold", MAX_VALUE + 1.0)):
		return 0
	var interval: float = float(_progression.get("happy_interval_seconds", 0.0))
	if interval <= 0.0:
		return 0
	_happy_seconds += seconds
	var intervals: int = floori(_happy_seconds / interval)
	_happy_seconds -= intervals * interval
	return intervals * int(_progression.get("happy_xp", 0))


## True if lifting a need to [param value] at a building earns the
## satisfy bonus: the need must have been below the seek threshold when the
## member set off ([param was_low]), now be at least [member satisfied_value],
## and the last bonus for this member and need ([param last_bonus_time],
## unix seconds, 0 = never) must be at least the cooldown before [param now].
func is_satisfy_bonus_due(was_low: bool, value: float, last_bonus_time: float, now: float) -> bool:
	if not was_low or value < satisfied_value:
		return false
	var cooldown: float = float(_progression.get("satisfy_bonus_cooldown_seconds", 0.0))
	return last_bonus_time <= 0.0 or now - last_bonus_time >= cooldown


## Xp granted by one satisfy bonus (before the daily cap).
func get_satisfy_bonus_xp() -> int:
	return int(_progression.get("satisfy_bonus_xp", 0))


## How much of [param amount] may still be granted today, given
## [param earned_today] family xp so far (never negative).
func cap_to_daily_allowance(amount: int, earned_today: int) -> int:
	var cap: int = int(_progression.get("daily_xp_cap", 0))
	return clampi(amount, 0, maxi(0, cap - earned_today))


# --- Care actions ------------------------------------------------------------------

## Care actions from data (id, name, cost, restores), in display order.
func get_care_actions() -> Array[Dictionary]:
	return _care_actions


## The care action with [param action_id] ({} if unknown).
func get_care_action(action_id: String) -> Dictionary:
	for action: Dictionary in _care_actions:
		if String(action.get("id", "")) == action_id:
			return action
	return {}
