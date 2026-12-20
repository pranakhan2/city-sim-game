## Debug panel tab "Economy": resources, xp / level, the full-game unlock and
## the unlock / free-cost cheats ([DebugCheats]).
##
## Adding goes through Economy.grant like any reward. Removing writes the
## balance directly (GameState.apply_resource_delta), a deliberate debug
## exception to "Economy only", because Economy never takes resources away
## except to pay for something.
class_name DebugEconomySection
extends RefCounted

const TITLE: String = "Economy"
const ORDER: int = 30

## Amounts on the resource and xp buttons.
const SMALL_AMOUNT: int = 100
const LARGE_AMOUNT: int = 1000
const SMALL_XP: int = 50
const LARGE_XP: int = 250

const BALANCE_TEXT: String = "%s: %s"
const ZERO_TEXT: String = "Zero"
const XP_HEADING: String = "City level and xp"
const LEVEL_INFO: String = "Level %d  -  %d xp  (%d to next)"
const LEVEL_SLIDER: String = "Set city level"
const ADD_XP_TEXT: String = "+%d xp"
const FULL_GAME_TEXT: String = "Full game unlocked (stands in for the purchase)"
const UNLOCK_ALL_TEXT: String = "Unlock all buildings and furniture"
const FREE_TEXT: String = "Free building (costs ignored: build, furniture, care)"


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)
	DebugMode.register_toggle(TITLE, FULL_GAME_TEXT, func() -> bool: return GameState.full_game_unlocked,
		GameState.set_full_game_unlocked)
	DebugMode.register_toggle(TITLE, UNLOCK_ALL_TEXT, DebugCheats.ignores_unlock_levels,
		func(on: bool) -> void: DebugCheats.unlock_everything = on)
	DebugMode.register_toggle(TITLE, FREE_TEXT, DebugCheats.ignores_costs,
		func(on: bool) -> void: DebugCheats.free_costs = on)
	DebugMode.register_slider(TITLE, LEVEL_SLIDER, 1.0, float(GameData.get_max_level()), 1.0,
		func() -> float: return float(GameState.city_level), func(level: float) -> void: set_city_level(roundi(level)))


## Sets the city level directly: the xp becomes that level's threshold (so
## lowering works too), and the full game is unlocked when the level is
## above the free cap. Every system reloads as after a load.
static func set_city_level(level: int) -> void:
	var thresholds: Array[int] = GameData.get_level_thresholds()
	level = clampi(level, 1, thresholds.size())
	if level == GameState.city_level:
		return
	var state: Dictionary = GameState.to_save_dict()
	state["city_xp"] = thresholds[level - 1]
	if level > GameData.get_free_level_cap():
		state["full_game_unlocked"] = true
	GameState.load_from_save_dict(state)


## Takes [param amount] of [param resource_id] away (never below zero).
static func remove_resource(resource_id: String, amount: int) -> void:
	GameState.apply_resource_delta({resource_id: -amount})


static func _build(container: VBoxContainer) -> void:
	for definition: Dictionary in GameData.get_resource_definitions():
		var resource_id: String = String(definition.get("id", ""))
		var resource_name: String = String(definition.get("name", resource_id))
		DebugPanel.add_live_label(container, func() -> String:
			return BALANCE_TEXT % [resource_name, Hud.format_amount(GameState.get_resource(resource_id))])
		container.add_child(DebugPanel.make_button_row([
			["+%d" % SMALL_AMOUNT, Economy.grant.bind({resource_id: SMALL_AMOUNT})],
			["+%d" % LARGE_AMOUNT, Economy.grant.bind({resource_id: LARGE_AMOUNT})],
			["-%d" % SMALL_AMOUNT, remove_resource.bind(resource_id, SMALL_AMOUNT)],
			[ZERO_TEXT, func() -> void: remove_resource(resource_id, GameState.get_resource(resource_id))],
		]))
	container.add_child(DebugPanel.make_heading(XP_HEADING))
	DebugPanel.add_live_label(container, func() -> String:
		return LEVEL_INFO % [GameState.city_level, GameState.city_xp, GameState.get_xp_to_next_level()])
	container.add_child(DebugPanel.make_button_row([
		[ADD_XP_TEXT % SMALL_XP, Economy.grant.bind({GameData.XP_KEY: SMALL_XP})],
		[ADD_XP_TEXT % LARGE_XP, Economy.grant.bind({GameData.XP_KEY: LARGE_XP})],
	]))
