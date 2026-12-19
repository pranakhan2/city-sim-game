## Gameplay tunables for "Café Match" (the Match-3 mini-game), in one place.
##
## Designers: everything that changes how a round plays or scores lives here.
## Animation timings live in [Match3BoardView] because they only affect feel,
## not balance. The star thresholds were tuned with a headless simulation of
## a random-but-sensible player (see the "Tuning notes" below).
class_name Match3Tuning
extends RefCounted

## Columns on the board.
const BOARD_WIDTH: int = 8

## Rows on the board.
const BOARD_HEIGHT: int = 8

## Number of different treats. Fewer kinds = more matches and cascades.
const PIECE_KINDS: int = 6

## Swaps the player gets per round. The round ends when they run out.
const MOVES_PER_ROUND: int = 20

## Points for every piece cleared, before the combo multiplier.
const POINTS_PER_PIECE: int = 10

## Extra points for creating each kind of special piece (keyed by
## [enum Match3Board.Special] value). Rewards planning, not just luck.
const SPECIAL_CREATION_BONUS: Dictionary = {
	Match3Board.Special.LINE_ROW: 40,
	Match3Board.Special.LINE_COLUMN: 40,
	Match3Board.Special.AREA: 60,
	Match3Board.Special.COLOUR: 100,
}

## Extra points each time a special goes off (keyed by
## [enum Match3Board.Special] value), so using specials feels like a payoff.
const SPECIAL_ACTIVATION_BONUS: Dictionary = {
	Match3Board.Special.LINE_ROW: 60,
	Match3Board.Special.LINE_COLUMN: 60,
	Match3Board.Special.AREA: 80,
	Match3Board.Special.COLOUR: 150,
}

## Each cascade step after the first adds this much to the multiplier
## (first clear x1, first cascade x2, ...).
const COMBO_MULTIPLIER_STEP: int = 1

## Cap on the combo multiplier so a lucky chain cannot dwarf the whole round.
const MAX_COMBO_MULTIPLIER: int = 5

## Minimum score for 1, 2 and 3 stars. One star is always earned for
## finishing (there are no failure states in this game).
## Tuning notes (200 simulated rounds of a player picking random valid
## swaps): median ~1,700, 75th percentile ~2,300, 90th ~2,950, best ~4,900.
## A person who aims for specials and cascades does noticeably better, so
## 2 stars should come in most rounds and 3 stars should need some planning.
const STAR_THRESHOLDS: Array[int] = [0, 1800, 3200]

## Half-size of the square an area treat clears (1 = a 3x3 block).
const AREA_RADIUS: int = 1

## Run length that creates a line clearer.
const LINE_MATCH_LENGTH: int = 4

## Run length that creates a colour clearer.
const COLOUR_MATCH_LENGTH: int = 5

## Shortest run that counts as a match.
const MIN_MATCH_LENGTH: int = 3
