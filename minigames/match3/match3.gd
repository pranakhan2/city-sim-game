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

## Gap between the HUD panel and the board (points).
const LAYOUT_GAP: float = 14.0

## "Few moves left" warning starts at this many moves.
const LOW_MOVES_WARNING: int = 5

## Score counter roll-up time after each clear.
const SCORE_ROLL_TIME: float = 0.4

## Seconds without input before the hint pulse appears.
const HINT_DELAY: float = 5.0

## Pause after the last move settles before the results panel appears.
const FINISH_DELAY: float = 0.7

var _board: Match3Board
var _round: Match3Round = Match3Round.new()
var _board_view: Match3BoardView
var _layout: BoxContainer
var _margin: MarginContainer
var _hud: MinigameHud
var _score_label: Label
var _moves_label: Label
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
	_hud.meter.setup(get_star_thresholds())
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
	_hud.meter.set_score(_round.score)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_displayed_score", float(_round.score), SCORE_ROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_moves_label(animate: bool) -> void:
	_moves_label.text = str(_round.moves_left)
	MinigameHud.set_low(_moves_label, _round.moves_left <= LOW_MOVES_WARNING)
	if animate:
		MinigameHud.bump(_moves_label)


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
	_layout.add_theme_constant_override("separation", UiStyle.pxi(LAYOUT_GAP))
	_margin.add_child(_layout)

	_hud = MinigameHud.new(MinigameHud.Shape.SIGN, _resolved_title(), get_star_thresholds())
	_score_label = _hud.add_counter("Score", "88,888")
	_moves_label = _hud.add_counter("Moves", "88")
	_layout.add_child(_hud)

	_board_view = Match3BoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.swap_requested.connect(_on_swap_requested)
	_board_view.player_interacted.connect(_reset_idle)
	_layout.add_child(_board_view)


## Landscape: HUD column on the left, board filling the rest.
## Portrait: HUD across the top (below the pause button), board underneath.
func _update_layout() -> void:
	var portrait: bool = size.y > size.x
	_layout.vertical = portrait
	MinigameHud.fit_margins(_margin, size, true)
	_hud.fit(portrait)
