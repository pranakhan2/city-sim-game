## One-line summary of the saved game for the main menu's Continue button,
## e.g. "Okafor household · Level 3 · 82% happy" (static helper).
##
## Reads only GameState (already loaded from the save by SaveManager at
## startup) and the data tables; it never changes anything. Happiness uses
## the same rule as the city ([method NeedsLogic.family_happiness]); it is
## left out while the family has not moved in yet (a brand-new save whose
## city was never opened).
class_name SaveSummary
extends RefCounted

## Pieces of the summary and the separator between them.
const FAMILY_TEXT: String = "%s household"
const LEVEL_TEXT: String = "Level %d"
const HAPPINESS_TEXT: String = "%d%% happy"
const SEPARATOR: String = "  ·  "


## The summary line for the current GameState.
static func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	var surname: String = String(GameState.get_system_data(Household.SYSTEM_KEY).get("surname", "")) if not GameState.family.is_empty() else ""
	if not surname.is_empty():
		parts.append(FAMILY_TEXT % surname)
	parts.append(LEVEL_TEXT % GameState.city_level)
	var happiness: float = get_family_happiness()
	if happiness >= 0.0:
		parts.append(HAPPINESS_TEXT % roundi(happiness))
	return SEPARATOR.join(parts)


## The saved family's happiness 0..100, or -1 if no family is saved yet.
static func get_family_happiness() -> float:
	if GameState.family.is_empty():
		return -1.0
	var needs_list: Array = []
	for member: Dictionary in GameState.family:
		needs_list.append(member.get("needs", {}))
	var logic: NeedsLogic = NeedsLogic.new(GameData.get_table(NeedsLogic.NEEDS_TABLE))
	return logic.family_happiness(needs_list)
