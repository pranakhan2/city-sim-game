## "Foundation Fit" - the Builder's Yard block puzzle (root of blocks.tscn).
##
## Drag building-material pieces from the tray onto the foundation. Filling a
## whole row or column clears it; several lines at once and clears in quick
## succession score combos, and lines through a blueprint mark pay a bonus.
## A new tray of three is dealt when all three are placed. The round ends
## after [constant BlocksTuning.PLACEMENTS_PER_ROUND] placements or when no
## tray piece fits; the score then goes to [method MinigameBase.finish],
## which rates it against [constant BlocksTuning.STAR_THRESHOLDS] and pays
## out materials.
##
## Who does what:
## - [BlocksBoard] / [BlocksRound]: the rules (no nodes, tests/test_blocks.gd).
## - [BlocksBoardView]: the foundation, ghost preview and clear animations.
## - [BlocksTrayView]: the tray and where drags start (input lives there).
## - This script: HUD, layout (landscape and portrait) and the drag flow:
##   the piece floats above the pointer, snaps to the nearest grid spot, and
##   on release is either placed or flies back to the tray.
extends MinigameBase

## Sandy builder's-yard ground behind everything.
const BACKGROUND_COLOUR: Color = Color(0.91, 0.84, 0.69)

## Margin around the whole layout.
const SCREEN_MARGIN: int = 24

## In portrait, room at the top so the shared pause button (top-right) does
## not cover the HUD.
const PORTRAIT_TOP_MARGIN: int = 104

## In landscape the tray runs down the right edge; this keeps its top slot
## clear of the pause button.
const LANDSCAPE_TRAY_TOP_MARGIN: int = 88

## Gap between the HUD, the board and the tray.
const LAYOUT_SPACING: int = 20

## Width of the HUD column in landscape.
const LANDSCAPE_HUD_WIDTH: float = 320.0

## Share of the play area given to the board versus the tray.
const BOARD_STRETCH_RATIO: float = 3.0
const TRAY_STRETCH_RATIO: float = 1.0

## Gap between HUD rows.
const HUD_ROW_SPACING: int = 10

## Font size of the big score / placements numbers.
const BIG_NUMBER_FONT_SIZE: int = 52

## Normal and "few left" colours of the HUD numbers.
const NUMBER_COLOUR: Color = Color(0.3, 0.2, 0.1)
const LOW_PLACEMENTS_COLOUR: Color = Color(0.86, 0.36, 0.2)

## Colour of the combo streak line.
const STREAK_COLOUR: Color = Color(0.85, 0.45, 0.1)

## Room kept for two lines of streak text, so the HUD does not jump when it changes.
const STREAK_LABEL_MIN_HEIGHT: float = 64.0

## "Few placements left" warning starts at this many.
const LOW_PLACEMENTS_WARNING: int = 5

## The dragged piece floats this many board cells above the pointer, so a
## finger never hides it (the same on desktop, so both feel alike).
const DRAG_LIFT_CELLS: float = 1.2

## Time for a picked-up piece to grow from tray size to board size.
const PICKUP_TIME: float = 0.1

## Time for a dropped piece that did not fit to fly back to the tray.
const RETURN_TIME: float = 0.18

## Score counter roll-up time after each placement.
const SCORE_ROLL_TIME: float = 0.4

## Scale bump of the placements counter when one is spent, and its time.
const COUNTER_BUMP_SCALE: float = 1.25
const COUNTER_BUMP_TIME: float = 0.18

## Pause after the last placement before the results panel appears, so the
## final clear and the "round over" banner can be seen.
const FINISH_DELAY: float = 1.3

## Banner when the round ends early because nothing fits.
const OUT_OF_ROOM_TEXT: String = "Out of room!"

## Banner when every placement has been used.
const ALL_PLACED_TEXT: String = "Job done!"

var _round: BlocksRound
var _margin: MarginContainer
var _layout: BoxContainer
var _play_box: BoxContainer
var _tray_margin: MarginContainer
var _hud_panel: PanelContainer
var _board_view: BlocksBoardView
var _tray_view: BlocksTrayView
var _drag_layer: Control
var _title_label: Label
var _score_label: Label
var _placements_label: Label
var _streak_label: Label
var _star_meter: BlocksStarMeter
var _drag_sprite: BlocksPieceSprite = null
var _drag_slot: int = -1
## Where the dragged piece would land: one origin cell, or empty for "nowhere".
var _drag_target: Array[Vector2i] = []
## Bumped whenever a round starts or stops; a delayed finish that sees a
## different value knows its round is gone.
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
	return BlocksTuning.STAR_THRESHOLDS


## The round's score so far (shown by the debug panel).
func get_current_score() -> int:
	return _round.score if _round != null else -1


func _start_game() -> void:
	_flow_token += 1
	_end_drag_immediately()
	_round = BlocksRound.new()
	_round.start()
	_board_view.set_board(_round.board)
	_tray_view.input_enabled = true
	_tray_view.set_tray(_round.tray, _usable_slots(), true)
	_star_meter.setup(get_star_thresholds())
	_displayed_score = 0.0
	_update_placements_label(false)
	_update_streak_label()


func _stop_game() -> void:
	_flow_token += 1
	_tray_view.input_enabled = false
	_tray_view.cancel_drag()
	_end_drag_immediately()


# --- Drag flow ---------------------------------------------------------------------

func _on_drag_started(slot: int, global_position: Vector2) -> void:
	if not is_round_active or _round.tray[slot] == null:
		return
	_end_drag_immediately()
	_drag_slot = slot
	_tray_view.set_slot_hidden(slot, true)
	AudioManager.play("piece_pickup")
	_drag_sprite = BlocksPieceSprite.new()
	_drag_sprite.piece = _round.tray[slot]
	_drag_sprite.cell_size = _board_cell_in_drag_layer()
	_drag_layer.add_child(_drag_sprite)
	# Start at tray size and grow, so the pick-up reads as lifting the piece.
	_drag_sprite.scale = Vector2.ONE * (_tray_view.get_global_cell_pixels(slot) / _board_view.get_global_cell_pixels())
	_drag_sprite.create_tween().tween_property(_drag_sprite, "scale", Vector2.ONE, PICKUP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_update_drag(global_position)


func _on_drag_moved(global_position: Vector2) -> void:
	if _drag_sprite != null:
		_update_drag(global_position)


func _on_drag_released(global_position: Vector2) -> void:
	if _drag_sprite == null:
		return
	_update_drag(global_position)
	if _drag_target.is_empty() or not is_round_active:
		_return_dragged_piece()
	else:
		_place_dragged_piece(_drag_target[0])


func _on_drag_cancelled() -> void:
	if _drag_sprite != null:
		_return_dragged_piece()


## Moves the floating piece above [param global_position] and updates the
## ghost to the grid spot it would snap to.
func _update_drag(global_position: Vector2) -> void:
	var piece_size: Vector2 = BlocksPieceSprite.pixel_size(_drag_sprite.piece, _drag_sprite.cell_size)
	var lift: float = DRAG_LIFT_CELLS * _drag_sprite.cell_size
	var pointer: Vector2 = _drag_layer.get_global_transform().affine_inverse() * global_position
	# The sprite's position is the piece centre: put the piece's bottom edge
	# a little above the pointer.
	_drag_sprite.position = pointer - Vector2(0.0, piece_size.y / 2.0 + lift)
	var top_left_global: Vector2 = _drag_layer.get_global_transform() * (_drag_sprite.position - piece_size / 2.0)
	var origin: Vector2i = _board_view.nearest_origin(top_left_global)
	if _round.can_place(_drag_slot, origin):
		if _drag_target.is_empty() or _drag_target[0] != origin:
			_drag_target = [origin]
			var clears: Dictionary = _round.board.preview_clears(_round.tray[_drag_slot], origin)
			_board_view.show_ghost(_round.tray[_drag_slot], origin, clears["rows"], clears["columns"])
	elif not _drag_target.is_empty():
		_drag_target = []
		_board_view.clear_ghost()


func _place_dragged_piece(origin: Vector2i) -> void:
	var slot: int = _drag_slot
	_end_drag_immediately()
	var outcome: Dictionary = _round.place(slot, origin)
	if outcome.is_empty():
		return
	AudioManager.play("piece_placed")
	if outcome["result"].line_count() > 0: AudioManager.play_combo("line_clear", outcome["result"].line_count() - 1)
	_board_view.play_placement(outcome["result"], outcome["score"], outcome["new_blueprints"])
	_tray_view.set_tray(_round.tray, _usable_slots(), bool(outcome["dealt"]))
	_update_score()
	_update_placements_label(true)
	_update_streak_label()
	if _round.is_over():
		_end_round()


## Flies the floating piece back to its tray slot, then shows it there again.
func _return_dragged_piece() -> void:
	var sprite: BlocksPieceSprite = _drag_sprite
	var slot: int = _drag_slot
	_drag_sprite = null
	_drag_slot = -1
	_drag_target = []
	_board_view.clear_ghost()
	var home: Vector2 = _drag_layer.get_global_transform().affine_inverse() * _tray_view.slot_centre_global(slot)
	var tray_scale: float = _tray_view.get_global_cell_pixels(slot) / _board_view.get_global_cell_pixels()
	var tween: Tween = sprite.create_tween().set_parallel(true)
	tween.tween_property(sprite, "position", home, RETURN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector2.ONE * tray_scale, RETURN_TIME)
	tween.chain().tween_callback(func() -> void:
		sprite.queue_free()
		_tray_view.set_slot_hidden(slot, false))


## Drops any floating piece and ghost without animation (placement, new round).
func _end_drag_immediately() -> void:
	if _drag_sprite != null:
		_drag_sprite.queue_free()
		_drag_sprite = null
	if _drag_slot != -1:
		_tray_view.set_slot_hidden(_drag_slot, false)
	_drag_slot = -1
	_drag_target = []
	_board_view.clear_ghost()


func _end_round() -> void:
	_tray_view.input_enabled = false
	var token: int = _flow_token
	_board_view.show_banner(ALL_PLACED_TEXT if _round.placements_left <= 0 else OUT_OF_ROOM_TEXT)
	# Pausable timer: the results wait while the pause menu is open.
	await get_tree().create_timer(FINISH_DELAY, false).timeout
	if token == _flow_token:
		finish(_round.score)


func _usable_slots() -> Array[bool]:
	var usable: Array[bool] = []
	for slot: int in _round.tray.size():
		usable.append(_round.tray_piece_fits(slot))
	return usable


func _board_cell_in_drag_layer() -> float:
	return _board_view.get_global_cell_pixels() / _drag_layer.get_global_transform().get_scale().x


# --- HUD ---------------------------------------------------------------------------

func _update_score() -> void:
	_star_meter.set_score(_round.score)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_displayed_score", float(_round.score), SCORE_ROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_placements_label(animate: bool) -> void:
	_placements_label.text = str(_round.placements_left)
	var low: bool = _round.placements_left <= LOW_PLACEMENTS_WARNING
	_placements_label.add_theme_color_override("font_color", LOW_PLACEMENTS_COLOUR if low else NUMBER_COLOUR)
	if animate:
		_placements_label.pivot_offset = _placements_label.size / 2.0
		_placements_label.scale = Vector2.ONE * COUNTER_BUMP_SCALE
		create_tween().tween_property(_placements_label, "scale", Vector2.ONE, COUNTER_BUMP_TIME).set_trans(Tween.TRANS_BACK)


func _update_streak_label() -> void:
	if _round.streak >= 2:
		_streak_label.text = "Streak %d: next clear x%s" % [_round.streak, _format_percent(BlocksRound.combo_percent(_round.streak + 1))]
	elif _round.streak == 1:
		_streak_label.text = "Clear again for a combo!"
	else:
		_streak_label.text = " "  # keeps the row's height so the HUD does not jump


static func _format_percent(percent: int) -> String:
	if percent % 100 == 0:
		return str(percent / 100)
	return "%.1f" % (float(percent) / 100.0)


# --- Layout ------------------------------------------------------------------------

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
	_layout.add_child(_build_hud())

	_play_box = BoxContainer.new()
	_play_box.add_theme_constant_override("separation", LAYOUT_SPACING)
	_play_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_play_box)

	_board_view = BlocksBoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_stretch_ratio = BOARD_STRETCH_RATIO
	_board_view.resized.connect(_on_board_resized)
	_play_box.add_child(_board_view)

	_tray_margin = MarginContainer.new()
	_tray_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tray_margin.size_flags_stretch_ratio = TRAY_STRETCH_RATIO
	_tray_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_box.add_child(_tray_margin)

	_tray_view = BlocksTrayView.new()
	_tray_view.drag_started.connect(_on_drag_started)
	_tray_view.drag_moved.connect(_on_drag_moved)
	_tray_view.drag_released.connect(_on_drag_released)
	_tray_view.drag_cancelled.connect(_on_drag_cancelled)
	_tray_margin.add_child(_tray_view)

	# Top-most layer for the floating piece, above the HUD and the tray.
	_drag_layer = Control.new()
	_drag_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drag_layer)


func _build_hud() -> Control:
	_hud_panel = PanelContainer.new()
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", HUD_ROW_SPACING)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud_panel.add_child(rows)

	_title_label = Label.new()
	var title: Label = _title_label
	title.text = display_title if not display_title.is_empty() else "Foundation Fit"
	title.theme_type_variation = &"HeaderMedium"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var counters: HBoxContainer = HBoxContainer.new()
	counters.alignment = BoxContainer.ALIGNMENT_CENTER
	counters.add_theme_constant_override("separation", LAYOUT_SPACING * 2)
	rows.add_child(counters)
	_score_label = _add_counter(counters, "Score")
	_placements_label = _add_counter(counters, "Pieces left")

	_star_meter = BlocksStarMeter.new()
	rows.add_child(_star_meter)

	var thresholds: Array[int] = get_star_thresholds()
	rows.add_child(_make_caption("More stars at %s and %s" % [Hud.format_amount(thresholds[1]), Hud.format_amount(thresholds[2])]))
	rows.add_child(_make_caption("Fill rows and columns to clear them. Blueprints pay +%d!" % BlocksTuning.BLUEPRINT_POINTS))

	_streak_label = _make_caption(" ")
	_streak_label.add_theme_color_override("font_color", STREAK_COLOUR)
	_streak_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rows.add_child(_streak_label)
	return _hud_panel


func _make_caption(text: String) -> Label:
	var caption: Label = Label.new()
	caption.text = text
	caption.theme_type_variation = &"Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return caption


## Adds a captioned big-number column to [param parent]; returns the number label.
func _add_counter(parent: Control, caption_text: String) -> Label:
	var column: VBoxContainer = VBoxContainer.new()
	parent.add_child(column)
	var caption: Label = _make_caption(caption_text)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(caption)
	var number: Label = Label.new()
	number.text = "0"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", BIG_NUMBER_FONT_SIZE)
	number.add_theme_color_override("font_color", NUMBER_COLOUR)
	column.add_child(number)
	return number


func _on_board_resized() -> void:
	# Tray pieces are sized relative to board cells (in the tray's own pixels).
	var board_to_tray: float = _board_view.get_global_transform().get_scale().x / _tray_view.get_global_transform().get_scale().x
	_tray_view.board_cell_pixels = _board_view.get_cell_pixels() * board_to_tray


## Landscape: HUD column | board | tray column (top slot below the pause button).
## Portrait: HUD across the top (below the pause button), board, tray row.
func _update_layout() -> void:
	var portrait: bool = size.y > size.x
	_layout.vertical = portrait
	_play_box.vertical = portrait
	_margin.add_theme_constant_override("margin_left", UiScaleRules.play_side_margin(size, SCREEN_MARGIN))
	_margin.add_theme_constant_override("margin_right", UiScaleRules.play_side_margin(size, SCREEN_MARGIN))
	_margin.add_theme_constant_override("margin_bottom", SCREEN_MARGIN)
	_margin.add_theme_constant_override("margin_top", PORTRAIT_TOP_MARGIN if portrait else SCREEN_MARGIN)
	_tray_margin.add_theme_constant_override("margin_top", 0 if portrait else LANDSCAPE_TRAY_TOP_MARGIN)
	# Portrait screens are short on height: the board matters more than the
	# title, which the pause menu and results panel show anyway.
	_title_label.visible = not portrait
	# The narrow landscape column wraps the streak text onto two lines.
	_streak_label.custom_minimum_size.y = 0.0 if portrait else STREAK_LABEL_MIN_HEIGHT
	_hud_panel.custom_minimum_size = Vector2(0.0, 0.0) if portrait else Vector2(LANDSCAPE_HUD_WIDTH, 0.0)
	_hud_panel.size_flags_vertical = Control.SIZE_FILL if portrait else Control.SIZE_SHRINK_CENTER
