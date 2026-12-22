## Renders the comparison screens (town + HUD, build menu, resident card,
## neighbour card, main menu, mini-game, results, settings) with a staged,
## repeatable town, one PNG each. Works on the original UI too.
##
## User arguments: <output dir> <file prefix> <points width> <points height>
## (0 0 = keep the project's own scaling). The look comes from UI_STYLE.
extends Node

const SEED: int = 11
const ZOOM_LANDSCAPE: float = 23.0
const ZOOM_PORTRAIT: float = 27.0

var _dir: String
var _prefix: String
var _portrait: bool = false


func _ready() -> void:
	SaveManager.save_path = "user://style_shots_save.json"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_dir = args[0]
	_prefix = args[1]
	var points: Vector2i = Vector2i(int(args[2]), int(args[3]))
	if args_has_key() and points.x > points.y:
		points = Vector2i(720, 540)
	if points.x > 0:
		# The router re-applies its own base size on every resize; give it ours.
		SceneRouter._landscape_base_size = Vector2i(maxi(points.x, points.y), mini(points.x, points.y))
		get_window().content_scale_size = points
		var theme: Theme = ThemeDB.get_project_theme()
		theme.clear()
		theme.merge_with(load("res://ui/theme/theme_builder.gd").build())
	_portrait = get_window().size.y > get_window().size.x
	print("LAYOUT ", get_viewport().get_visible_rect().size)
	_run.call_deferred()


func _run() -> void:
	if args_has_key():
		add_child(load("res://tools/uistyle/style_key.gd").new())
		await _frames(20)
		await _save("key")
		get_tree().quit()
		return
	await _shoot_menu()
	await _shoot_city()
	await _shoot_minigame()
	SaveManager.delete_save()
	get_tree().quit()


func _shoot_menu() -> void:
	_load_town(0, true)
	SaveManager.save_game()
	var menu: Node = load("res://ui/main_menu/main_menu.tscn").instantiate()
	add_child(menu)
	await _frames(150)
	get_viewport().gui_release_focus()
	await _save("menu")
	menu._settings_panel.open()
	menu._settings_panel._music_slider.value = 0.7
	menu._settings_panel._invert_check.button_pressed = false
	menu._settings_panel._pause_aging_check.button_pressed = true
	await _frames(10)
	get_viewport().gui_release_focus()
	await _save("settings")
	menu._settings_panel._pause_aging_check.button_pressed = false
	menu.queue_free()
	await _frames(3)


func _shoot_city() -> void:
	_load_town(3, false)
	var city: Node = load("res://city/city.tscn").instantiate()
	add_child(city)
	await _frames(5)
	_stage_people(city)
	var rig: CameraRig = city._camera_rig
	rig._target_distance = ZOOM_PORTRAIT if _portrait else ZOOM_LANDSCAPE
	rig.focus_on(Vector3(3.0, 0, 5.0) if not _portrait else Vector3(-3.5, 0, 2.5), true)
	await _frames(70)
	await _save("city")
	city._on_build_pressed()
	await _frames(5)
	city._build_menu._tab_buttons["road"].set_pressed_no_signal(false)
	city._build_menu._select_category("shop")
	await _frames(30)
	await _save("build")
	city._build.close()
	Onboarding.skip()
	var family: FamilyController = city._family
	family.open_member_card(family.get_members()[0].id)
	await _frames(40)
	await _save("resident")
	family.open_person_card(family.get_life().household.neighbours[0].id)
	await _frames(40)
	await _save("neighbour")
	city.queue_free()
	await _frames(3)


func _shoot_minigame() -> void:
	seed(SEED)
	var game: Node = load("res://minigames/match3/match3.tscn").instantiate()
	add_child(game)
	await _frames(100)
	game._round.score = 2140
	game._round.moves_left = 7
	game._update_moves_label(false)
	game._update_score()
	await _frames(60)
	await _save("minigame")
	game._round.score = 2480
	game._update_score()
	game.finish(2480)
	await _frames(20)
	get_viewport().gui_release_focus()
	await _save("results")
	game.queue_free()
	await _frames(3)


## The small-town preset with the guide on step [param step].
func _load_town(step: int, guide_over: bool) -> void:
	seed(SEED)
	var state: Dictionary = DebugPresets.build_state(DebugPresets.SMALL_TOWN)
	state["resources"] = {"coins": 1240, "materials": 14, "supplies": 26}
	state["city_xp"] = int(state["city_xp"]) + 60
	state["systems"]["onboarding"] = {"step": step, "finished": guide_over, "skipped": guide_over}
	GameState.load_from_save_dict(state)
	EventBus.game_loaded.emit()


## Names, looks, needs and friendships that show the cards off.
func _stage_people(city: Node) -> void:
	var household: Household = city._family.get_life().household
	var lead: Resident = household.members[0]
	lead.first_name = "Maya"
	lead.surname = "Okafor"
	lead.gender = "woman"
	lead.colour = Color("#1abc9c")
	lead.hair_colour = Color("#3b2a1e")
	lead.apply_lookups(GameData.get_table("family"))
	lead.attraction.assign(["man", "woman", "non_binary"])
	var values: Array[float] = [48.0, 82.0, 71.0, 90.0, 63.0]
	var ids: Array = lead.needs.keys()
	for index: int in ids.size():
		lead.needs[ids[index]] = values[index % values.size()]
	var cast: Array = [["Tomas", "Lindqvist", "man", "#3f7cc4", "#c8732a"], ["Priya", "Haddad", "woman", "#e67e22", "#2b2b2b"], ["Robin", "Varga", "non_binary", "#9b59b6", "#e2c27a"]]
	var stages: Array = [["dating", 120.0], ["friend", 60.0], ["acquaintance", 20.0]]
	for index: int in mini(cast.size(), household.neighbours.size()):
		var person: Resident = household.neighbours[index]
		person.first_name = cast[index][0]
		person.surname = cast[index][1]
		person.gender = cast[index][2]
		person.colour = Color(cast[index][3])
		person.hair_colour = Color(cast[index][4])
		person.attraction.assign(["man", "woman", "non_binary"])
		person.apply_lookups(GameData.get_table("family"))
		household.set_relationship(lead.id, person.id, {"stage": stages[index][0], "points": stages[index][1]})
	# Reload so the 3D figures match the staged people.
	household.save_to_game_state()
	city._family._load_household()
	Onboarding.changed.emit()


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _prefix, shot])


func args_has_key() -> bool:
	return OS.get_cmdline_user_args().has("key")
