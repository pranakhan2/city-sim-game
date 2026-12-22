## "Café Match" - the café's Match-3 mini-game (root of match3.tscn).
##
## Swap neighbouring treats to line up three or more of a kind. Bigger
## matches bake special treats; chain reactions raise a combo multiplier.
## A round is [constant Match3Tuning.MOVES_PER_ROUND] swaps; when they are
## used up the score is handed to [method MinigameBase.finish], which rates it
## against [constant Match3Tuning.STAR_THRESHOLDS] and pays out supplies.
##
## Who does what:
## - [Match3Board]: grid rules (no nodes, tested in tests/test_match3.gd).
## - [Match3Round]: moves, score and combo maths.
## - [Match3BoardView]: drawing, input and animation.
## - This script: HUD, layout (landscape and portrait) and the turn flow that
##   ties them together, awaiting each animation before applying the next rule.
extends MinigameBase

## Warm café wall colour behind everything.
const BACKGROUND_COLOUR: Color = Color(0.98, 0.86, 0.72)

## Margin around the whole layout.
const SCREEN_MARGIN: int = 24

## In portrait, extra room at the top so the shared pause button (top-right)
## does not cover the HUD.
const PORTRAIT_TOP_MARGIN: int = 104

## In landscape, room right of the board so the pause button never sits on
## it (squarish screens like tablets let the board reach the corner).
const LANDSCAPE_RIGHT_MARGIN: int = 104

## Gap between the HUD panel and the board.
const LAYOUT_SPACING: int = 24

## Width of the HUD column in landscape.
const LANDSCAPE_HUD_WIDTH: float = 340.0

## Gap between HUD rows.
const HUD_ROW_SPACING: int = 12

## Font size of the big score / moves numbers.
const BIG_NUMBER_FONT_SIZE: int = 56

## Moves count turns this colour when few are left.
const LOW_MOVES_COLOUR: Color = Color(0.86, 0.36, 0.2)

## Normal colour of the HUD numbers.
const NUMBER_COLOUR: Color = Color(0.3, 0.18, 0.12)

## "Few moves left" warning starts at this many moves.
const LOW_MOVES_WARNING: int = 5

## Score counter roll-up time after each clear.
const SCORE_ROLL_TIME: float = 0.4

## Scale bump of the moves counter when a move is spent.
const MOVES_BUMP_SCALE: float = 1.25

## Time of that bump.
const MOVES_BUMP_TIME: float = 0.18

## Seconds without input before the hint pulse appears.
const HINT_DELAY: float = 5.0

## Pause after the last move settles before the results panel appears.
const FINISH_DELAY: float = 0.7

var _board: Match3Board
var _round: Match3Round = Match3Round.new()
var _board_view: Match3BoardView
var _layout: BoxContainer
var _margin: MarginContainer
var _hud_panel: PanelContainer
var _score_label: Label
var _moves_label: Label
var _star_bar: Match3StarBar
var _busy: bool = false
var _idle_time: float = 0.0
var _hint_visible: bool = false
## Bumped whenever a round starts or stops; a running turn flow that sees a
## different value after an await knows its round is gone and stops.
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


func _process(delta: float) -> void:
	if not is_round_active or _busy or _hint_visible:
		return
	_idle_time += delta
	if _idle_time >= HINT_DELAY:
		_show_hint()


func get_star_thresholds() -> Array[int]:
	return Match3Tuning.STAR_THRESHOLDS


## The round's score so far (shown by the debug panel).
func get_current_score() -> int:
	return _round.score


func _start_game() -> void:
	_flow_token += 1
	var token: int = _flow_token
	_board = Match3Board.new()
	_board.generate()
	_round.start()
	_star_bar.setup(get_star_thresholds())
	_displayed_score = 0.0
	_update_moves_label(false)
	_reset_idle()
	_set_busy(true)
	await _board_view.build_from_board(_board)
	if token == _flow_token:
		_set_busy(false)


func _stop_game() -> void:
	_flow_token += 1
	_set_busy(true)
	_board_view.clear_hint()
	_board_view.clear_selection()


# --- Turn flow -----------------------------------------------------------------

func _on_swap_requested(from_cell: Vector2i, to_cell: Vector2i) -> void:
	if _busy or not is_round_active:
		return
	_reset_idle()
	_set_busy(true)
	var token: int = _flow_token
	await _play_turn(from_cell, to_cell, token)
	if token != _flow_token:
		return
	if _round.is_over():
		await get_tree().create_timer(FINISH_DELAY, false).timeout
		if token == _flow_token:
			finish(_round.score)
		return
	_set_busy(false)


## One player swap and everything it sets off. Returns early if the round
## was quit or restarted part-way (token changed).
func _play_turn(from_cell: Vector2i, to_cell: Vector2i, token: int) -> void:
	var id_from: int = _board.get_piece(from_cell).id
	var id_to: int = _board.get_piece(to_cell).id
	if not _board.swap(from_cell, to_cell):
		AudioManager.play("invalid_move")
		await _board_view.animate_invalid_swap(id_from, id_to, from_cell, to_cell)
		return
	AudioManager.play("swap")
	await _board_view.animate_swap(id_from, id_to, from_cell, to_cell)
	if token != _flow_token:
		return
	_round.use_move()
	_update_moves_label(true)

	var cascade_index: int = 0
	var step: Match3Board.StepResult = _board.resolve_step()
	while step != null:
		var points: int = _round.score_step(step, cascade_index)
		_update_score()
		AudioManager.play_combo("match_pop", cascade_index)
		await _board_view.animate_step(step, points, Match3Round.combo_multiplier(cascade_index))
		if token != _flow_token:
			return
		cascade_index += 1
		step = _board.resolve_step()

	if not _board.has_valid_move():
		await _board_view.animate_shuffle(_board.shuffle())


# --- Hint ----------------------------------------------------------------------

func _show_hint() -> void:
	var move: Array[Vector2i] = _board.find_valid_move()
	if move.is_empty():
		return
	_hint_visible = true
	_board_view.show_hint(_board.get_piece(move[0]).id, _board.get_piece(move[1]).id)


func _reset_idle() -> void:
	_idle_time = 0.0
	if _hint_visible:
		_hint_visible = false
		_board_view.clear_hint()


func _set_busy(busy: bool) -> void:
	_busy = busy
	_board_view.input_enabled = not busy
	if busy:
		_reset_idle()


# --- HUD -----------------------------------------------------------------------

func _update_score() -> void:
	_star_bar.set_score(_round.score)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_displayed_score", float(_round.score), SCORE_ROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_moves_label(animate: bool) -> void:
	_moves_label.text = str(_round.moves_left)
	var low: bool = _round.moves_left <= LOW_MOVES_WARNING
	_moves_label.add_theme_color_override("font_color", LOW_MOVES_COLOUR if low else NUMBER_COLOUR)
	if animate:
		_moves_label.pivot_offset = _moves_label.size / 2.0
		_moves_label.scale = Vector2.ONE * MOVES_BUMP_SCALE
		create_tween().tween_property(_moves_label, "scale", Vector2.ONE, MOVES_BUMP_TIME).set_trans(Tween.TRANS_BACK)


# --- Layout --------------------------------------------------------------------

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

	_board_view = Match3BoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.swap_requested.connect(_on_swap_requested)
	_board_view.player_interacted.connect(_reset_idle)
	_layout.add_child(_board_view)


func _build_hud() -> Control:
	_hud_panel = PanelContainer.new()
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", HUD_ROW_SPACING)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud_panel.add_child(rows)

	var title: Label = Label.new()
	title.text = display_title if not display_title.is_empty() else "Café Match"
	title.theme_type_variation = &"HeaderMedium"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var counters: HBoxContainer = HBoxContainer.new()
	counters.alignment = BoxContainer.ALIGNMENT_CENTER
	counters.add_theme_constant_override("separation", LAYOUT_SPACING * 2)
	rows.add_child(counters)
	_score_label = _add_counter(counters, "Score")
	_moves_label = _add_counter(counters, "Moves")

	_star_bar = Match3StarBar.new()
	rows.add_child(_star_bar)

	var goal: Label = Label.new()
	goal.theme_type_variation = &"Caption"
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var thresholds: Array[int] = get_star_thresholds()
	goal.text = "2 stars at %s\n3 stars at %s" % [Hud.format_amount(thresholds[1]), Hud.format_amount(thresholds[2])]
	rows.add_child(goal)
	return _hud_panel


## Adds a captioned big-number column to [param parent]; returns the number label.
func _add_counter(parent: Control, caption_text: String) -> Label:
	var column: VBoxContainer = VBoxContainer.new()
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


## Landscape: HUD column on the left, board filling the rest.
## Portrait: HUD across the top (below the pause button), board underneath.
func _update_layout() -> void:
	var portrait: bool = size.y > size.x
	_layout.vertical = portrait
	_margin.add_theme_constant_override("margin_left", UiScaleRules.play_side_margin(size, SCREEN_MARGIN))
	_margin.add_theme_constant_override("margin_right", UiScaleRules.play_side_margin(size, SCREEN_MARGIN if portrait else LANDSCAPE_RIGHT_MARGIN))
	_margin.add_theme_constant_override("margin_bottom", SCREEN_MARGIN)
	_margin.add_theme_constant_override("margin_top", PORTRAIT_TOP_MARGIN if portrait else SCREEN_MARGIN)
	_hud_panel.custom_minimum_size = Vector2(0.0, 0.0) if portrait else Vector2(LANDSCAPE_HUD_WIDTH, 0.0)
	_hud_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER if not portrait else Control.SIZE_FILL
