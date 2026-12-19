## One family member's data: who they are and how their needs stand.
##
## Node-free. The saved form ([method to_dict]) goes into
## [code]GameState.family[/code]; personality details (trait name,
## description, decay multipliers) are looked up from data/family.json on
## load rather than saved, so tuning a trait affects existing saves.
##
## Saved shape (JSON-friendly):
## [codeblock]
## {"id": "ada", "name": "Ada", "colour": "#d9534f", "hair_colour": "#5a3522",
##  "scale": 1.0, "trait": "foodie",
##  "needs": {"hunger": 62.0, ...},
##  "bonus_times": {"hunger": 1766140000.0}}   # unix time of last satisfy bonus
## [/codeblock]
class_name FamilyMember
extends RefCounted

## Data table name (data/family.json).
const FAMILY_TABLE: String = "family"

## Used when a value is missing from data or the save.
const DEFAULT_COLOUR: Color = Color(0.6, 0.6, 0.65)
const DEFAULT_HAIR_COLOUR: Color = Color(0.3, 0.2, 0.15)
const DEFAULT_SCALE: float = 1.0
const DEFAULT_START_NEED: float = 75.0

## Unique, saved id ("ada").
var id: String = ""

## First name shown in the UI.
var display_name: String = ""

## Body and hair colours of the character.
var colour: Color = DEFAULT_COLOUR
var hair_colour: Color = DEFAULT_HAIR_COLOUR

## Character size (1.0 = adult).
var scale: float = DEFAULT_SCALE

## Trait id plus its looked-up name, description and decay multipliers.
var trait_id: String = ""
var trait_name: String = ""
var trait_description: String = ""
var decay_multipliers: Dictionary = {}

## Need id -> 0..100.
var needs: Dictionary = {}

## Need id -> unix time of the last satisfy-xp bonus (anti-farming cooldown).
var bonus_times: Dictionary = {}


## A member from a saved (or data) dictionary. [param logic] fills in any
## needs the dictionary lacks; [param family_table] supplies trait details.
static func from_dict(data: Dictionary, logic: NeedsLogic, family_table: Dictionary) -> FamilyMember:
	var member: FamilyMember = FamilyMember.new()
	member.id = String(data.get("id", ""))
	member.display_name = String(data.get("name", member.id.capitalize()))
	member.colour = Color.from_string(String(data.get("colour", "")), DEFAULT_COLOUR)
	member.hair_colour = Color.from_string(String(data.get("hair_colour", "")), DEFAULT_HAIR_COLOUR)
	member.scale = float(data.get("scale", DEFAULT_SCALE))
	member.trait_id = String(data.get("trait", ""))
	var default_need: float = float(family_table.get("default_start_need", DEFAULT_START_NEED))
	# Saves use "needs"; data/family.json uses "start_needs".
	var saved_needs: Dictionary = data.get("needs", data.get("start_needs", {}))
	member.needs = logic.make_needs(saved_needs, default_need)
	var saved_bonus_times: Variant = data.get("bonus_times", {})
	member.bonus_times = Dictionary(saved_bonus_times).duplicate() if saved_bonus_times is Dictionary else {}
	member._apply_trait(family_table)
	return member


## The starting family from data/family.json [param family_table].
static func create_starting_family(logic: NeedsLogic, family_table: Dictionary) -> Array[FamilyMember]:
	var members: Array[FamilyMember] = []
	for entry: Variant in family_table.get("members", []):
		if entry is Dictionary:
			members.append(from_dict(entry, logic, family_table))
	return members


## JSON-friendly form saved in GameState.family.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"colour": colour.to_html(false),
		"hair_colour": hair_colour.to_html(false),
		"scale": scale,
		"trait": trait_id,
		"needs": needs.duplicate(),
		"bonus_times": bonus_times.duplicate(),
	}


func _apply_trait(family_table: Dictionary) -> void:
	var traits: Dictionary = family_table.get("traits", {})
	var definition: Dictionary = traits.get(trait_id, {})
	trait_name = String(definition.get("name", trait_id.capitalize()))
	trait_description = String(definition.get("description", ""))
	decay_multipliers = definition.get("decay_multipliers", {})
