## "Market Sort" - the sorting mini-game hosted by the Market Hall.
##
## Produce rides a conveyor belt; drag, flick or tap each item into the
## matching crate, and spoiled items into the bin, before it falls off the
## end. Correct sorts build a streak that multiplies points; mistakes only
## cost points (no lives, no failure). The belt speeds up and more crates
## open as the round goes on, and rush orders ask for a few items of one
## kind quickly for a bonus.
##
## This script is the presentation layer: it builds the HUD, wires
## [SortingRules] (which decides everything) to [SortingPlayfield] (belt,
## crates, input) and plays score popups, hints and the end-of-round banner.
## Balancing numbers live in [SortingRules]; the values below are
## look-and-feel only.
extends MinigameBase

## Seconds between the round ending and the results panel.
const ROUND_END_PAUSE_SECONDS: float = 1.6

## The timer and background turn urgent with this many seconds left.
const URGENT_SECONDS: float = 10.0

## Sizes of the floating texts (points).
const POPUP_FONT_SIZE: float = 28.0
const STREAK_FONT_SIZE: float = 30.0
const HINT_FONT_SIZE: float = 24.0

## Colours.
const HINT_COLOUR: Color = UiStyle.SURFACE
const POINTS_COLOUR: Color = UiStyle.PRIMARY
const STREAK_COLOUR: Color = Color("#9be7ff")
const OOPS_COLOUR: Color = Color("#ff9d8f")
const RUSH_COLOUR: Color = Color(1.0, 0.6, 0.75)

## Floating text: how far it rises (points) and how long it lives.
const POPUP_RISE: float = 40.0
const POPUP_SECONDS: float = 0.9

## Hint line above the belt: how long it stays and how far above the belt.
const HINT_SECONDS: float = 2.4
const HINT_FADE_SECONDS: float = 0.4
const HINT_GAP_ABOVE_BELT: float = 12.0

## Share of a popup's life spent fully visible before it fades.
const POPUP_SOLID_SHARE: float = 0.5

## Rush bonus text floats this many lines of text above the crate.
const RUSH_POPUP_LINES: float = 2.0

## Urgent timer pulse and banner pop; the pulse spends this share growing.
const PULSE_SCALE: float = 0.18
const PULSE_SECONDS: float = 0.3
const PULSE_GROW_SHARE: float = 0.3
const BANNER_POP_SECONDS: float = 0.35

## Draw order of popups and banners: above the playfield's dragged items.
const FX_Z_INDEX: int = 10

## Player-facing texts.
const START_HINT: String = "Drag each item into its crate!"
const SPOILED_HINT: String = "Spoiled food goes in the bin!"
const NEW_CRATE_HINT: String = "New crate: %s!"
const RUSH_HINT: String = "Rush order: %d %s!"
const RUSH_DONE_TEXT: String = "Rush bonus +%d!"
const RUSH_MISSED_HINT: String = "Rush order missed"
const OOPS_TEXT: String = "Oops!"
const MISSED_TEXT: String = "Missed!"
const MULTIPLIER_TEXT: String = "x%d!"
const END_BANNER: String = "Market closed!\n%d sorted, best streak %d"

var _rules: SortingRules = SortingRules.new()
## Seconds left in the "round over" pause before the results (0 = playing).
var _end_countdown: float = 0.0
var _ending: bool = false
var _spoiled_hint_shown: bool = false
var _last_whole_second: int = -1

var _background: SortingBackground
var _playfield: SortingPlayfield
var _fx_layer: Control
var _hud: MinigameHud
var _timer_label: Label
var _score_label: Label
var _streak_label: Label
var _hint_label: Label
var _hint_tween: Tween
var _banner: PanelContainer
var _banner_label: Label


func _ready() -> void:
	_build_ui()
	resized.connect(_fit_hud)
	_fit_hud()
	_rules.item_spawned.connect(_on_item_spawned)
	_rules.item_missed.connect(_on_item_missed)
	_rules.crate_added.connect(_on_crate_added)
	_rules.rush_started.connect(_on_rush_started)
	_rules.rush_completed.connect(_on_rush_completed)
	_rules.rush_expired.connect(_on_rush_expired)
	_playfield.rules = _rules
	_playfield.sort_requested.connect(_on_sort_requested)


func _process(delta: float) -> void:
	if not is_round_active:
		return
	if _ending:
		_end_countdown -= delta
		if _end_countdown <= 0.0:
			finish(_rules.score)
		return
	_rules.advance_time(delta)
	_update_timer()
	if _rules.is_round_over():
		_begin_round_end()


func _start_game() -> void:
	_rules.start_round()
	_ending = false
	_end_countdown = 0.0
	_spoiled_hint_shown = false
	_banner.hide()
	_background.urgency = 0.0
	_hud.meter.setup(get_star_thresholds())
	_playfield.reset()
	_playfield.input_enabled = true
	_update_hud()
	_show_hint(START_HINT, HINT_COLOUR)


func _stop_game() -> void:
	_playfield.input_enabled = false
	_banner.hide()


func get_star_thresholds() -> Array[int]:
	return SortingRules.STAR_THRESHOLDS


## The round's score so far (shown by the debug panel).
func get_current_score() -> int:
	return _rules.score


# --- Rules events ------------------------------------------------------------

func _on_sort_requested(item_id: int, target: int) -> void:
	if not is_round_active or _ending:
		return
	var multiplier_before: int = _rules.multiplier()
	var outcome: SortingRules.SortOutcome = _rules.sort_item(item_id, target)
	var at: Vector2 = _playfield_to_fx(_playfield.get_target_centre(target))
	match outcome:
		SortingRules.SortOutcome.CORRECT, SortingRules.SortOutcome.BINNED:
			var points: int = _rules.last_points
			var raised: bool = _rules.multiplier() > multiplier_before
			AudioManager.play_combo("sort_correct", _rules.multiplier() - 1)
			_playfield.show_outcome(item_id, target, outcome, func() -> void:
				_show_popup("+%d" % points, at, POINTS_COLOUR, POPUP_FONT_SIZE)
				if raised:
					_show_popup(MULTIPLIER_TEXT % _rules.multiplier(), at + Vector2(0, -UiStyle.px(STREAK_FONT_SIZE)), STREAK_COLOUR, STREAK_FONT_SIZE))
			if raised:
				_pulse_control(_streak_label)
		SortingRules.SortOutcome.WRONG:
			_playfield.show_outcome(item_id, target, outcome)
			AudioManager.play("sort_wrong")
			_show_popup(OOPS_TEXT, at, OOPS_COLOUR, POPUP_FONT_SIZE)
		_:
			_playfield.show_outcome(item_id, target, outcome)
	_update_hud()


func _on_item_spawned(item: SortingRules.Item) -> void:
	_playfield.add_item(item)
	if item.spoiled and not _spoiled_hint_shown:
		_spoiled_hint_shown = true
		_show_hint(SPOILED_HINT, OOPS_COLOUR)


func _on_item_missed(item: SortingRules.Item) -> void:
	var at: Vector2 = _playfield_to_fx(_playfield.get_item_centre(item.id))
	_playfield.show_missed(item)
	AudioManager.play("sort_wrong", 0.85)
	if at.is_finite():
		_show_popup(MISSED_TEXT, at, OOPS_COLOUR, POPUP_FONT_SIZE)
	_update_hud()


func _on_crate_added(crate_index: int) -> void:
	_playfield.add_crate(crate_index)
	_show_hint(NEW_CRATE_HINT % SortingIcons.name_of(crate_index), STREAK_COLOUR)


func _on_rush_started(order: SortingRules.RushOrder) -> void:
	_playfield.set_rush(order)
	_show_hint(RUSH_HINT % [order.needed, SortingIcons.name_of(order.kind)], RUSH_COLOUR)


func _on_rush_completed(order: SortingRules.RushOrder, bonus: int) -> void:
	AudioManager.play("order_delivered")
	_playfield.set_rush(null)
	var at: Vector2 = _playfield_to_fx(_playfield.get_target_centre(order.kind))
	_show_popup(RUSH_DONE_TEXT % bonus, at + Vector2(0, -UiStyle.px(STREAK_FONT_SIZE * RUSH_POPUP_LINES)), RUSH_COLOUR, STREAK_FONT_SIZE)
	_update_hud()


func _on_rush_expired(_order: SortingRules.RushOrder) -> void:
	_playfield.set_rush(null)
	if not _rules.is_round_over():
		_show_hint(RUSH_MISSED_HINT, HINT_COLOUR)


func _begin_round_end() -> void:
	_ending = true
	_end_countdown = ROUND_END_PAUSE_SECONDS
	_playfield.input_enabled = false
	_playfield.set_rush(null)
	_show_banner(END_BANNER % [_rules.sorted_count, _rules.best_streak])


# --- HUD and effects ---------------------------------------------------------

func _update_hud() -> void:
	_score_label.text = Hud.format_amount(_rules.score)
	_streak_label.text = "%d  x%d" % [_rules.streak, _rules.multiplier()]
	_hud.meter.set_score(_rules.score)
	_update_timer()


func _update_timer() -> void:
	var seconds_left: float = _rules.time_left()
	var whole_seconds: int = ceili(seconds_left)
	_timer_label.text = MinigameHud.format_time(whole_seconds)
	var urgent: bool = seconds_left <= URGENT_SECONDS
	MinigameHud.set_low(_timer_label, urgent)
	_background.urgency = 1.0 - seconds_left / URGENT_SECONDS if urgent else 0.0
	if urgent and whole_seconds != _last_whole_second and not _ending:
		_pulse_control(_timer_label)
		AudioManager.play("timer_tick")
	_last_whole_second = whole_seconds


## Converts a point in the playfield's coordinates to the effects layer's.
func _playfield_to_fx(point: Vector2) -> Vector2:
	if not point.is_finite():
		return point
	return point + _playfield.global_position - _fx_layer.global_position


func _pulse_control(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * (1.0 + PULSE_SCALE), PULSE_SECONDS * PULSE_GROW_SHARE)
	tween.tween_property(control, "scale", Vector2.ONE, PULSE_SECONDS * (1.0 - PULSE_GROW_SHARE))


func _show_popup(text: String, centre: Vector2, colour: Color, points: float) -> void:
	if not centre.is_finite():
		return
	var popup: Label = MinigameHud.outlined_label(text, UiStyle.pxi(points), colour)
	_fx_layer.add_child(popup)
	popup.reset_size()
	# Keep popups near the screen edges fully visible.
	var max_position: Vector2 = (_fx_layer.size - popup.size).max(Vector2.ZERO)
	popup.position = (centre - popup.size / 2.0).clamp(Vector2.ZERO, max_position)
	var tween: Tween = popup.create_tween().set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y - UiStyle.px(POPUP_RISE), POPUP_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_SECONDS * (1.0 - POPUP_SOLID_SHARE)).set_delay(POPUP_SECONDS * POPUP_SOLID_SHARE)
	tween.chain().tween_callback(popup.queue_free)


## Shows a one-line hint just above the belt for a couple of seconds.
func _show_hint(text: String, colour: Color) -> void:
	_hint_label.text = text
	_hint_label.add_theme_color_override("font_color", colour)
	_hint_label.reset_size()
	var belt: Rect2 = _playfield.get_belt_rect()
	var belt_top: Vector2 = _playfield_to_fx(belt.position)
	_hint_label.position = Vector2((_fx_layer.size.x - _hint_label.size.x) / 2.0,
		maxf(0.0, belt_top.y - UiStyle.px(HINT_GAP_ABOVE_BELT) - _hint_label.size.y))
	_hint_label.modulate.a = 1.0
	_hint_label.show()
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = _hint_label.create_tween()
	_hint_tween.tween_interval(HINT_SECONDS)
	_hint_tween.tween_property(_hint_label, "modulate:a", 0.0, HINT_FADE_SECONDS)
	_hint_tween.tween_callback(_hint_label.hide)


func _show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.show()
	_banner.reset_size()
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2.ZERO
	var tween: Tween = _banner.create_tween()
	tween.tween_property(_banner, "scale", Vector2.ONE, BANNER_POP_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- UI construction ---------------------------------------------------------

func _build_ui() -> void:
	_background = SortingBackground.new()
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_background)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, UiStyle.pxi(UiStyle.SCREEN_MARGIN))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_build_top_row())

	_playfield = SortingPlayfield.new()
	_playfield.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_playfield)

	_fx_layer = Control.new()
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.z_index = FX_Z_INDEX
	add_child(_fx_layer)

	_hint_label = MinigameHud.outlined_label("", UiStyle.pxi(HINT_FONT_SIZE), HINT_COLOUR)
	_hint_label.hide()
	_fx_layer.add_child(_hint_label)

	# End-of-round banner: a theme panel centred on screen.
	var banner_centre: CenterContainer = CenterContainer.new()
	banner_centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(banner_centre)
	_banner = PanelContainer.new()
	_banner.theme_type_variation = &"DialogPanel"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.hide()
	banner_centre.add_child(_banner)
	_banner_label = UiKit.centred("", &"HeaderLarge")
	_banner.add_child(_banner_label)


## The HUD strip, ending where the shared pause button begins.
func _build_top_row() -> HBoxContainer:
	var row: HBoxContainer = UiKit.row(0.0)
	_hud = MinigameHud.new(MinigameHud.Shape.STRIP, "", get_star_thresholds())
	_timer_label = _hud.add_counter("Time", "8:88")
	_score_label = _hud.add_counter("Score", "88,888")
	_streak_label = _hud.add_counter("Streak", "88  x8")
	row.add_child(_hud)
	var pause_room: Control = Control.new()
	pause_room.custom_minimum_size.x = MinigameHud.pause_room() - UiStyle.px(UiStyle.SCREEN_MARGIN)
	pause_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pause_room)
	return row


func _fit_hud() -> void:
	_hud.fit(size.y > size.x)
