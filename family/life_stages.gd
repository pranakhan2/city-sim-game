## Life stages and ageing (node-free): child -> teen -> adult -> elder,
## then a gentle passing.
##
## Built from data/family.json "life_stages". Each stage lasts a number of
## minutes of play; [method advance] moves a resident through it. Ageing
## only happens while something calls [method advance] - the city (and,
## without passings, the home) - so nobody ages while the game is closed
## or during a mini-game. Also turns stage progress into a friendly age in
## years for the UI and picks each stage's look (size, elder grey hair).
class_name LifeStages
extends RefCounted

## What [method advance] reports.
const EVENT_NONE: String = ""
const EVENT_GREW_UP: String = "grew_up"
const EVENT_PASSED: String = "passed"

## Seconds per minute (stage lengths in data are minutes).
const SECONDS_PER_MINUTE: float = 60.0

## Fallbacks when data lacks a value.
const DEFAULT_MINUTES: float = 60.0
const DEFAULT_ADULT_STAGE: String = "adult"

var _stages: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _adult_stages: Array[String] = []
var _elder_hair: Color = Color(0.85, 0.85, 0.87)
var _elder_hair_blend: float = 0.8


## [param family_table] is data/family.json.
func _init(family_table: Dictionary) -> void:
	for entry: Variant in family_table.get("life_stages", []):
		if entry is Dictionary:
			_stages.append(entry)
			_by_id[String(entry.get("id", ""))] = entry
	for stage_id: Variant in family_table.get("adult_stages", [DEFAULT_ADULT_STAGE]):
		_adult_stages.append(String(stage_id))
	var appearance: Dictionary = family_table.get("appearance", {})
	_elder_hair = Color.from_string(String(appearance.get("elder_hair_colour", "")), _elder_hair)
	_elder_hair_blend = float(appearance.get("elder_hair_blend", _elder_hair_blend))


# --- Stage definitions ---------------------------------------------------------------

## Stage ids in order.
func get_stage_ids() -> Array[String]:
	var ids: Array[String] = []
	for stage: Dictionary in _stages:
		ids.append(String(stage.get("id", "")))
	return ids


## Player-facing stage name ("Teen").
func get_stage_name(stage_id: String) -> String:
	return String(Dictionary(_by_id.get(stage_id, {})).get("name", stage_id.capitalize()))


## The stage after [param stage_id] ("" for the last one).
func get_next_stage(stage_id: String) -> String:
	var ids: Array[String] = get_stage_ids()
	var index: int = ids.find(stage_id)
	return ids[index + 1] if index >= 0 and index + 1 < ids.size() else ""


## 0-based position of [param stage_id] (-1 if unknown).
func get_stage_index(stage_id: String) -> int:
	return get_stage_ids().find(stage_id)


## The first stage counted as grown-up ("adult").
func get_first_adult_stage() -> String:
	return _adult_stages[0] if not _adult_stages.is_empty() else DEFAULT_ADULT_STAGE


## The last stage ("elder").
func get_last_stage() -> String:
	var ids: Array[String] = get_stage_ids()
	return ids.back() if not ids.is_empty() else DEFAULT_ADULT_STAGE


## True for grown-up stages (can date, marry, adopt, be the household's lead).
func is_adult_stage(stage_id: String) -> bool:
	return _adult_stages.has(stage_id)


## Seconds of play the stage lasts.
func get_stage_seconds(stage_id: String) -> float:
	return maxf(1.0, float(Dictionary(_by_id.get(stage_id, {})).get("minutes", DEFAULT_MINUTES)) * SECONDS_PER_MINUTE)


## Character size for the stage (1.0 = adult).
func get_scale(stage_id: String) -> float:
	return float(Dictionary(_by_id.get(stage_id, {})).get("scale", 1.0))


## Walking speed multiplier for the stage (elders stroll slower).
func get_walk_speed(stage_id: String) -> float:
	return float(Dictionary(_by_id.get(stage_id, {})).get("walk_speed", 1.0))


# --- Ageing --------------------------------------------------------------------------

## Ages [param resident] by [param seconds] of play. Returns EVENT_GREW_UP
## when they moved on to the next stage (progress starts again at 0),
## EVENT_PASSED when the last stage is complete (progress stays at 1; the
## caller says goodbye), otherwise EVENT_NONE. At most one event per call.
func advance(resident: Resident, seconds: float) -> String:
	if seconds <= 0.0:
		return EVENT_NONE
	resident.stage_progress += seconds / get_stage_seconds(resident.stage)
	if resident.stage_progress < 1.0:
		return EVENT_NONE
	var next: String = get_next_stage(resident.stage)
	if next.is_empty():
		resident.stage_progress = 1.0
		return EVENT_PASSED
	resident.stage = next
	resident.stage_progress = 0.0
	return EVENT_GREW_UP


## Like [method advance] but never completes the last stage (stops just
## short): used indoors, so a farewell always happens in the city with its
## proper moment.
func advance_without_passing(resident: Resident, seconds: float, ceiling: float) -> String:
	if resident.stage == get_last_stage():
		resident.stage_progress = minf(ceiling, resident.stage_progress + seconds / get_stage_seconds(resident.stage))
		return EVENT_NONE
	return advance(resident, seconds)


## Moves [param resident] straight to [param stage_id] at [param progress].
func set_stage(resident: Resident, stage_id: String, progress: float = 0.0) -> void:
	if _by_id.has(stage_id):
		resident.stage = stage_id
		resident.stage_progress = clampf(progress, 0.0, 1.0)


## Age in years for the UI, from the stage's "years" range and progress.
func get_age_years(resident: Resident) -> int:
	var years: Array = Dictionary(_by_id.get(resident.stage, {})).get("years", [0, 0])
	if years.size() < 2:
		return 0
	return roundi(lerpf(float(years[0]), float(years[1]), resident.stage_progress))


## The hair colour to draw: greys once they are an elder.
func get_display_hair(resident: Resident) -> Color:
	if resident.stage == get_last_stage() and get_stage_ids().size() > 1:
		return resident.hair_colour.lerp(_elder_hair, _elder_hair_blend)
	return resident.hair_colour
