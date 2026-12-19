## Smoke tests for the first-time guide (ui/onboarding/onboarding_controller.gd,
## autoload "Onboarding"): steps advance only on their own events, pay once,
## and a finished or skipped guide never comes back after a reload.
extends TestCase


func test_new_game_starts_at_welcome_and_ignores_other_events() -> void:
	assert_true(Onboarding.is_active(), "guide runs in a new game")
	assert_eq(Onboarding.get_current_step().get("id"), "welcome")
	# The welcome waits for its button; a road placed meanwhile is ignored.
	EventBus.building_placed.emit("road", Vector2i.ZERO)
	assert_eq(Onboarding.get_current_step().get("id"), "welcome")


func test_steps_advance_on_their_events_and_pay_once() -> void:
	Onboarding.press_step_button()
	assert_eq(Onboarding.get_current_step().get("id"), "road")
	var coins: int = GameState.get_resource("coins")
	EventBus.building_placed.emit("cafe", Vector2i.ZERO)
	assert_eq(Onboarding.get_current_step().get("id"), "road", "a café does not finish the road step")
	EventBus.building_placed.emit("road", Vector2i.ZERO)
	assert_eq(Onboarding.get_current_step().get("id"), "cafe")
	assert_true(GameState.get_resource("coins") > coins, "road step pays its reward")
	var paid: int = GameState.get_resource("coins")
	EventBus.building_placed.emit("road", Vector2i.ONE)
	assert_eq(GameState.get_resource("coins"), paid, "a second road pays nothing more")


func test_cafe_step_is_skipped_when_already_built() -> void:
	Onboarding.press_step_button()
	GameState.add_building("cafe", Vector2i(3, 3))
	EventBus.building_placed.emit("road", Vector2i.ZERO)
	assert_eq(Onboarding.get_current_step().get("id"), "play", "café already stands")


func test_skip_persists_through_save_and_load() -> void:
	Onboarding.skip()
	assert_true(Onboarding.is_over())
	GameState.load_from_save_dict(GameState.to_save_dict())
	assert_true(Onboarding.is_over(), "skipped guide stays gone")


func test_old_save_without_section_counts_as_finished() -> void:
	var data: Dictionary = GameState.to_save_dict()
	data["city_xp"] = 120
	data["systems"] = {}
	GameState.load_from_save_dict(data)
	assert_true(Onboarding.is_over(), "veteran players get no tour")
