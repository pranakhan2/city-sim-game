## Gameplay tunables for "Foundation Fit" (the Builder's Yard block puzzle).
##
## Designers: everything that changes how a round plays or scores lives here -
## the foundation size, the piece library, scoring, blueprints and the star
## thresholds. Animation timings and colours live in the view scripts because
## they only affect feel, not balance.
class_name BlocksTuning
extends RefCounted

## Columns of the foundation grid.
const BOARD_WIDTH: int = 8

## Rows of the foundation grid.
const BOARD_HEIGHT: int = 8

## Pieces dealt into the tray at once. A new tray is dealt when all are placed.
const TRAY_SIZE: int = 3

## Placements per round. The round also ends early if no tray piece fits.
## Kept short and generous so a round lasts two to three minutes.
const PLACEMENTS_PER_ROUND: int = 30

# --- Scoring -------------------------------------------------------------------

## Points for every cell of a piece laid on the foundation.
const POINTS_PER_CELL_PLACED: int = 5

## Points for clearing one line. Clearing several lines in one placement pays
## the "triangle" of this value: 1 line = 1x, 2 lines = 3x, 3 lines = 6x ...
## so a big multi-line clear is always worth more than the same lines one by one.
const POINTS_PER_LINE: int = 100

## Each placement in an unbroken clearing streak adds this many percent to
## the multiplier on line and blueprint points (streak 1 = 100 %, 2 = 150 % ...).
const COMBO_STEP_PERCENT: int = 50

## Cap on the combo multiplier (percent) so one lucky streak cannot dwarf the round.
const MAX_COMBO_PERCENT: int = 300

## Placements that clear nothing which a streak survives before it resets.
## Filling a line usually takes a couple of pieces, so a strict "clear every
## time" rule would make combos feel out of reach for casual players.
const COMBO_GRACE_PLACEMENTS: int = 2

# --- Blueprints (the themed twist) -------------------------------------------

## Blueprint marks kept on the foundation. Clearing a line that runs through a
## covered blueprint pays [constant BLUEPRINT_POINTS]; a new mark is drawn
## afterwards, so the player keeps choosing which lines to build towards.
const BLUEPRINT_TARGET_COUNT: int = 2

## Bonus for each blueprint cleared (before the combo multiplier).
const BLUEPRINT_POINTS: int = 150

## Blueprints never appear closer than this to the board edge, measured in
## cells, so they sit where rows and columns cross (more ways to clear them).
const BLUEPRINT_EDGE_MARGIN: int = 1

# --- Piece library -----------------------------------------------------------

## Every piece shape, drawn as rows of text: "#" is a block, "." is a gap.
## Pieces keep the orientation shown here (no rotating), so mirrored and
## turned variants are listed separately. "weight" is how often the shape is
## dealt relative to the others; small pieces are common so the tray rarely
## locks up, big ones are rarer and score more.
const PIECE_LIBRARY: Array[Dictionary] = [
	{"name": "peg", "weight": 3, "rows": ["#"]},
	{"name": "pair_flat", "weight": 4, "rows": ["##"]},
	{"name": "pair_tall", "weight": 4, "rows": ["#", "#"]},
	{"name": "beam_3_flat", "weight": 5, "rows": ["###"]},
	{"name": "beam_3_tall", "weight": 5, "rows": ["#", "#", "#"]},
	{"name": "corner_3_a", "weight": 3, "rows": ["##", "#."]},
	{"name": "corner_3_b", "weight": 3, "rows": ["##", ".#"]},
	{"name": "corner_3_c", "weight": 3, "rows": ["#.", "##"]},
	{"name": "corner_3_d", "weight": 3, "rows": [".#", "##"]},
	{"name": "slab_2x2", "weight": 5, "rows": ["##", "##"]},
	{"name": "beam_4_flat", "weight": 3, "rows": ["####"]},
	{"name": "beam_4_tall", "weight": 3, "rows": ["#", "#", "#", "#"]},
	{"name": "bracket_a", "weight": 2, "rows": ["#..", "###"]},
	{"name": "bracket_b", "weight": 2, "rows": ["..#", "###"]},
	{"name": "bracket_c", "weight": 2, "rows": ["###", "#.."]},
	{"name": "bracket_d", "weight": 2, "rows": ["###", "..#"]},
	{"name": "post_a", "weight": 2, "rows": ["##", "#.", "#."]},
	{"name": "post_b", "weight": 2, "rows": ["##", ".#", ".#"]},
	{"name": "tee_down", "weight": 2, "rows": ["###", ".#."]},
	{"name": "tee_up", "weight": 2, "rows": [".#.", "###"]},
	{"name": "step_a", "weight": 1, "rows": ["##.", ".##"]},
	{"name": "step_b", "weight": 1, "rows": [".##", "##."]},
	{"name": "beam_5_flat", "weight": 1, "rows": ["#####"]},
	{"name": "beam_5_tall", "weight": 1, "rows": ["#", "#", "#", "#", "#"]},
	{"name": "big_corner_a", "weight": 1, "rows": ["###", "#..", "#.."]},
	{"name": "big_corner_b", "weight": 1, "rows": ["###", "..#", "..#"]},
	{"name": "big_corner_c", "weight": 1, "rows": ["#..", "#..", "###"]},
	{"name": "big_corner_d", "weight": 1, "rows": ["..#", "..#", "###"]},
]

## Number of building materials a piece can be made of (see [BlocksMaterialArt]).
## Purely cosmetic: any material fills a line.
const MATERIAL_COUNT: int = 6

# --- Stars ---------------------------------------------------------------------

## Minimum score for 1, 2 and 3 stars. One star is always earned for
## finishing (there are no failure states in this game).
## Tuning notes (300 simulated rounds each, December 2026): a player picking
## random legal placements scores a median of ~500 (90th percentile ~1,600)
## and usually runs out of room early; a player who always takes the
## placement that clears the most lines scores a median of ~2,300
## (25th percentile ~1,500, 75th ~2,900, best ~4,800). A person who also
## keeps space free and chases combos and blueprints does better still, so
## 2 stars comes with sensible line-building and 3 stars needs planning.
const STAR_THRESHOLDS: Array[int] = [0, 1500, 3000]
