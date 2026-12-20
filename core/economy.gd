## Spending, granting and mini-game payouts (autoload "Economy").
##
## Costs and rewards are dictionaries keyed by resource id, e.g.
## [code]{"coins": 100, "materials": 5}[/code]. Rewards may also contain the
## special key [code]"xp"[/code], which is routed to city experience.
##
## Economy listens to [signal EventBus.minigame_finished] and pays out the
## rewards stored on the [MinigameResult], so mini-games never touch GameState.
extends Node


func _ready() -> void:
	EventBus.minigame_finished.connect(_on_minigame_finished)


## True if the player holds at least [param cost] of every resource listed.
## Non-positive amounts and the "xp" key are ignored. Always true while the
## debug "free costs" cheat is on ([method DebugCheats.ignores_costs]).
func can_afford(cost: Dictionary) -> bool:
	if DebugCheats.ignores_costs():
		return true
	for key: Variant in cost:
		var resource_id: String = String(key)
		if resource_id == GameData.XP_KEY:
			continue
		if GameState.get_resource(resource_id) < int(cost[key]):
			return false
	return true


## Deducts [param cost] if affordable and returns true. Otherwise changes
## nothing, emits [signal EventBus.purchase_failed] and returns false.
## With the debug "free costs" cheat on it succeeds without taking anything.
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		EventBus.purchase_failed.emit(cost.duplicate())
		return false
	if DebugCheats.ignores_costs():
		return true
	var delta: Dictionary = {}
	for key: Variant in cost:
		if String(key) != GameData.XP_KEY:
			delta[String(key)] = -absi(int(cost[key]))
	GameState.apply_resource_delta(delta)
	return true


## Adds [param reward] to the player's balances; an "xp" entry adds city xp.
## Negative amounts are ignored (use [method spend] to take resources away).
func grant(reward: Dictionary) -> void:
	var delta: Dictionary = {}
	for key: Variant in reward:
		var amount: int = int(reward[key])
		if amount <= 0:
			continue
		if String(key) == GameData.XP_KEY:
			GameState.add_xp(amount)
		else:
			delta[String(key)] = amount
	if not delta.is_empty():
		GameState.apply_resource_delta(delta)


## The reward a round with [param stars] (1..3) earns under [param profile_id]
## (see data/rewards.json). Pure lookup - grants nothing.
func calculate_reward(profile_id: String, stars: int) -> Dictionary:
	return GameData.get_reward_for_stars(profile_id, stars)


## The reward a finished round of [param minigame_id] earns, using the
## profile that mini-game is registered with (or the default profile).
func calculate_minigame_reward(minigame_id: String, stars: int) -> Dictionary:
	return calculate_reward(GameData.get_minigame_reward_profile(minigame_id), stars)


func _on_minigame_finished(_minigame_id: String, result: MinigameResult) -> void:
	grant(result.rewards)
