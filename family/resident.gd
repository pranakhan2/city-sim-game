## One resident: a person in town - a household member or a neighbour.
##
## Node-free data with [method from_dict] / [method to_dict]. Who they are
## (name, gender and pronouns, whom they are attracted to, personality,
## look), where they are in life (stage and progress through it) and how
## they feel (needs). Personality details and pronoun words are looked up
## from data/family.json on load rather than saved, so tuning affects
## existing saves.
##
## Text about a resident goes through [method fill_text] so pronouns and
## verbs always agree ("{name} is happy" / "{they} {are} happy" ->
## "Jo is happy", "they are happy").
##
## Saved shape (JSON-friendly):
## [codeblock]
## {"id": "r3", "name": "Maya", "surname": "Okafor", "gender": "woman",
##  "attraction": ["man", "woman"], "trait": "foodie",
##  "colour": "#d9534f", "hair_colour": "#5a3522",
##  "stage": "adult", "stage_progress": 0.12,
##  "needs": {"hunger": 62.0, ...}, "bonus_times": {"hunger": 1766140000.0},
##  "parents": ["r1", "r2"], "generation": 2, "origin": "adopted"}
## [/codeblock]
class_name Resident
extends RefCounted

## Data table name (data/family.json).
const FAMILY_TABLE: String = "family"

## How a resident came into the household (or "neighbour").
const ORIGIN_NEWCOMER: String = "newcomer"
const ORIGIN_NEIGHBOUR: String = "neighbour"
const ORIGIN_MOVED_IN: String = "moved_in"
const ORIGIN_ADOPTED: String = "adopted"
const ORIGIN_BORN: String = "born"
const ORIGIN_LEGACY: String = "legacy"

## Used when a value is missing from data or the save.
const DEFAULT_COLOUR: Color = Color(0.6, 0.6, 0.65)
const DEFAULT_HAIR_COLOUR: Color = Color(0.3, 0.2, 0.15)
const DEFAULT_START_NEED: float = 75.0
const DEFAULT_STAGE: String = "adult"
## Gender drawn with short hair.
const SHORT_HAIR_GENDER: String = "man"
const FALLBACK_PRONOUNS: Dictionary = {"they": "they", "them": "them", "their": "their", "theirs": "theirs", "themself": "themself", "plural": true}

## Unique, saved id ("r3").
var id: String = ""
## First name shown in the UI.
var first_name: String = ""
## Family name (a partner who moves in keeps theirs).
var surname: String = ""
## Gender id from data/family.json "genders" ("woman", "man", "non_binary").
var gender: String = ""
## Gender ids this person is attracted to.
var attraction: Array[String] = []

## Body and hair colours of the character (hair before any elder greying).
var colour: Color = DEFAULT_COLOUR
var hair_colour: Color = DEFAULT_HAIR_COLOUR

## Trait id plus its looked-up name, description and decay multipliers.
var trait_id: String = ""
var trait_name: String = ""
var trait_description: String = ""
var decay_multipliers: Dictionary = {}

## Life stage id ("child", "teen", "adult", "elder") and 0..1 through it.
var stage: String = DEFAULT_STAGE
var stage_progress: float = 0.0

## Need id -> 0..100.
var needs: Dictionary = {}
## Need id -> unix time of the last satisfy-xp bonus (anti-farming cooldown).
var bonus_times: Dictionary = {}

## Ids of their parents (household history keeps them after a passing).
var parent_ids: Array[String] = []
## 1 = the first resident(s) of the town; children are their parent's + 1.
var generation: int = 1
## How they joined (ORIGIN_*).
var origin: String = ORIGIN_NEWCOMER

## Pronoun words looked up from the gender ("they", "them", ... "plural").
var pronouns: Dictionary = FALLBACK_PRONOUNS

## Kept for code that names people by one word (cards, bubbles).
var display_name: String:
	get:
		return first_name


## A resident from a saved (or generated) dictionary. [param logic] fills
## in any needs the dictionary lacks; [param family_table] is data/family.json.
static func from_dict(data: Dictionary, logic: NeedsLogic, family_table: Dictionary) -> Resident:
	var resident: Resident = Resident.new()
	resident.id = String(data.get("id", ""))
	resident.first_name = String(data.get("name", resident.id.capitalize()))
	resident.surname = String(data.get("surname", ""))
	resident.gender = String(data.get("gender", ""))
	resident.attraction = _string_array(data.get("attraction", []))
	resident.colour = Color.from_string(String(data.get("colour", "")), DEFAULT_COLOUR)
	resident.hair_colour = Color.from_string(String(data.get("hair_colour", "")), DEFAULT_HAIR_COLOUR)
	resident.trait_id = String(data.get("trait", ""))
	resident.stage = String(data.get("stage", DEFAULT_STAGE))
	resident.stage_progress = clampf(float(data.get("stage_progress", 0.0)), 0.0, 1.0)
	resident.needs = logic.make_needs(data.get("needs", {}), DEFAULT_START_NEED) if logic != null else Dictionary(data.get("needs", {})).duplicate()
	var saved_bonus_times: Variant = data.get("bonus_times", {})
	resident.bonus_times = Dictionary(saved_bonus_times).duplicate() if saved_bonus_times is Dictionary else {}
	resident.parent_ids = _string_array(data.get("parents", []))
	resident.generation = maxi(1, int(data.get("generation", 1)))
	resident.origin = String(data.get("origin", ORIGIN_NEWCOMER))
	resident.apply_lookups(family_table)
	return resident


## JSON-friendly form saved in GameState.family / the household section.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": first_name,
		"surname": surname,
		"gender": gender,
		"attraction": attraction.duplicate(),
		"colour": colour.to_html(false),
		"hair_colour": hair_colour.to_html(false),
		"trait": trait_id,
		"stage": stage,
		"stage_progress": stage_progress,
		"needs": needs.duplicate(),
		"bonus_times": bonus_times.duplicate(),
		"parents": parent_ids.duplicate(),
		"generation": generation,
		"origin": origin,
	}


## Re-reads trait details and pronoun words from [param family_table].
func apply_lookups(family_table: Dictionary) -> void:
	var traits: Dictionary = family_table.get("traits", {})
	var definition: Dictionary = traits.get(trait_id, {})
	trait_name = String(definition.get("name", trait_id.capitalize()))
	trait_description = String(definition.get("description", ""))
	decay_multipliers = definition.get("decay_multipliers", {})
	pronouns = FALLBACK_PRONOUNS
	for entry: Variant in family_table.get("genders", []):
		if entry is Dictionary and String(entry.get("id", "")) == gender:
			pronouns = entry.get("pronouns", FALLBACK_PRONOUNS)


# --- Identity helpers ----------------------------------------------------------------

## "Maya Okafor".
func get_full_name() -> String:
	return first_name if surname.is_empty() else "%s %s" % [first_name, surname]


## True if this resident wears their hair long (portraits and models).
func has_long_hair() -> bool:
	return gender != SHORT_HAIR_GENDER


## "she/her", "he/him", "they/them".
func get_pronoun_label() -> String:
	return "%s/%s" % [pronoun("they"), pronoun("them")]


## One pronoun word ("they", "them", "their", "theirs", "themself").
func pronoun(key: String) -> String:
	return String(pronouns.get(key, FALLBACK_PRONOUNS.get(key, "")))


## True when "they" takes plural verbs ("they are").
func uses_plural_verbs() -> bool:
	return bool(pronouns.get("plural", false))


## True if attracted to people of [param other_gender].
func is_attracted_to(other_gender: String) -> bool:
	return attraction.has(other_gender)


## Format fields for text about this person, keys prefixed by [param prefix]
## (e.g. "other_"): name, full_name, they, them, their, theirs, themself,
## They, Their (capitalised), is/are, has/have, s (verb ending: "loves" /
## "love"). Use with [method String.format].
func text_fields(prefix: String = "") -> Dictionary:
	var plural: bool = uses_plural_verbs()
	return {
		prefix + "name": first_name,
		prefix + "full_name": get_full_name(),
		prefix + "they": pronoun("they"),
		prefix + "them": pronoun("them"),
		prefix + "their": pronoun("their"),
		prefix + "theirs": pronoun("theirs"),
		prefix + "themself": pronoun("themself"),
		prefix + "They": pronoun("they").capitalize(),
		prefix + "Their": pronoun("their").capitalize(),
		prefix + "is": "are" if plural else "is",
		prefix + "has": "have" if plural else "has",
		prefix + "s": "" if plural else "s",
	}


## [param text] with this person's fields filled in, plus [param other]'s
## as "{other_...}" when given, plus any [param extra] fields.
func fill_text(text: String, other: Resident = null, extra: Dictionary = {}) -> String:
	var fields: Dictionary = text_fields()
	if other != null:
		fields.merge(other.text_fields("other_"))
	fields.merge(extra)
	return text.format(fields)


static func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			result.append(String(item))
	return result
