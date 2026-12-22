## "Tinker Bench" - the Workshop's merge puzzle (root of merge.tscn).
##
## Tap the supply crate for parts, drag two identical items together to
## craft the next tier (nail -> nut -> plank -> gear -> toolbox -> chair ->
## lamp -> cottage), and fill customer orders for big points before the
## customers lose patience. Space on the bench is limited, so merging is also
## how you make room. A round lasts [constant MergeTuning.ROUND_SECONDS];
## the score then goes to [method MinigameBase.finish], which rates it
## against [constant MergeTuning.STAR_THRESHOLDS] and pays out materials.
##
## Who does what:
## - [MergeBoard]: bench rules (no nodes, tested in tests/test_merge.gd).
## - [MergeRound]: clock, score and orders (no nodes, tested too).
## - [MergeBoardView]: bench drawing, drag input and item animation.
## - [MergeOrderCard], [MergeSupplyCrate], [MergeStarBar]: the widgets.
## - This script: HUD, layout (landscape and portrait) and the glue that
##   applies each player action to the rules and then tells the views.
##
## Input: every widget handles mouse events only - on touch screens Godot
## sends an emulated mouse event for each touch, so a gesture is handled
## exactly once. Tap-tap play works too: tap an item, then a matching item
## (merge), an empty cell (move) or an order card (deliver).
extends MinigameBase

## Workshop wall colour behind everything.
const BACKGROUND_COLOUR: Color = Color(0.9, 0.84, 0.76)

## Margin around the whole layout.
const SCREEN_MARGIN: int = 24

## In portrait, extra room at the top so the shared pause button (top-right)
## does not cover the HUD.
const PORTRAIT_TOP_MARGIN: int = 104

## In landscape, room above the order column for the pause button.
const PAUSE_BUTTON_ROOM: float = 80.0

## Gap between the big layout blocks, and between rows inside them.
const LAYOUT_SPACING: int = 20
const ROW_SPACING: int = 10

## Widths of the HUD column and the order column in landscape.
const LANDSCAPE_HUD_WIDTH: float = 330.0
const LANDSCAPE_SIDE_WIDTH: float = 250.0

## Supply crate size in portrait (wider so it is an easy target under the bench).
const PORTRAIT_CRATE_SIZE: Vector2 = Vector2(320.0, 110.0)

## Tallest the crate gets in landscape, so it stays crate-shaped on tablets.
const MAX_CRATE_HEIGHT: float = 230.0

## Font size of the big score / time numbers and their normal colour.
const BIG_NUMBER_FONT_SIZE: int = 48

## Fixed width of each counter column (fits scores up to "88,888"), so a
## growing score never pushes the layout (and the bench) sideways.
const COUNTER_WIDTH: float = 135.0
const NUMBER_COLOUR: Color = Color(0.3, 0.18, 0.12)

## The clock turns this colour and pulses with this many seconds left.
const LOW_TIME_COLOUR: Color = Color(0.84, 0.37, 0.0)
const LOW_TIME_SECONDS: float = 10.0
const LOW_TIME_PULSE_SCALE: float = 1.12

## Score counter roll-up time.
const SCORE_ROLL_TIME: float = 0.4

## Seconds without input before the hint pulse appears.
const HINT_DELAY: float = 4.0

## Pause after the round ends (banner) before the results panel appears.
const FINISH_DELAY: float = 1.2

## Shortest gap between two "bench full" banners, so tapping a full crate
## repeatedly does not stack messages.
const FULL_BANNER_COOLDOWN: float = 1.5

## Seconds per minute, for the clock display.
const SECONDS_PER_MINUTE: int = 60

var _board: MergeBoard
var _round: MergeRound = MergeRound.new()
var _board_view: MergeBoardView
var _crate: MergeSupplyCrate
var _order_cards: Array[MergeOrderCard] = []
var _orders_box: BoxContainer
var _side_column: VBoxContainer
var _side_header: Label
var _layout: BoxContainer
var _margin: MarginContainer
var _hud_panel: PanelContainer
var _how_to_label: Label
var _score_label: Label
var _time_label: Label
var _star_bar: MergeStarBar
var _portrait: bool = false
var _layout_built: bool = false
## True from the moment the clock runs out (or the bench locks up) until
## finish(); player actions are refused meanwhile.
var _ending: bool = false
var _idle_time: float = 0.0
var _hint_visible: bool = false
var _full_banner_cooldown: float = 0.0
## Bumped whenever a round starts or stops; a pending finish that sees a
## different value after its await knows its round is gone.
var _flow_token: int = 0
var _displayed_score: float = 0.0:
	set(value):
		_displayed_score = value
		if _score_label != null:
			_score_label.text = Hud.format_amount(int(value))


func _ready() -> void:
	_build_ui()
	resized.connect(_update_layout)
	_update_layout()


func get_star_thresholds() -> Array[int]:
	return MergeTuning.STAR_THRESHOLDS


## The round's score so far (shown by the debug panel).
func get_current_score() -> int:
	return _round.score


func _start_game() -> void:
	_flow_token += 1
	_ending = false
	_board = MergeBoard.new()
	for i: int in MergeTuning.STARTING_ITEMS:
		_board.spawn_supply()
	_round.start(_board)
	_board_view.build_from_board(_board)
	_board_view.input_enabled = true
	_star_bar.setup(get_star_thresholds())
	_displayed_score = 0.0
	for card: MergeOrderCard in _order_cards:
		card.show_order(_round.get_order(card.slot))
		card.play_arrived()
	_update_time_label()
	_reset_idle()


func _stop_game() -> void:
	_flow_token += 1
	_board_view.input_enabled = false
	_board_view.cancel_drag()
	_reset_idle()


func _process(delta: float) -> void:
	if not is_round_active or _ending or _board == null:
		return
	_full_banner_cooldown = maxf(0.0, _full_banner_cooldown - delta)
	_tick_orders(delta)
	_update_time_label()
	if _round.is_time_up():
		_end_round("Time's up!")
		return
	if not _hint_visible and not _board_view.is_dragging():
		_idle_time += delta
		if _idle_time >= HINT_DELAY:
			_show_hint()


# --- Player actions ------------------------------------------------------------

func _can_act() -> bool:
	return is_round_active and not _ending and _board != null


func _on_crate_pressed() -> void:
	if not _can_act():
		return
	_reset_idle()
	_board_view.clear_selection()
	var cell: Vector2i = _board.spawn_supply()
	if cell == MergeBoard.NO_CELL:
		_crate.play_refused()
		AudioManager.play("invalid_move")
		if _full_banner_cooldown <= 0.0:
			_board_view.show_banner("Bench full - merge to make room!")
			_full_banner_cooldown = FULL_BANNER_COOLDOWN
	else:
		_board_view.add_spawned(cell, _board.get_tier(cell), _crate.get_global_centre())
		_crate.play_dispense()
		AudioManager.play("item_spawn")
	_check_stuck()


func _on_item_dropped(from: Vector2i, global_point: Vector2) -> void:
	_reset_idle()
	if not _can_act():
		_board_view.snap_back(from)
		return
	var slot: int = _order_slot_at(global_point)
	if slot != MergeRound.NO_SLOT:
		_try_deliver(from, slot)
		return
	var target: Vector2i = _board_view.global_to_cell(global_point)
	if target == MergeBoard.NO_CELL or target == from:
		_board_view.snap_back(from)
	elif _board.can_merge(from, target):
		_do_merge(from, target)
	elif _board.move_or_swap(from, target):
		_board_view.apply_move(from, target)
	else:
		_board_view.snap_back(from)


func _on_cell_tapped(cell: Vector2i) -> void:
	_reset_idle()
	if not _can_act():
		return
	var selected: Vector2i = _board_view.get_selected()
	if cell == MergeBoard.NO_CELL or cell == selected:
		_board_view.clear_selection()
	elif selected == MergeBoard.NO_CELL:
		if _board.get_tier(cell) != MergeBoard.EMPTY:
			_board_view.set_selected(cell)
	elif _board.can_merge(selected, cell):
		_board_view.clear_selection()
		_do_merge(selected, cell)
	elif _board.is_empty(cell):
		_board_view.clear_selection()
		_board.move_or_swap(selected, cell)
		_board_view.apply_move(selected, cell)
	else:
		_board_view.set_selected(cell)


func _on_order_pressed(slot: int) -> void:
	_reset_idle()
	var selected: Vector2i = _board_view.get_selected()
	if not _can_act() or selected == MergeBoard.NO_CELL:
		return
	_board_view.clear_selection()
	_try_deliver(selected, slot)


func _do_merge(from: Vector2i, to: Vector2i) -> void:
	var new_tier: int = _board.merge(from, to)
	var points: int = _round.score_merge(new_tier)
	AudioManager.play_combo("merge", new_tier - 1)
	_board_view.apply_merge(from, to, new_tier, points)
	if new_tier >= MergeTuning.MAX_TIER:
		_board.remove(to)
		_board_view.apply_ship(to, _round.score_masterpiece())
		AudioManager.play("board_cleared")
	_update_score()
	_check_stuck()


func _try_deliver(cell: Vector2i, slot: int) -> void:
	var tier: int = _board.get_tier(cell)
	var points: int = _round.deliver(slot, tier)
	if points <= 0:
		_board_view.snap_back(cell)
		AudioManager.play("invalid_move")
		return
	_board.remove(cell)
	var card: MergeOrderCard = _order_cards[slot]
	_board_view.apply_delivery(cell, card.get_global_centre(), points)
	card.play_delivered()
	AudioManager.play("order_delivered")
	card.show_order(_round.get_order(slot))
	_update_score()
	_check_stuck()


## Ends the round early if nothing can be done (a guard: on the standard
## bench a full board always holds a pair, but the rules allow other sizes).
func _check_stuck() -> void:
	if _can_act() and not _round.has_any_move(_board):
		_end_round("Bench is stuck!")


func _end_round(message: String) -> void:
	_ending = true
	var token: int = _flow_token
	_board_view.input_enabled = false
	_board_view.cancel_drag()
	_reset_idle()
	_board_view.show_banner(message)
	await get_tree().create_timer(FINISH_DELAY, false).timeout
	if token == _flow_token:
		finish(_round.score)


# --- Orders --------------------------------------------------------------------

func _tick_orders(delta: float) -> void:
	var changes: MergeRound.TickResult = _round.tick(delta)
	for slot: int in changes.expired:
		_order_cards[slot].play_expired()
		AudioManager.play("order_expired")
	for slot: int in changes.arrived:
		_order_cards[slot].play_arrived()
	if not changes.expired.is_empty() or not changes.arrived.is_empty():
		_reset_idle()
	for card: MergeOrderCard in _order_cards:
		card.show_order(_round.get_order(card.slot))


## The order slot whose card is under [param global_point], or NO_SLOT.
func _order_slot_at(global_point: Vector2) -> int:
	for card: MergeOrderCard in _order_cards:
		if card.get_global_rect().has_point(global_point):
			return card.slot
	return MergeRound.NO_SLOT


func _on_drag_moved(from: Vector2i, _global_point: Vector2) -> void:
	_idle_time = 0.0
	# Light up every card that wants the held item, so delivering is obvious.
	var held_tier: int = _board.get_tier(from)
	for card: MergeOrderCard in _order_cards:
		card.drop_glow = card.get_wanted_tier() == held_tier


func _on_drag_finished() -> void:
	for card: MergeOrderCard in _order_cards:
		card.drop_glow = false


# --- Hint ----------------------------------------------------------------------

## Points at the most useful next action: a delivery, else a merge, else the crate.
func _show_hint() -> void:
	_hint_visible = true
	var delivery: Array = _round.find_delivery(_board)
	if not delivery.is_empty():
		var cells: Array[Vector2i] = [delivery[0]]
		_board_view.show_hint(cells)
		_order_cards[int(delivery[1])].hint_glow = true
		return
	var pair: Array[Vector2i] = _board.find_merge_pair()
	if not pair.is_empty():
		_board_view.show_hint(pair)
	elif _board.has_empty_cell():
		_crate.hint_glow = true


func _reset_idle() -> void:
	_idle_time = 0.0
	if not _hint_visible:
		return
	_hint_visible = false
	_board_view.clear_hint()
	_crate.hint_glow = false
	for card: MergeOrderCard in _order_cards:
		card.hint_glow = false


# --- HUD -----------------------------------------------------------------------

func _update_score() -> void:
	_star_bar.set_score(_round.score)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_displayed_score", float(_round.score), SCORE_ROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_time_label() -> void:
	var seconds: int = ceili(_round.time_left)
	_time_label.text = "%d:%02d" % [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]
	var low: bool = _round.time_left <= LOW_TIME_SECONDS
	AudioManager.play_countdown_tick(_round.time_left, LOW_TIME_SECONDS)
	_time_label.add_theme_color_override("font_color", LOW_TIME_COLOUR if low else NUMBER_COLOUR)
	_time_label.pivot_offset = _time_label.size / 2.0
	# Pulse once per second while time is short.
	var pulse: float = fmod(_round.time_left, 1.0) if low else 0.0
	_time_label.scale = Vector2.ONE * lerpf(1.0, LOW_TIME_PULSE_SCALE, pulse)


# --- Building the UI -------------------------------------------------------------

func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND_COLOUR
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_layout = BoxContainer.new()
	_layout.add_theme_constant_override("separation", LAYOUT_SPACING)
	_margin.add_child(_layout)

	_hud_panel = _build_hud()

	_board_view = MergeBoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.item_dropped.connect(_on_item_dropped)
	_board_view.cell_tapped.connect(_on_cell_tapped)
	_board_view.drag_moved.connect(_on_drag_moved)
	_board_view.drag_finished.connect(_on_drag_finished)
	_board_view.player_interacted.connect(_reset_idle)

	_orders_box = BoxContainer.new()
	_orders_box.add_theme_constant_override("separation", ROW_SPACING)
	for slot: int in MergeTuning.ORDER_SLOTS:
		var card: MergeOrderCard = MergeOrderCard.new()
		card.slot = slot
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_order_pressed)
		_orders_box.add_child(card)
		_order_cards.append(card)

	_crate = MergeSupplyCrate.new()
	_crate.pressed.connect(_on_crate_pressed)

	_side_column = VBoxContainer.new()
	_side_column.add_theme_constant_override("separation", ROW_SPACING)
	_side_header = Label.new()
	_side_header.text = "Orders"
	_side_header.theme_type_variation = &"HeaderMedium"
	_side_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_hud() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_SPACING)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(rows)

	var title: Label = Label.new()
	title.text = display_title if not display_title.is_empty() else "Tinker Bench"
	title.theme_type_variation = &"HeaderMedium"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var counters: HBoxContainer = HBoxContainer.new()
	counters.alignment = BoxContainer.ALIGNMENT_CENTER
	counters.add_theme_constant_override("separation", LAYOUT_SPACING)
	rows.add_child(counters)
	_score_label = _add_counter(counters, "Score")
	_time_label = _add_counter(counters, "Time")

	_star_bar = MergeStarBar.new()
	rows.add_child(_star_bar)

	var thresholds: Array[int] = get_star_thresholds()
	_how_to_label = Label.new()
	_how_to_label.theme_type_variation = &"Caption"
	_how_to_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_how_to_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_how_to_label.text = "Drag two matching parts together to craft the next one. Fill orders for big points!\n\n2 stars at %s\n3 stars at %s" % [
		Hud.format_amount(thresholds[1]), Hud.format_amount(thresholds[2])]
	rows.add_child(_how_to_label)
	return panel


## Adds a captioned big-number column to [param parent]; returns the number label.
func _add_counter(parent: Control, caption_text: String) -> Label:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(COUNTER_WIDTH, 0.0)
	parent.add_child(column)
	var caption: Label = Label.new()
	caption.text = caption_text
	caption.theme_type_variation = &"Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	var number: Label = Label.new()
	number.text = "0"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", BIG_NUMBER_FONT_SIZE)
	number.add_theme_color_override("font_color", NUMBER_COLOUR)
	column.add_child(number)
	return number


# --- Layout --------------------------------------------------------------------

## Landscape: HUD column | bench | orders + crate column (below the pause button).
## Portrait: HUD on top (below the pause button), orders in a row, bench, crate.
## The blocks are re-parented only when the orientation actually flips.
func _update_layout() -> void:
	var portrait: bool = size.y > size.x
	_margin.add_theme_constant_override("margin_left", UiScaleRules.play_side_margin(size, SCREEN_MARGIN))
	_margin.add_theme_constant_override("margin_right", UiScaleRules.play_side_margin(size, SCREEN_MARGIN))
	if _layout_built and portrait == _portrait:
		if not portrait:
			_fit_crate()
		return
	_layout_built = true
	_portrait = portrait
	if _board_view != null:
		_board_view.cancel_drag()
	for node: Control in [_hud_panel, _board_view, _side_column, _orders_box, _crate, _side_header]:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)

	_layout.vertical = portrait
	_orders_box.vertical = not portrait
	_margin.add_theme_constant_override("margin_bottom", SCREEN_MARGIN)
	_margin.add_theme_constant_override("margin_top", PORTRAIT_TOP_MARGIN if portrait else SCREEN_MARGIN)
	_how_to_label.visible = not portrait
	_hud_panel.size_flags_vertical = Control.SIZE_FILL if portrait else Control.SIZE_SHRINK_CENTER

	if portrait:
		_hud_panel.custom_minimum_size = Vector2.ZERO
		_crate.custom_minimum_size = PORTRAIT_CRATE_SIZE
		_crate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_crate.size_flags_vertical = Control.SIZE_FILL
		for child: Control in [_hud_panel, _orders_box, _board_view, _crate]:
			_layout.add_child(child)
	else:
		_hud_panel.custom_minimum_size = Vector2(LANDSCAPE_HUD_WIDTH, 0.0)
		_side_column.custom_minimum_size = Vector2(LANDSCAPE_SIDE_WIDTH, 0.0)
		_crate.size_flags_horizontal = Control.SIZE_FILL
		_fit_crate()
		var pause_room: Control = _side_column.get_node_or_null("PauseRoom")
		if pause_room == null:
			pause_room = Control.new()
			pause_room.name = "PauseRoom"
			pause_room.custom_minimum_size = Vector2(0.0, PAUSE_BUTTON_ROOM)
			pause_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_side_column.add_child(pause_room)
		for child: Control in [_side_header, _orders_box, _crate]:
			_side_column.add_child(child)
		for child: Control in [_hud_panel, _board_view, _side_column]:
			_layout.add_child(child)


## Landscape: the crate fills the column below the orders on short screens
## and stops growing at [constant MAX_CRATE_HEIGHT] on tall ones.
func _fit_crate() -> void:
	var tall_screen: bool = size.y >= UiScale.ROOMY_SHORT_UNITS
	_crate.custom_minimum_size = Vector2(MergeSupplyCrate.MIN_CRATE_SIZE.x, MAX_CRATE_HEIGHT) if tall_screen else MergeSupplyCrate.MIN_CRATE_SIZE
	_crate.size_flags_vertical = Control.SIZE_FILL if tall_screen else Control.SIZE_EXPAND_FILL
