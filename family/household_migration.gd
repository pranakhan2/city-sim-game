## Converts saves from before residents existed (save version 1: the fixed
## three-member starting family) into the household model (node-free,
## smoke-tested in tests/test_residents.gd).
##
## Version 1 family entries looked like
## [code]{"id": "ada", "name": "Ada", "colour", "hair_colour", "scale", "trait", "needs", "bonus_times"}[/code]
## with no "household" section. Each becomes a [Resident]: identity from
## data/family.json "legacy" (gender, attraction) - or a random gender and
## an open attraction for ids it doesn't know - a child if their scale was
## small, otherwise an adult part-way through adulthood. Needs, colours,
## traits and xp-bonus times are kept exactly. The legacy couples and
## parent links become relationships (the old family's two grown-ups are
## married, their youngster is their child) and the household keeps its
## old surname. Called by SaveManager's migration and, defensively, by
## [method Household.from_save] (e.g. for imported old JSON).
class_name HouseholdMigration
extends RefCounted

## How far into adulthood converted grown-ups are.
const LEGACY_ADULT_PROGRESS: float = 0.15
## How far into childhood converted children are.
const LEGACY_CHILD_PROGRESS: float = 0.4

## Stage ids given to converted members.
const ADULT_STAGE: String = "adult"
const CHILD_STAGE: String = "child"

## Gender and attraction for unknown legacy ids (no assumptions made).
const UNKNOWN_GENDER: String = "non_binary"
const OPEN_ATTRACTION: Array[String] = ["woman", "man", "non_binary"]


## True if [param family] / [param section] are in the version 1 shape:
## members without a life stage and no household section.
static func is_legacy(family: Array, section: Dictionary) -> bool:
	if not section.is_empty() or family.is_empty():
		return false
	for entry: Variant in family:
		if entry is Dictionary and not (entry as Dictionary).has("stage"):
			return true
	return false


## Converts a whole version 1 GameState dictionary in place-ish (returns
## the upgraded copy): family entries become residents and the
## "household" system section is added.
static func migrate_state(state: Dictionary, family_table: Dictionary) -> Dictionary:
	var upgraded: Dictionary = state.duplicate(true)
	var family: Array = upgraded.get("family", [])
	var systems: Dictionary = upgraded.get("systems", {}) if upgraded.get("systems") is Dictionary else {}
	if not is_legacy(family, Dictionary(systems.get(Household.SYSTEM_KEY, {}))):
		return upgraded
	var converted: Dictionary = convert_legacy(family, family_table)
	upgraded["family"] = converted["family"]
	systems[Household.SYSTEM_KEY] = converted["household"]
	upgraded["systems"] = systems
	return upgraded


## [code]{"family": [resident dicts], "household": section dict}[/code]
## for version 1 [param family] entries.
static func convert_legacy(family: Array, family_table: Dictionary) -> Dictionary:
	var legacy: Dictionary = family_table.get("legacy", {})
	var known: Dictionary = legacy.get("members", {})
	var child_below: float = float(legacy.get("child_scale_below", 0.9))
	var parents: Dictionary = legacy.get("parents", {})
	var surname: String = String(legacy.get("surname", ""))
	var residents: Array[Dictionary] = []
	var ids: Array[String] = []
	for entry: Variant in family:
		if not (entry is Dictionary):
			continue
		var old: Dictionary = entry
		var old_id: String = String(old.get("id", ""))
		var identity: Dictionary = known.get(old_id, {})
		var is_child: bool = float(old.get("scale", 1.0)) < child_below
		var resident: Dictionary = {
			"id": old_id,
			"name": String(old.get("name", old_id.capitalize())),
			"surname": surname,
			"gender": String(identity.get("gender", UNKNOWN_GENDER)),
			"attraction": identity.get("attraction", OPEN_ATTRACTION.duplicate()),
			"colour": old.get("colour", ""),
			"hair_colour": old.get("hair_colour", ""),
			"trait": old.get("trait", ""),
			"stage": CHILD_STAGE if is_child else ADULT_STAGE,
			"stage_progress": LEGACY_CHILD_PROGRESS if is_child else LEGACY_ADULT_PROGRESS,
			"needs": Dictionary(old.get("needs", {})).duplicate(),
			"bonus_times": Dictionary(old.get("bonus_times", {})).duplicate() if old.get("bonus_times") is Dictionary else {},
			"parents": Array(parents.get(old_id, [])).duplicate(),
			"generation": 2 if parents.has(old_id) else 1,
			"origin": Resident.ORIGIN_LEGACY,
		}
		residents.append(resident)
		ids.append(old_id)
	var relationships: Dictionary = {}
	for couple: Variant in legacy.get("couples", []):
		if couple is Array and (couple as Array).size() >= 3 and ids.has(String(couple[0])) and ids.has(String(couple[1])):
			relationships[Household.relationship_key(String(couple[0]), String(couple[1]))] = {
				"stage": String(couple[2]), "points": 0.0, "met_at": 0.0}
	# Parent links only make sense when the parents are still in the save.
	for resident: Dictionary in residents:
		var kept: Array = []
		for parent_id: Variant in resident["parents"]:
			if ids.has(String(parent_id)):
				kept.append(String(parent_id))
		resident["parents"] = kept
		if kept.is_empty():
			resident["generation"] = 1
	return {
		"family": residents,
		"household": {
			"surname": surname,
			"next_id": 1,
			"play_seconds": 0.0,
			"neighbours": [],
			"relationships": relationships,
			"history": [],
			"cooldowns": {},
		},
	}
