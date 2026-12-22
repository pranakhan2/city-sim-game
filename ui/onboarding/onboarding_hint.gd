## The first-time guide's speech bubble, and afterwards the "next goal" chip.
##
## Added by the city and home scenes. It draws whatever the [code]Onboarding[/code]
## autoload says is the current step: who is talking (a family member), the
## goal, a line of help, the reward, and - for the welcome - its button.
## When a step completes it shows a short "Done!" line with the reward,
## even if that happened elsewhere (a mini-game). Skip guide (with a
## confirmation) ends it for good; the minimise button shrinks the bubble to
## one line so it never hides much of the map.
##
## A step can name a UI target to point at ("build_button", "family_chip");
## scenes register those with [method register_target] and a pulsing
## outline is drawn around it. Nothing here blocks input outside the
## bubble itself: the outline ignores the mouse.
##
## Once the guide is over, a scene that called [method enable_next_goals]
## gets a slim chip with a suggestion from [NextGoal] instead.
class_name OnboardingHint
extends CanvasLayer

## Step "speaker" naming the household's lead resident.
const SPEAKER_LEAD: String = "lead"

## data/onboarding.json table name (shared with [NextGoal]).
const ONBOARDING_TABLE: String = "onboarding"

## Above the HUD (10) and bottom panels (11), below toasts (20).
const HINT_LAYER: int = 12

## Gaps: from the screen edges, and below the HUD bar.
const SCREEN_MARGIN: float = 12.0
const HUD_GAP: float = 8.0

## Widest the bubble / chip gets (it fills narrower screens).
const MAX_BUBBLE_WIDTH: float = 470.0
const MAX_CHIP_WIDTH: float = 470.0

## Frames wrapped texts get to settle before the bubble is measured.
const SETTLE_FRAMES: int = 3

## Share of the screen width above which the hint counts as covering the
## whole top of the view (see [method get_top_inset]).
const WIDE_SHARE: float = 0.6

## Tighter padding than the theme's big panels.
const PANEL_PADDING: Vector2 = Vector2(18, 12)

## Text sizes.
const TITLE_FONT_SIZE: int = 24
const TEXT_FONT_SIZE: int = 20
const SMALL_FONT_SIZE: int = 18

## Speaker dot and colours.
const SPEAKER_DOT_SIZE: Vector2 = Vector2(26, 26)
const CELEBRATION_COLOUR: Color = Color(0.2, 0.55, 0.3)

## Seconds the "Done!" line stays.
const CELEBRATION_SECONDS: float = 3.5

## Seconds between next-goal refreshes (cheap, but no need every frame).
const GOAL_REFRESH_SECONDS: float = 2.0

## Pulsing outline around the highlighted control.
const HIGHLIGHT_COLOUR: Color = Color(1.0, 0.78, 0.2)
const HIGHLIGHT_WIDTH: float = 5.0
const HIGHLIGHT_GROW: float = 6.0
const HIGHLIGHT_PULSE_SPEED: float = 4.0

## Player-facing texts.
const COUNTER_TEXT: String = "%d / %d"
const REWARD_CAPTION: String = "Reward:"
const XP_TEXT: String = "+%d xp"
const DONE_TEXT: String = "Done - %s"
const SKIP_TEXT: String = "Skip guide"
const MINIMISE_TEXT: String = "-"
const EXPAND_TEXT: String = "+"
const GOT_IT_TEXT: String = "Got it"
const GOAL_PREFIX: String = "Next: "
const SKIP_DIALOG_TITLE: String = "Skip the guide?"
const SKIP_DIALOG_TEXT: String = "The tips won't come back, but the goal at the top will still suggest what to do next."
const SKIP_DIALOG_OK: String = "Skip"
const SKIP_DIALOG_CANCEL: String = "Keep the tips"

var _hud: Hud
var _top_edge: Callable = Callable()
var _city_map: CityMap
var _family_goal: Callable = Callable()
## Target id -> Control the step may point at.
var _targets: Dictionary = {}

var _bubble: PanelContainer
var _speaker_dot: Panel
var _speaker_label: Label
var _counter_label: Label
var _minimise_button: Button
var _body: VBoxContainer
var _celebration_label: Label
var _title_label: Label
var _text_label: Label
## Reward and buttons: on one line, or stacked when they do not fit.
var _footer: BoxContainer
var _reward_row: HBoxContainer
var _reward_amounts: CostRow
var _reward_xp: Label
var _skip_button: Button
var _action_button: Button
var _skip_dialog: ConfirmationDialog
var _goal_chip: PanelContainer
var _goal_label: Label
var _highlight: Control

## The player shrank the bubble to its one-line header.
var _minimised: bool = false
## The scene's bottom panels leave too little room, so the bubble shows
## only its header for now (see [method set_available_bottom]).
var _squeezed: bool = false
## Height of the whole bubble, and frames left before it can be measured.
var _full_height: float = 0.0
var _settle_frames: int = SETTLE_FRAMES
## There is a step to show (the bubble may still be hidden for lack of room).
var _wants_bubble: bool = false
var _available_bottom: float = INF
## True while the "you're all set" bubble waits for Got it.
var _showing_finish: bool = false
var _celebration_left: float = 0.0
var _goal_timer: float = 0.0
var _highlight_target: Control = null
var _pulse_time: float = 0.0


func _ready() -> void:
	layer = HINT_LAYER
	_highlight = _OutlineDrawer.new()
	add_child(_highlight)
	_build_bubble()
	_build_goal_chip()
	_build_skip_dialog()
	Onboarding.changed.connect(_refresh)
	_refresh()


## Lets the hint sit just below [param hud]. Call once after adding it.
## [param top_edge], if given, returns a y the hint must also stay below
## (the home passes the bottom of its comfort summary).
func setup(hud: Hud, top_edge: Callable = Callable()) -> void:
	_hud = hud
	_top_edge = top_edge


## Registers a control a step may point at (see "highlight" in
## data/onboarding.json), e.g. [code]register_target("build_button", button)[/code].
func register_target(target_id: String, control: Control) -> void:
	_targets[target_id] = control
	_refresh()


## Shows the next-goal chip (built from [param city_map]) once the guide
## is over. [param family_goal] (optional, returns String) gives the
## household's own next step to weave in.
func enable_next_goals(city_map: CityMap, family_goal: Callable = Callable()) -> void:
	_city_map = city_map
	_family_goal = family_goal
	_goal_timer = 0.0
	_refresh()


## Y coordinate of the bottom of whatever is showing (0 if nothing), so the
## scene can keep toasts and the camera's focus below it.
func get_bottom_edge() -> float:
	var bottom: float = 0.0
	for panel: Control in [_bubble, _goal_chip]:
		if panel.visible:
			bottom = maxf(bottom, panel.get_global_rect().end.y)
	return bottom


## Tells the hint where the scene's bottom panels begin (y in pixels; INF
## when none is open). If the whole bubble would reach past it, only its
## one-line header shows, so it never covers a panel's buttons.
func set_available_bottom(y: float) -> void:
	_available_bottom = y


## Height the hint blocks across the top of the screen: its bottom edge
## on upright screens or when it spans most of the width, else 0 - a bubble
## in the corner of a wide screen leaves the middle of the view free.
func get_top_inset() -> float:
	var screen: Vector2 = _bubble.get_viewport_rect().size
	var screen_width: float = screen.x
	if screen.y > screen.x:
		return get_bottom_edge()
	for panel: Control in [_bubble, _goal_chip]:
		if panel.visible and panel.size.x > screen_width * WIDE_SHARE:
			return get_bottom_edge()
	return 0.0


## Width the hint blocks down the left of the screen: the bubble's right
## edge while its full text shows beside a wide view (landscape), else 0.
## The city frames the town in the space to its right.
func get_left_inset() -> float:
	if not _bubble.visible or not _body.visible or get_top_inset() > 0.0:
		return 0.0
	return _bubble.get_global_rect().end.x


## Right edge of whatever shows in the corner of a wide screen (0 when the
## hint is hidden or blocks the top instead), so toasts can sit beside it.
func get_right_edge() -> float:
	var right: float = 0.0
	if get_top_inset() == 0.0:
		for panel: Control in [_bubble, _goal_chip]:
			if panel.visible:
				right = maxf(right, panel.get_global_rect().end.x)
	return right


# --- Updating ----------------------------------------------------------------

func _process(delta: float) -> void:
	_place_panels()
	if _celebration_left > 0.0:
		_celebration_left -= delta
		if _celebration_left <= 0.0:
			_celebration_label.hide()
	if _goal_chip.visible or _wants_goal_chip():
		_goal_timer -= delta
		if _goal_timer <= 0.0:
			_goal_timer = GOAL_REFRESH_SECONDS
			_refresh_goal()
	_update_highlight(delta)


func _refresh() -> void:
	if _bubble == null:
		return
	var celebration: Dictionary = Onboarding.consume_pending_celebration()
	if not celebration.is_empty():
		_show_celebration(celebration)
	var step: Dictionary = Onboarding.get_current_step()
	if step.is_empty() and not _showing_finish:
		_wants_bubble = false
		_bubble.hide()
		_highlight_target = null
		_refresh_goal()
		return
	_goal_chip.hide()
	_wants_bubble = true
	_bubble.show()
	if _showing_finish:
		_show_finish_contents(String(celebration.get("finish_text", _text_label.text)))
	else:
		_show_step_contents(step)
	_apply_minimised()
	_remeasure()


func _show_step_contents(step: Dictionary) -> void:
	_set_speaker(String(step.get("speaker", "")))
	_counter_label.text = COUNTER_TEXT % [Onboarding.get_step_number() + 1, Onboarding.get_step_count()]
	_counter_label.show()
	_title_label.text = String(step.get("title", ""))
	_text_label.text = String(step.get("text", ""))
	var reward: Dictionary = step.get("reward", {})
	_show_reward(reward)
	_action_button.visible = step.has("button")
	_action_button.text = String(step.get("button", ""))
	_skip_button.show()
	_highlight_target = _targets.get(String(step.get("highlight", "")))


func _show_finish_contents(finish_text: String) -> void:
	_counter_label.hide()
	_title_label.text = ""
	_title_label.hide()
	_text_label.text = finish_text
	_reward_row.hide()
	_skip_button.hide()
	_action_button.show()
	_action_button.text = GOT_IT_TEXT
	_highlight_target = null


func _show_reward(reward: Dictionary) -> void:
	_title_label.show()
	var resources: Dictionary = reward.duplicate()
	var xp: int = int(resources.get(GameData.XP_KEY, 0))
	resources.erase(GameData.XP_KEY)
	_reward_row.visible = not reward.is_empty()
	_reward_amounts.visible = not resources.is_empty()
	_reward_amounts.set_amounts(resources)
	_reward_xp.visible = xp > 0
	_reward_xp.text = XP_TEXT % xp


func _show_celebration(celebration: Dictionary) -> void:
	var parts: PackedStringArray = [DONE_TEXT % String(celebration.get("title", ""))]
	var reward: Dictionary = celebration.get("reward", {})
	for definition: Dictionary in GameData.get_resource_definitions():
		var amount: int = int(reward.get(definition.get("id", ""), 0))
		if amount > 0:
			parts.append("+%d %s" % [amount, String(definition.get("name", ""))])
	if int(reward.get(GameData.XP_KEY, 0)) > 0:
		parts.append(XP_TEXT % int(reward[GameData.XP_KEY]))
	_celebration_label.text = "  ".join(parts)
	_celebration_label.show()
	_celebration_left = CELEBRATION_SECONDS
	if bool(celebration.get("finished", false)):
		_showing_finish = true
		_text_label.text = String(celebration.get("finish_text", ""))


## [param speaker_id] "lead" is the household's first grown-up (the
## resident the player started with, or whoever leads it now).
func _set_speaker(speaker_id: String) -> void:
	var speaker: Resident = Onboarding.get_lead_resident() if speaker_id == SPEAKER_LEAD else null
	_speaker_label.text = speaker.first_name if speaker != null else ""
	var style: StyleBoxFlat = _speaker_dot.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = speaker.colour if speaker != null else HIGHLIGHT_COLOUR


func _apply_minimised() -> void:
	var compact: bool = _minimised or _squeezed
	_body.visible = not compact
	_minimise_button.text = EXPAND_TEXT if _minimised else MINIMISE_TEXT
	_minimise_button.visible = not _squeezed or _minimised
	# Compact, the header shows the goal itself so it still says what to do.
	if compact and not _title_label.text.is_empty():
		_speaker_label.text = _title_label.text
	elif not _showing_finish:
		_set_speaker(String(Onboarding.get_current_step().get("speaker", "")))


# --- Next goal ---------------------------------------------------------------

func _wants_goal_chip() -> bool:
	return _city_map != null and Onboarding.is_over() and not _showing_finish


func _refresh_goal() -> void:
	if not _wants_goal_chip():
		_goal_chip.hide()
		return
	var goal: String = NextGoal.suggest(_city_map, String(_family_goal.call()) if _family_goal.is_valid() else "")
	_goal_label.text = GOAL_PREFIX + goal
	_goal_chip.visible = not goal.is_empty()


# --- Layout ------------------------------------------------------------------

func _place_panels() -> void:
	var screen: Vector2 = _bubble.get_viewport_rect().size
	var top: float = _hud.get_bottom_edge() if _hud != null else 0.0
	if _top_edge.is_valid():
		top = maxf(top, float(_top_edge.call()))
	top += HUD_GAP
	_fit_panel(_bubble, screen, top, MAX_BUBBLE_WIDTH)
	_fit_panel(_goal_chip, screen, top, MAX_CHIP_WIDTH)


func _fit_panel(panel: PanelContainer, screen: Vector2, top: float, max_width: float) -> void:
	# Upright phones get the full width: a narrower bubble would leave an
	# unusable sliver beside it and make the text run longer.
	var full_width: float = screen.x - SCREEN_MARGIN * 2.0
	var upright_phone: bool = screen.y > screen.x and not UiScale.is_roomy()
	var width: float = full_width if upright_phone else minf(max_width, full_width)
	if panel == _bubble and not is_equal_approx(width, panel.custom_minimum_size.x):
		_remeasure()
	panel.position = Vector2(SCREEN_MARGIN, top)
	panel.custom_minimum_size.x = width
	panel.size = Vector2(width, 0.0)
	if panel == _bubble:
		_fit_footer(width - ThemeBuilder.PANEL_PADDING * 2.0)
		_update_squeeze(top)


## Not a flow container: those only know their height a frame later, which
## would confuse [method _update_squeeze].
func _fit_footer(width: float) -> void:
	var needed: float = _footer.get_theme_constant("separation")
	for part: Control in _footer.get_children():
		needed += part.get_combined_minimum_size().x if part.visible else 0.0
	_footer.vertical = needed > width


## Shows only the header while the full bubble would not fit above the
## bottom panels, and nothing at all if even that would cover them. The full
## height is remembered from when it was last on screen, so it springs back
## as soon as there is room again.
func _update_squeeze(top: float) -> void:
	_bubble.visible = _wants_bubble and (not _squeezed or top + _bubble.get_combined_minimum_size().y <= _available_bottom)
	if _minimised:
		return
	if _body.visible and _bubble.visible:
		# Wrapped texts need a moment to settle after a change of width or text.
		_settle_frames = maxi(_settle_frames - 1, 0)
		if _settle_frames > 0:
			return
		_full_height = _bubble.get_combined_minimum_size().y
	var fits: bool = top + _full_height <= _available_bottom
	if fits == not _squeezed:
		return
	_squeezed = not fits
	_apply_minimised()


## Shows the whole bubble again and measures it afresh (new text or width).
func _remeasure() -> void:
	_settle_frames = SETTLE_FRAMES
	if _squeezed:
		_squeezed = false
		_apply_minimised()


func _update_highlight(delta: float) -> void:
	var target: Control = _highlight_target
	var show_it: bool = target != null and is_instance_valid(target) and target.is_visible_in_tree() \
		and _bubble.visible
	_highlight.visible = show_it
	if not show_it:
		return
	_pulse_time += delta
	var rect: Rect2 = target.get_global_rect().grow(HIGHLIGHT_GROW)
	if _highlight.position != rect.position or _highlight.size != rect.size:
		_highlight.position = rect.position
		_highlight.size = rect.size
		_highlight.queue_redraw()
	_highlight.modulate.a = 0.55 + 0.45 * sin(_pulse_time * HIGHLIGHT_PULSE_SPEED)


# --- Building the UI ---------------------------------------------------------

func _build_bubble() -> void:
	_bubble = _compact_panel()
	add_child(_bubble)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_bubble.add_child(rows)

	var header: HBoxContainer = HBoxContainer.new()
	rows.add_child(header)
	_speaker_dot = Panel.new()
	_speaker_dot.custom_minimum_size = SPEAKER_DOT_SIZE
	_speaker_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dot_style: StyleBoxFlat = StyleBoxFlat.new()
	dot_style.set_corner_radius_all(int(SPEAKER_DOT_SIZE.x / 2.0))
	_speaker_dot.add_theme_stylebox_override("panel", dot_style)
	header.add_child(_speaker_dot)
	_speaker_label = _label(SMALL_FONT_SIZE)
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_speaker_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(_speaker_label)
	_counter_label = _label(SMALL_FONT_SIZE)
	_counter_label.theme_type_variation = &"Caption"
	_counter_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(_counter_label)
	_minimise_button = Button.new()
	_minimise_button.custom_minimum_size = Vector2(48, 48)
	_minimise_button.pressed.connect(_on_minimise_pressed)
	header.add_child(_minimise_button)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	rows.add_child(_body)
	_celebration_label = _label(SMALL_FONT_SIZE)
	_celebration_label.add_theme_color_override("font_color", CELEBRATION_COLOUR)
	_celebration_label.hide()
	_body.add_child(_celebration_label)
	_title_label = _label(TITLE_FONT_SIZE)
	_body.add_child(_title_label)
	_text_label = _label(TEXT_FONT_SIZE)
	_body.add_child(_text_label)

	_footer = BoxContainer.new()
	_body.add_child(_footer)
	_reward_row = HBoxContainer.new()
	_footer.add_child(_reward_row)
	var caption: Label = _label(SMALL_FONT_SIZE)
	caption.text = REWARD_CAPTION
	caption.theme_type_variation = &"Caption"
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	_reward_row.add_child(caption)
	_reward_amounts = CostRow.new()
	_reward_row.add_child(_reward_amounts)
	_reward_xp = _label(SMALL_FONT_SIZE)
	_reward_xp.autowrap_mode = TextServer.AUTOWRAP_OFF
	_reward_row.add_child(_reward_xp)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(buttons)
	_skip_button = Button.new()
	_skip_button.text = SKIP_TEXT
	_skip_button.pressed.connect(_on_skip_pressed)
	buttons.add_child(_skip_button)
	_action_button = Button.new()
	_action_button.theme_type_variation = &"AccentButton"
	_action_button.pressed.connect(_on_action_pressed)
	buttons.add_child(_action_button)


func _build_goal_chip() -> void:
	_goal_chip = _compact_panel()
	_goal_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_chip.hide()
	add_child(_goal_chip)
	_goal_label = _label(SMALL_FONT_SIZE)
	_goal_chip.add_child(_goal_label)


func _build_skip_dialog() -> void:
	_skip_dialog = ConfirmationDialog.new()
	_skip_dialog.title = SKIP_DIALOG_TITLE
	_skip_dialog.dialog_text = SKIP_DIALOG_TEXT
	_skip_dialog.dialog_autowrap = true
	_skip_dialog.ok_button_text = SKIP_DIALOG_OK
	_skip_dialog.cancel_button_text = SKIP_DIALOG_CANCEL
	_skip_dialog.confirmed.connect(Onboarding.skip)
	add_child(_skip_dialog)


func _compact_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var base_style: StyleBox = panel.get_theme_stylebox("panel")
	if base_style is StyleBoxFlat:
		var style: StyleBoxFlat = base_style.duplicate()
		style.content_margin_left = PANEL_PADDING.x
		style.content_margin_right = PANEL_PADDING.x
		style.content_margin_top = PANEL_PADDING.y
		style.content_margin_bottom = PANEL_PADDING.y
		panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# --- Buttons -----------------------------------------------------------------

func _on_action_pressed() -> void:
	if _showing_finish:
		_showing_finish = false
		_refresh()
	else:
		Onboarding.press_step_button()


func _on_skip_pressed() -> void:
	_skip_dialog.popup_centered(Vector2i(roundi(MAX_BUBBLE_WIDTH), 0))


func _on_minimise_pressed() -> void:
	_minimised = not _minimised
	_apply_minimised()


## The pulsing rounded outline around the highlighted control. Never takes
## input, so the highlighted button underneath still works.
class _OutlineDrawer:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func _draw() -> void:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = HIGHLIGHT_COLOUR
		box.set_border_width_all(int(HIGHLIGHT_WIDTH))
		box.set_corner_radius_all(int(size.y / 3.0))
		draw_style_box(box, Rect2(Vector2.ZERO, size))
