## Smoke tests for the family needs rules (NeedsLogic, node-free): decay,
## choosing what to fix, restore clamping, happiness and the xp limits.
## Uses a small hand-written table so data tuning never breaks the tests.
extends TestCase

const TABLE: Dictionary = {
	"needs": [
		{"id": "hunger", "decay_per_minute": 6.0},
		{"id": "fun", "decay_per_minute": 3.0},
	],
	"seek_threshold": 60,
	"satisfied_value": 90,
	"visit": {"standard_seconds": 10.0, "min_seconds": 2.0, "max_seconds": 20.0},
	"moods": [{"min": 0, "name": "Low"}, {"min": 70, "name": "High"}],
	"progression": {
		"happy_threshold": 70, "happy_interval_seconds": 60.0, "happy_xp": 2,
		"satisfy_bonus_xp": 3, "satisfy_bonus_cooldown_seconds": 300.0, "daily_xp_cap": 10,
	},
}

var _logic: NeedsLogic


func before_each() -> void:
	_logic = NeedsLogic.new(TABLE)


func test_decay_uses_rate_per_minute_and_trait_multiplier() -> void:
	var needs: Dictionary = {"hunger": 80.0, "fun": 80.0}
	_logic.decay(needs, 30.0, {"fun": 2.0})
	assert_eq(needs["hunger"], 77.0, "hunger loses 6/min for half a minute")
	assert_eq(needs["fun"], 77.0, "fun loses 3/min doubled")


func test_decay_never_goes_below_zero() -> void:
	var needs: Dictionary = {"hunger": 1.0, "fun": 50.0}
	_logic.decay(needs, 600.0)
	assert_eq(needs["hunger"], 0.0, "clamped at 0")


func test_needs_to_seek_lists_only_low_needs_lowest_first() -> void:
	assert_eq(_logic.needs_to_seek({"hunger": 70.0, "fun": 65.0}), [], "nothing below 60")
	var low: Array[String] = _logic.needs_to_seek({"hunger": 40.0, "fun": 20.0})
	assert_eq(low, ["fun", "hunger"] as Array[String], "most urgent first")
	assert_eq(_logic.lowest_need({"hunger": 40.0, "fun": 55.0}), "hunger", "lowest need")


func test_restore_is_clamped_and_ignores_unknown_needs() -> void:
	var needs: Dictionary = {"hunger": 95.0, "fun": 10.0}
	_logic.restore(needs, {"hunger": 40, "fun": 5, "sparkle": 50})
	assert_eq(needs["hunger"], 100.0, "clamped at 100")
	assert_eq(needs["fun"], 15.0, "fun restored")
	assert_false(needs.has("sparkle"), "unknown need not added")


func test_visit_restores_serves_amount_over_a_standard_visit() -> void:
	var step: Dictionary = _logic.visit_restore({"hunger": 40}, 5.0)
	assert_eq(step["hunger"], 20.0, "half a standard visit restores half")
	assert_false(_logic.is_visit_over(1.0, {"hunger": 95.0}, "hunger"), "minimum visit time")
	assert_true(_logic.is_visit_over(3.0, {"hunger": 95.0}, "hunger"), "ends once satisfied")
	assert_false(_logic.is_visit_over(3.0, {"hunger": 70.0}, "hunger"), "keeps going while low")
	assert_true(_logic.is_visit_over(20.0, {"hunger": 70.0}, "hunger"), "maximum visit time")


func test_mood_and_family_happiness_are_averages() -> void:
	assert_eq(_logic.member_score({"hunger": 60.0, "fun": 100.0}), 80.0, "member average")
	assert_eq(_logic.member_mood({"hunger": 60.0, "fun": 100.0}), "High", "mood from average")
	assert_eq(_logic.member_mood({"hunger": 10.0, "fun": 30.0}), "Low", "low mood")
	var happiness: float = _logic.family_happiness([{"hunger": 60.0, "fun": 100.0}, {"hunger": 40.0, "fun": 40.0}])
	assert_eq(happiness, 60.0, "family average")
	assert_eq(_logic.family_happiness([]), 0.0, "empty family")


func test_happy_xp_only_while_happy_and_per_interval() -> void:
	assert_eq(_logic.tick_happy_xp(120.0, 50.0), 0, "unhappy family earns nothing")
	assert_eq(_logic.tick_happy_xp(59.0, 80.0), 0, "not a full interval yet")
	assert_eq(_logic.tick_happy_xp(1.0, 80.0), 2, "one interval done")


func test_satisfy_bonus_needs_low_start_and_cooldown() -> void:
	assert_true(_logic.is_satisfy_bonus_due(true, 92.0, 0.0, 1000.0), "first bonus")
	assert_false(_logic.is_satisfy_bonus_due(false, 92.0, 0.0, 1000.0), "need was not low")
	assert_false(_logic.is_satisfy_bonus_due(true, 80.0, 0.0, 1000.0), "not satisfied yet")
	assert_false(_logic.is_satisfy_bonus_due(true, 95.0, 900.0, 1000.0), "cooling down")
	assert_true(_logic.is_satisfy_bonus_due(true, 95.0, 600.0, 1000.0), "cooldown over")


func test_daily_cap_limits_family_xp() -> void:
	assert_eq(_logic.cap_to_daily_allowance(3, 0), 3, "under the cap")
	assert_eq(_logic.cap_to_daily_allowance(3, 9), 1, "partly over")
	assert_eq(_logic.cap_to_daily_allowance(3, 12), 0, "already over")


func test_member_round_trips_through_save_dict() -> void:
	var table: Dictionary = {"default_start_need": 50, "traits": {"foodie": {"name": "Foodie", "decay_multipliers": {"hunger": 1.5}}}}
	var member: FamilyMember = FamilyMember.from_dict({"id": "x", "name": "Xan", "trait": "foodie", "start_needs": {"hunger": 30}}, _logic, table)
	assert_eq(member.needs, {"hunger": 30.0, "fun": 50.0}, "missing needs use the default")
	assert_eq(member.decay_multipliers, {"hunger": 1.5}, "trait looked up")
	member.needs["fun"] = 12.5
	var copy: FamilyMember = FamilyMember.from_dict(JSON.parse_string(JSON.stringify(member.to_dict())), _logic, table)
	assert_eq(copy.needs["fun"], 12.5, "needs survive JSON")
	assert_eq(copy.display_name, "Xan", "name survives")
