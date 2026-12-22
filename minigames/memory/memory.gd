## "Library Memory" - the memory-pairs mini-game hosted by the Library.
##
## Turn over two cards at a time to find matching pairs before the clock runs
## out. One 90-second round deals a sequence of growing boards ("shelves");
## clear one and the next is dealt. Pairs, match streaks and fast clears all
## score points; the star meter at the top shows progress towards 3 stars.
##
## This script is the presentation layer: it builds the UI, lays cards out
## for landscape or portrait, forwards taps to [MemoryRules] (which decides
## everything) and plays the animations. Balancing numbers live in
## [MemoryRules]; the timings and sizes below are look-and-feel only.
extends MinigameBase

## What the round is doing between moves.
enum Phase {
	PLAYING, ## Taps are accepted and the clock runs.
	BOARD_CLEARED, ## Celebrating a cleared board before dealing the next one.
	ROUND_ENDING, ## Last board cleared or time up; results follow shortly.
}

## Seconds a mismatched pair stays visible before turning back by itself.
const MISMATCH_HIDE_SECONDS: float = 0.85

## Seconds of celebration between a cleared board and the next deal.
const BOARD_CLEARED_PAUSE_SECONDS: float = 1.5

## Seconds between the round ending and the results panel.
const ROUND_END_PAUSE_SECONDS: float = 1.4

## Delay between cards popping in when a board is dealt.
const DEAL_STAGGER_SECONDS: float = 0.03

## The timer turns urgent (red, pulsing) with this many seconds left.
const URGENT_SECONDS: float = 10.0

## Card width / height.
const CARD_ASPECT: float = 0.78

## Largest card height, so small boards on big screens do not look silly.
const MAX_CARD_HEIGHT: float = 320.0

## Gap between cards, as a fraction of the card height (at least MIN_CARD_GAP).
const CARD_GAP_RATIO: float = 0.1
const MIN_CARD_GAP: float = 8.0

## Space around the whole screen.
const SCREEN_MARGIN: int = 16

## Height of the top row; matches the pause button so they line up.
const TOP_ROW_HEIGHT: float = 72.0

## Room left at the right of the top row for the shared pause button.
const PAUSE_BUTTON_ROOM: float = 88.0

## Font sizes.
const TIMER_FONT_SIZE: int = 44
const HUD_FONT_SIZE: int = 30
const POPUP_FONT_SIZE: int = 34
const STREAK_FONT_SIZE: int = 40
const BANNER_FONT_SIZE: int = 48

## Colours.
const HUD_TEXT_COLOUR: Color = Color(1.0, 0.95, 0.85)
const URGENT_TEXT_COLOUR: Color = Color(1.0, 0.42, 0.3)
const POPUP_TEXT_COLOUR: Color = Color(1.0, 0.88, 0.4)
const STREAK_TEXT_COLOUR: Color = Color(0.55, 0.9, 1.0)
const TEXT_OUTLINE_COLOUR: Color = Color(0.1, 0.06, 0.04)
const TEXT_OUTLINE_SIZE: int = 8

## Floating score text: how far it rises and how long it lives.
const POPUP_RISE: float = 70.0
const POPUP_SECONDS: float = 0.9

## Urgent timer pulse.
const URGENT_PULSE_SCALE: float = 0.18

## Draw order of popups and banners: above cards, even celebrating ones
## (see MemoryCard.CELEBRATE_Z_INDEX).
const FX_Z_INDEX: int = 10

## Banner pop-in.
const BANNER_POP_SECONDS: float = 0.35

var _rules: MemoryRules = MemoryRules.new()
var _phase: Phase = Phase.PLAYING
## Seconds until a pending mismatch turns back (0 = none pending).
var _mismatch_countdown: float = 0.0
## Seconds left in the current BOARD_CLEARED / ROUND_ENDING pause.
var _phase_countdown: float = 0.0
var _cards: Array[MemoryCard] = []

var _card_area: Control
var _fx_layer: Control
var _timer_label: Label
var _score_label: Label
var _board_label: Label
var _star_meter: MemoryStarMeter
var _banner: PanelContainer
var _banner_label: Label
var _last_whole_second: int = -1


func _ready() -> void:
	_rules.icon_pool_size = MemoryIcons.ICON_COUNT
	_build_ui()


func _process(delta: float) -> void:
	if not is_round_active:
		return
	match _phase:
		Phase.PLAYING:
			_process_playing(delta)
		Phase.BOARD_CLEARED:
			_phase_countdown -= delta
			if _phase_countdown <= 0.0:
				_deal_next_board()
		Phase.ROUND_ENDING:
			_phase_countdown -= delta
			if _phase_countdown <= 0.0:
				finish(_rules.score)


func _start_game() -> void:
	_rules.start_round()
	_phase = Phase.PLAYING
	_mismatch_countdown = 0.0
	_star_meter.reset_to(0)
	_banner.hide()
	_build_board()
	_update_hud()


func _stop_game() -> void:
	_mismatch_countdown = 0.0
	_banner.hide()


func get_star_thresholds() -> Array[int]:
	return MemoryRules.STAR_THRESHOLDS


## The round's score so far (shown by the debug panel).
func get_current_score() -> int:
	return _rules.score


# --- Round flow --------------------------------------------------------------

func _process_playing(delta: float) -> void:
	_rules.advance_time(delta)
	if _mismatch_countdown > 0.0:
		_mismatch_countdown -= delta
		if _mismatch_countdown <= 0.0:
			_hide_pending_mismatch()
	_update_timer()
	if _rules.is_time_up():
		_begin_round_end("Time's up!")


func _on_card_tapped(index: int) -> void:
	if not is_round_active or _phase != Phase.PLAYING:
		return
	# A quick third tap turns the wrong pair back straight away.
	if _rules.has_pending_mismatch():
		_hide_pending_mismatch()
	var outcome: MemoryRules.FlipOutcome = _rules.flip(index)
	if outcome != MemoryRules.FlipOutcome.IGNORED: AudioManager.play("card_flip")
	match outcome:
		MemoryRules.FlipOutcome.FIRST_CARD:
			_cards[index].flip_to(true)
		MemoryRules.FlipOutcome.MATCH:
			_cards[index].flip_to(true)
			_on_match(index)
		MemoryRules.FlipOutcome.MISMATCH:
			_cards[index].flip_to(true)
			_on_mismatch()


func _on_match(second_index: int) -> void:
	AudioManager.play_combo("pair_matched", _rules.streak - 1)
	var icon_id: int = _rules.cards[second_index]
	for card: MemoryCard in _cards:
		if _rules.cards[card.card_index] == icon_id:
			card.celebrate(MemoryCard.FLIP_SECONDS)
	_show_popup("+%d" % (_rules.last_pair_points + _rules.last_streak_bonus), _card_centre(second_index), POPUP_TEXT_COLOUR, POPUP_FONT_SIZE)
	if _rules.streak > 1:
		_show_popup("Streak x%d!" % _rules.streak, _card_centre(second_index) + Vector2(0, -POPUP_FONT_SIZE), STREAK_TEXT_COLOUR, STREAK_FONT_SIZE)
	_update_hud()
	if _rules.is_board_cleared():
		_on_board_cleared()


func _on_mismatch() -> void:
	AudioManager.play("mismatch")
	_mismatch_countdown = MISMATCH_HIDE_SECONDS
	for index: int in _revealed_unmatched():
		_cards[index].shake(MemoryCard.FLIP_SECONDS)


func _hide_pending_mismatch() -> void:
	_mismatch_countdown = 0.0
	for index: int in _rules.resolve_mismatch():
		_cards[index].flip_to(false)


func _on_board_cleared() -> void:
	AudioManager.play("board_cleared")
	if _rules.is_last_board():
		_show_banner("Library tidied!\n+%d shelf bonus\n+%d time bonus" % [_rules.last_board_bonus, _rules.last_finish_bonus])
		_phase = Phase.ROUND_ENDING
		_phase_countdown = ROUND_END_PAUSE_SECONDS
	else:
		_show_banner("Shelf cleared!\n+%d bonus" % _rules.last_board_bonus)
		_phase = Phase.BOARD_CLEARED
		_phase_countdown = BOARD_CLEARED_PAUSE_SECONDS


func _deal_next_board() -> void:
	_rules.advance_to_next_board()
	_banner.hide()
	_phase = Phase.PLAYING
	_build_board()
	_update_hud()


func _begin_round_end(message: String) -> void:
	_show_banner(message)
	_phase = Phase.ROUND_ENDING
	_phase_countdown = ROUND_END_PAUSE_SECONDS


## Card indices that are face up but not matched (the pending wrong pair).
func _revealed_unmatched() -> Array[int]:
	var indices: Array[int] = []
	for index: int in _rules.states.size():
		if _rules.states[index] == MemoryRules.CardState.REVEALED:
			indices.append(index)
	return indices


# --- Board building and layout ----------------------------------------------

func _build_board() -> void:
	for card: MemoryCard in _cards:
		card.queue_free()
	_cards.clear()
	for index: int in _rules.cards.size():
		var card: MemoryCard = MemoryCard.new()
		card.card_index = index
		card.icon_id = _rules.cards[index]
		card.tapped.connect(_on_card_tapped)
		_card_area.add_child(card)
		_cards.append(card)
	_layout_cards()
	for card: MemoryCard in _cards:
		card.deal_in(card.card_index * DEAL_STAGGER_SECONDS)


## Places the cards in a centred grid that fits the card area. The board's
## long side follows the screen's long side, so portrait phones get tall
## grids and landscape screens wide ones. Rotating mid-board transposes the
## grid, which keeps every card's neighbours the same.
func _layout_cards() -> void:
	if _cards.is_empty():
		return
	var area: Vector2 = _card_area.size
	var board: Vector2i = _rules.board_size()
	var landscape: bool = area.x >= area.y
	var grid: Vector2i = board if landscape else Vector2i(board.y, board.x)
	var card_size: Vector2 = _fit_card_size(area, grid)
	var gap: float = maxf(MIN_CARD_GAP, card_size.y * CARD_GAP_RATIO)
	var grid_size: Vector2 = Vector2(grid) * card_size + Vector2(grid - Vector2i.ONE) * gap
	var origin: Vector2 = (area - grid_size) / 2.0
	for card: MemoryCard in _cards:
		# Position in the board's own (long x short) grid...
		var board_cell: Vector2i = Vector2i(card.card_index % board.x, card.card_index / board.x)
		# ...transposed when the screen is portrait.
		var cell: Vector2i = board_cell if landscape else Vector2i(board_cell.y, board_cell.x)
		card.size = card_size
		card.position = origin + Vector2(cell) * (card_size + Vector2(gap, gap))


## Largest card size (keeping [constant CARD_ASPECT]) that fits [param grid]
## cards plus gaps into [param area].
func _fit_card_size(area: Vector2, grid: Vector2i) -> Vector2:
	# Gaps scale with card height, so solve for height directly:
	# grid.y * h + (grid.y - 1) * h * GAP_RATIO <= area.y, same for width.
	var height_from_rows: float = area.y / (grid.y + (grid.y - 1) * CARD_GAP_RATIO)
	var height_from_columns: float = area.x / (grid.x * CARD_ASPECT + (grid.x - 1) * CARD_GAP_RATIO)
	var height: float = minf(minf(height_from_rows, height_from_columns), MAX_CARD_HEIGHT)
	return Vector2(height * CARD_ASPECT, height)


func _card_centre(index: int) -> Vector2:
	var card: MemoryCard = _cards[index]
	return card.global_position - _fx_layer.global_position + card.size / 2.0


# --- HUD and effects ---------------------------------------------------------

func _update_hud() -> void:
	_score_label.text = "Score %d" % _rules.score
	_board_label.text = "Shelf %d/%d" % [_rules.board_index + 1, _rules.board_count()]
	_star_meter.score = _rules.score
	_update_timer()


func _update_timer() -> void:
	var whole_seconds: int = ceili(_rules.time_left)
	_timer_label.text = "%d:%02d" % [whole_seconds / 60, whole_seconds % 60]
	var urgent: bool = _rules.time_left <= URGENT_SECONDS
	_timer_label.add_theme_color_override("font_color", URGENT_TEXT_COLOUR if urgent else HUD_TEXT_COLOUR)
	if urgent and whole_seconds != _last_whole_second and _phase == Phase.PLAYING:
		_pulse_control(_timer_label)
		AudioManager.play("timer_tick")
	_last_whole_second = whole_seconds


## Quick "tick" scale pulse used by the urgent timer and the banner.
func _pulse_control(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * (1.0 + URGENT_PULSE_SCALE), BANNER_POP_SECONDS * 0.3)
	tween.tween_property(control, "scale", Vector2.ONE, BANNER_POP_SECONDS * 0.7)


func _show_popup(text: String, centre: Vector2, colour: Color, font_size: int) -> void:
	var popup: Label = _make_label(font_size, colour)
	popup.text = text
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fx_layer.add_child(popup)
	popup.reset_size()
	# Keep popups from edge cards fully on screen.
	var max_position: Vector2 = (_fx_layer.size - popup.size).max(Vector2.ZERO)
	popup.position = (centre - popup.size / 2.0).clamp(Vector2.ZERO, max_position)
	var tween: Tween = popup.create_tween().set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y - POPUP_RISE, POPUP_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_SECONDS * 0.5).set_delay(POPUP_SECONDS * 0.5)
	tween.chain().tween_callback(popup.queue_free)


func _show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.show()
	# Shrink to the new text now so the pivot is the panel's real centre.
	_banner.reset_size()
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2.ZERO
	var tween: Tween = _banner.create_tween()
	tween.tween_property(_banner, "scale", Vector2.ONE, BANNER_POP_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- UI construction ---------------------------------------------------------

func _build_ui() -> void:
	var background: MemoryBackground = MemoryBackground.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, SCREEN_MARGIN)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	margin.add_child(column)
	column.add_child(_build_top_row())

	_star_meter = MemoryStarMeter.new()
	_star_meter.thresholds = MemoryRules.STAR_THRESHOLDS
	column.add_child(_star_meter)

	# A plain Control (not a container) so card positions and tweens are ours.
	_card_area = Control.new()
	_card_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_area.resized.connect(_layout_cards)
	column.add_child(_card_area)

	_fx_layer = Control.new()
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.z_index = FX_Z_INDEX
	add_child(_fx_layer)

	# Cleared / time-up banner: a theme panel centred over the board.
	var banner_centre: CenterContainer = CenterContainer.new()
	banner_centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(banner_centre)
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.hide()
	banner_centre.add_child(_banner)
	_banner_label = Label.new()
	_banner_label.add_theme_font_size_override("font_size", BANNER_FONT_SIZE)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)


func _build_top_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = TOP_ROW_HEIGHT

	_timer_label = _make_label(TIMER_FONT_SIZE, HUD_TEXT_COLOUR)
	_timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_timer_label)

	_score_label = _make_label(HUD_FONT_SIZE, HUD_TEXT_COLOUR)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_score_label)

	_board_label = _make_label(HUD_FONT_SIZE, HUD_TEXT_COLOUR)
	_board_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_board_label)

	var pause_room: Control = Control.new()
	pause_room.custom_minimum_size.x = PAUSE_BUTTON_ROOM
	row.add_child(pause_room)
	return row


func _make_label(font_size: int, colour: Color) -> Label:
	var label: Label = Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", TEXT_OUTLINE_COLOUR)
	label.add_theme_constant_override("outline_size", TEXT_OUTLINE_SIZE)
	return label
