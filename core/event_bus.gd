## Global signal hub (autoload "EventBus").
##
## Systems never reach into each other's nodes; instead they emit and listen
## to the signals declared here. This script holds NO state - it is only a
## list of signals, so any system can be removed without breaking the others.
##
## Emitting: [code]EventBus.resources_changed.emit(GameState.resources)[/code]
## Listening: [code]EventBus.resources_changed.connect(_on_resources_changed)[/code]
extends Node


# --- Economy / progression -------------------------------------------------

## The player's resource balances changed. [param resources] is a copy of the
## full balance dictionary, e.g. [code]{"coins": 120, "materials": 4, "supplies": 0}[/code].
signal resources_changed(resources: Dictionary)

## The city reached a new level (only emitted on an actual change).
signal city_level_changed(level: int)

## City experience changed. [param xp] is the total accumulated xp;
## [param level_progress] is 0..1 progress towards the next level
## (1.0 when at the max level or capped by the free version).
signal city_xp_changed(xp: int, level_progress: float)

## A spend was refused because the player could not afford [param cost].
## UI can listen to this to show a friendly "not enough coins" message.
signal purchase_failed(cost: Dictionary)

## The one-time purchase state changed (true = full game unlocked).
signal full_game_unlock_changed(unlocked: bool)


# --- City --------------------------------------------------------------------

## A building was placed on the grid. [param cell] is its origin cell.
signal building_placed(building_id: String, cell: Vector2i)

## The building whose origin cell is [param cell] was removed.
signal building_removed(cell: Vector2i)


# --- Family ------------------------------------------------------------------

## One need of one family member changed (value is 0..100).
signal need_changed(member_id: String, need: String, value: float)

## The player opened a family member's card ([param member_id]) or the
## family panel ([param member_id] is "") to look at the family's needs.
## The onboarding guide listens for its "check on the family" step.
signal family_viewed(member_id: String)

## The home interior finished opening (emitted by the home scene).
signal home_entered

## A household resident met a neighbour for the first time (FamilyController).
## The onboarding guide's "meet a neighbour" step listens.
signal resident_met(resident_id: String, other_id: String)

## A relationship moved on to [param stage] (e.g. "friend", "married").
signal relationship_changed(resident_id: String, other_id: String, stage: String)

## Someone joined or left the household (moved in, a child, a passing, a
## newcomer, moving out). Read the household again if you show it.
signal household_changed

## A resident passed away peacefully; [param memorial] is their family
## history entry (see family/household.gd).
signal resident_passed(resident_id: String, memorial: Dictionary)


# --- Mini-games --------------------------------------------------------------

## Something (usually a city building) asks to open a mini-game.
## SceneRouter listens and switches scenes.
signal minigame_requested(minigame_id: String)

## A mini-game round ended. Economy listens and pays out [code]result.rewards[/code].
signal minigame_finished(minigame_id: String, result: MinigameResult)


# --- Save / lifecycle --------------------------------------------------------

## GameState changed in a way that should be saved. SaveManager debounces
## this into an autosave; most code never emits it directly because the
## GameState mutators already do.
signal state_changed

## A save file was loaded (or a new game started) and GameState was replaced
## wholesale. Views should rebuild themselves from GameState when this fires.
signal game_loaded

## A save was written to disk successfully.
signal game_saved
