## Playtest cheats that gameplay rules consult (static, node-free).
##
## This is the ONE place gameplay code asks "is a debug cheat bending this
## rule?" - nobody writes [code]if debug:[/code] checks of their own:
## - [method ignores_unlock_levels]: every building and furniture item counts
##   as unlocked whatever the city level ([code]CityMap.is_unlocked[/code],
##   [code]HomeStore.is_unlocked[/code]).
## - [method ignores_costs]: [code]Economy.can_afford[/code] is always true and
##   [code]Economy.spend[/code] takes nothing, so building, furniture and care
##   actions are free (city and home affordability checks go through Economy).
##
## The flags are switched by the debug panel (DebugMode) and are always off
## when debug mode is off. They are not saved anywhere: a restart clears them.
## Tests may set them directly but must reset them afterwards.
class_name DebugCheats
extends RefCounted

## True = every building / furniture item counts as unlocked.
static var unlock_everything: bool = false

## True = costs are ignored (nothing is spent, everything is affordable).
static var free_costs: bool = false


## Query point for unlock checks (city catalogue, furniture catalogue).
static func ignores_unlock_levels() -> bool:
	return unlock_everything


## Query point for Economy's affordability and spending.
static func ignores_costs() -> bool:
	return free_costs


## Switches every cheat off (debug mode turned off, tests cleaning up).
static func reset() -> void:
	unlock_everything = false
	free_costs = false
