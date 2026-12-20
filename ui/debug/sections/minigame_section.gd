## Debug panel tab "Games": launch any mini-game directly, and inside one,
## end the round with 1, 2 or 3 stars (or quit).
##
## Launching bypasses the host building and the full-game lock
## (SceneRouter.open_minigame_scene) but still returns to where you were.
## Winning calls the game's own [method MinigameBase.finish] with a score
## made from its star thresholds, so rewards, results panel, onboarding and
## level-ups all run exactly as after a real round.
class_name DebugMinigameSection
extends RefCounted

const TITLE: String = "Games"
const ORDER: int = 40

const LAUNCH_HEADING: String = "Play any mini-game (locks ignored)"
const PLAY_TEXT: String = "Play %s"
const FULL_GAME_SUFFIX: String = " (full game)"
const NOW_PLAYING: String = "Now playing: %s"
const SCORE_INFO: String = "Score: %s   Stars at: %s"
const UNKNOWN_SCORE: String = "?"
const WIN_TEXT: String = "Win %d*"
const QUIT_TEXT: String = "Lose / quit (no reward)"
const ROUND_OVER: String = "This round is already over"
const RESUME_FIRST: String = "Resume the game first (it is paused)"
const WON_TEXT: String = "Finished with score %d (%d stars)"


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)


## A score that earns exactly [param stars] (1..3) under [param thresholds]
## (minimum scores for 1, 2 and 3 stars, ascending): the threshold itself,
## or just under the next one for 1 star when the first threshold would
## already count as more.
static func score_for_stars(thresholds: Array[int], stars: int) -> int:
	stars = clampi(stars, MinigameResult.MIN_STARS, MinigameResult.MAX_STARS)
	if thresholds.is_empty():
		return 0
	var index: int = mini(stars, thresholds.size()) - 1
	var score: int = maxi(thresholds[index], 0)
	if stars == MinigameResult.MIN_STARS and thresholds.size() > 1:
		score = mini(score, thresholds[1] - 1)
	return score


## The mini-game scene that is open right now, or null.
static func get_running_minigame() -> MinigameBase:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.current_scene as MinigameBase if tree != null else null


## Ends the running round with a score worth [param stars].
static func win(stars: int) -> void:
	var game: MinigameBase = get_running_minigame()
	if game == null:
		return
	if game.get_tree().paused:
		DebugMode.show_message(RESUME_FIRST)
		return
	if not game.is_round_active:
		DebugMode.show_message(ROUND_OVER)
		return
	var result: MinigameResult = game.finish(score_for_stars(game.get_star_thresholds(), stars))
	if result != null:
		DebugMode.show_message(WON_TEXT % [result.score, result.stars])


## Leaves the running round without rewards (the pause menu's Quit).
static func quit() -> void:
	var game: MinigameBase = get_running_minigame()
	if game != null:
		game.get_tree().paused = false
		game.quit_round()


static func _build(container: VBoxContainer) -> void:
	var game: MinigameBase = get_running_minigame()
	if game != null:
		_build_round_controls(container, game)
	else:
		_build_launcher(container)


static func _build_round_controls(container: VBoxContainer, game: MinigameBase) -> void:
	var title: String = String(GameData.get_minigame(game.minigame_id).get("title", game.minigame_id))
	container.add_child(DebugPanel.make_heading(NOW_PLAYING % title))
	DebugPanel.add_live_label(container, func() -> String:
		if not is_instance_valid(game):
			return ""
		var score: int = game.get_current_score()
		return SCORE_INFO % [str(score) if score >= 0 else UNKNOWN_SCORE, str(game.get_star_thresholds())])
	var buttons: Array = []
	for stars: int in range(MinigameResult.MIN_STARS, MinigameResult.MAX_STARS + 1):
		buttons.append([WIN_TEXT % stars, win.bind(stars)])
	container.add_child(DebugPanel.make_button_row(buttons))
	container.add_child(DebugPanel.make_button(QUIT_TEXT, quit))


static func _build_launcher(container: VBoxContainer) -> void:
	container.add_child(DebugPanel.make_heading(LAUNCH_HEADING))
	for definition: Dictionary in GameData.get_minigames():
		var minigame_id: String = String(definition.get("id", ""))
		var text: String = PLAY_TEXT % String(definition.get("title", minigame_id))
		if bool(definition.get("requires_full_game", false)):
			text += FULL_GAME_SUFFIX
		var scene_path: String = String(definition.get("scene", ""))
		container.add_child(DebugPanel.make_button(text, func() -> void:
			DebugMode.toggle_panel()
			SceneRouter.open_minigame_scene(scene_path, minigame_id)))
