## The "Market Sort" play area: the conveyor belt, the items on it and the
## row(s) of crates plus the bin underneath.
##
## It owns the look and the input, not the rules: it reads item positions
## from [member rules] every frame and reports what the player did through
## [signal sort_requested]; the scene asks [SortingRules] what happened and
## calls [method show_outcome] to animate it.
##
## Gestures (mouse and touch, handled once each - see [method _gui_input]):
## - drag an item onto a crate (it snaps towards a crate when close);
## - flick an item towards a crate and let go - it flies in;
## - tap an item to select it, then tap a crate.
##
## Layout: the belt runs left to right across the top of the block and the
## crates sit below it - one row in landscape, rows of
## [constant PORTRAIT_COLUMNS] in portrait - with the bin always last.
class_name SortingPlayfield
extends Control

## The player dropped (or flicked, or tapped) item [param item_id] onto
## [param target] (a crate index or [constant SortingRules.BIN]).
signal sort_requested(item_id: int, target: int)

## Means "no item" / "no target" in the gesture state.
const NONE: int = -2

# --- Layout ------------------------------------------------------------------

## Belt height as a fraction of the playfield height, within these limits.
const BELT_HEIGHT_RATIO: float = 0.26
const MIN_BELT_HEIGHT: float = 96.0
const MAX_BELT_HEIGHT: float = 220.0

## Item size as a fraction of the belt height.
const ITEM_SIZE_RATIO: float = 0.78

## Share of the gap between neighbouring items an item may fill at the
## round's tightest spacing (below 1 leaves a little air between them).
const ITEM_SPACING_FILL: float = 0.85

## Gap between crates, and between the crate area and the screen edges.
const CRATE_GAP: float = 16.0

## Crate height / width.
const CRATE_ASPECT: float = 0.8

## Largest crate width, so crates stay a sensible size on big screens.
const MAX_CRATE_WIDTH: float = 270.0

## Space between the belt and the crates (room to drag), within these limits.
const THROW_GAP_RATIO: float = 0.12
const MIN_THROW_GAP: float = 40.0
const MAX_THROW_GAP: float = 120.0

## Share of the spare height placed above the belt + crates block
## (0 = block at the top, 1 = at the bottom).
const BLOCK_VERTICAL_BIAS: float = 0.7

## Crates per row in portrait.
const PORTRAIT_COLUMNS: int = 3

## Seconds for crates to slide to new places when one opens.
const CRATE_SLIDE_SECONDS: float = 0.35

## Belt look: side rails, slat spacing, rollers.
const RAIL_HEIGHT: float = 10.0
const SLAT_SPACING: float = 46.0
const SLAT_WIDTH: float = 4.0
const ROLLER_RADIUS_RATIO: float = 0.36
const BELT_COLOUR: Color = Color(0.22, 0.22, 0.25)
const SLAT_COLOUR: Color = Color(0.3, 0.3, 0.34)
const RAIL_COLOUR: Color = Color(0.62, 0.6, 0.56)
const ROLLER_COLOUR: Color = Color(0.45, 0.44, 0.42)
const ROLLER_HUB_COLOUR: Color = Color(0.28, 0.27, 0.26)
const ROLLER_HUB_RATIO: float = 0.35
const CURVE_SEGMENTS: int = 32

## Arrow showing where items fall off the end of the belt.
const DROP_ARROW_SIZE: float = 18.0
const DROP_ARROW_GAP: float = 9.0
const DROP_ARROW_COLOUR: Color = Color(1.0, 0.95, 0.85, 0.6)

# --- Input -------------------------------------------------------------------

## A press must move this far before it counts as a drag rather than a tap.
const DRAG_THRESHOLD: float = 14.0

## Items can be grabbed this far outside their drawn radius (fraction of size).
const ITEM_HIT_RATIO: float = 0.62

## Drops and crate taps count this far outside a crate's rectangle.
const DROP_GROW: float = 18.0

## A dragged item snaps towards a crate within this distance of it...
const SNAP_GROW: float = 48.0

## ...pulled this share of the way towards the crate opening.
const SNAP_PULL: float = 0.35

## Releases faster than this (pixels per second) count as a flick.
const FLICK_MIN_SPEED: float = 700.0

## A flick picks the crate closest to its direction within this angle.
const FLICK_MAX_ANGLE: float = deg_to_rad(28.0)

## Recent pointer samples used to measure flick speed, in seconds.
const FLICK_SAMPLE_SECONDS: float = 0.09

## How quickly a dragged item catches up with the finger and how quickly a
## dropped item eases back onto the belt (higher = snappier).
const FOLLOW_SHARPNESS: float = 28.0
const RETURN_SHARPNESS: float = 12.0

## A returning item snaps onto the belt once this close.
const RETURN_DONE_DISTANCE: float = 2.0

## Rules of the round; read every frame for item positions and crate count.
var rules: SortingRules = null

## When false, presses are ignored (between rounds, while the round ends).
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not value:
			cancel_gesture()
			clear_selection()

var _crate_layer: Control
var _item_layer: Control
var _item_views: Dictionary = {}  # item id -> SortingItemView
var _crate_views: Dictionary = {}  # target -> SortingCrateView
var _returning: Dictionary = {}  # item id -> true while easing back to the belt
var _belt_rect: Rect2 = Rect2()
var _item_size: float = 0.0
var _belt_scroll: float = 0.0

# Gesture state.
var _press_item: int = NONE
var _press_position: Vector2 = Vector2.ZERO
var _pointer: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _hover_target: int = NONE
var _selected_item: int = NONE
## Recent (time in seconds, position) samples for the flick speed.
var _samples: Array[Vector3] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_crate_layer = _make_layer()
	add_child(_crate_layer)
	_item_layer = _make_layer()
	add_child(_item_layer)
	resized.connect(_layout.bind(false))


func _process(delta: float) -> void:
	if rules == null:
		return
	if not rules.is_round_over():
		_belt_scroll = fmod(_belt_scroll + delta * _belt_speed(), SLAT_SPACING)
		queue_redraw()
	_move_item_views(delta)


func _draw() -> void:
	if _belt_rect.size.x <= 0.0:
		return
	_draw_belt()


func _notification(what: int) -> void:
	# A release that happens while the game is paused never reaches us, so
	# drop whatever was held rather than leave it stuck to the finger.
	if what == NOTIFICATION_PAUSED:
		cancel_gesture()


## Clears every view and lays out the crates for a fresh round.
func reset() -> void:
	cancel_gesture()
	clear_selection()
	for view: SortingItemView in _item_views.values():
		view.queue_free()
	_item_views.clear()
	_returning.clear()
	for child: Node in _item_layer.get_children():
		child.queue_free()  # Items still flying or falling from the last round.
	for view: SortingCrateView in _crate_views.values():
		view.queue_free()
	_crate_views.clear()
	for crate_index: int in rules.crate_count:
		_add_crate_view(crate_index)
	_add_crate_view(SortingRules.BIN)
	_layout(false)


# --- Called by the scene -----------------------------------------------------

## Adds the view for a newly spawned [param item].
func add_item(item: SortingRules.Item) -> void:
	var view: SortingItemView = SortingItemView.new()
	view.item_id = item.id
	view.kind = item.kind
	view.spoiled = item.spoiled
	view.size = Vector2.ONE * _item_size
	_item_layer.add_child(view)
	view.set_centre(_belt_position(item.progress))
	_item_views[item.id] = view
	view.pop_in()


## Opens the crate for [param crate_index] with a pop and slides the others over.
func add_crate(crate_index: int) -> void:
	var view: SortingCrateView = _add_crate_view(crate_index)
	_layout(true)
	view.pop_in()


## [param item] fell off the end of the belt.
func show_missed(item: SortingRules.Item) -> void:
	var view: SortingItemView = _take_item_view(item.id)
	if view != null:
		view.fall_off()


## Animates what [SortingRules.sort_item] decided for [param item_id] dropped
## on [param target]. [param on_landed] runs when a correct item lands.
func show_outcome(item_id: int, target: int, outcome: SortingRules.SortOutcome, on_landed: Callable = Callable()) -> void:
	var crate: SortingCrateView = _crate_views.get(target) as SortingCrateView
	match outcome:
		SortingRules.SortOutcome.CORRECT, SortingRules.SortOutcome.BINNED:
			var view: SortingItemView = _take_item_view(item_id)
			if view == null or crate == null:
				return
			view.fly_into(crate.get_opening_centre(), func() -> void:
				crate.bounce()
				if on_landed.is_valid():
					on_landed.call())
		SortingRules.SortOutcome.WRONG:
			if crate != null:
				crate.wobble()
			_return_to_belt(item_id)
		_:
			_return_to_belt(item_id)


## Shows or hides the rush ribbon: [param order] on its crate, or none if null.
func set_rush(order: SortingRules.RushOrder) -> void:
	for view: SortingCrateView in _crate_views.values():
		view.rush = order if order != null and view.target == order.kind else null


## Drops whatever is being held back onto the belt.
func cancel_gesture() -> void:
	if _press_item != NONE:
		_return_to_belt(_press_item)
	_press_item = NONE
	_dragging = false
	_set_hover_target(NONE)
	_samples.clear()


## Unselects the tapped item, if any.
func clear_selection() -> void:
	var view: SortingItemView = _item_views.get(_selected_item) as SortingItemView
	if view != null:
		view.selected = false
	_selected_item = NONE


## Centre of item [param item_id] in this control's coordinates
## ([constant Vector2.INF] if it has no view). Used by effects and test drivers.
func get_item_centre(item_id: int) -> Vector2:
	var view: SortingItemView = _item_views.get(item_id) as SortingItemView
	return view.get_centre() if view != null else Vector2.INF


## Centre of [param target]'s crate in this control's coordinates
## ([constant Vector2.INF] if it is not open).
func get_target_centre(target: int) -> Vector2:
	var view: SortingCrateView = _crate_views.get(target) as SortingCrateView
	return view.position + view.size / 2.0 if view != null else Vector2.INF


## The belt's rectangle in this control's coordinates (hints sit above it).
func get_belt_rect() -> Rect2:
	return _belt_rect


## Id of the selected (tapped) item, or [constant NONE].
func get_selected_item() -> int:
	return _selected_item


# --- Input -------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	# Only mouse events: a touch also arrives as an emulated mouse event
	# (Input's default "emulate mouse from touch"), and this project emulates
	# touch from the mouse too - listening to both kinds would handle every
	# gesture twice. Godot keeps sending motion and the release here while
	# the press that started on us is held, even outside our rectangle.
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			_on_press(button.position)
		else:
			_on_release(button.position)
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _press_item != NONE:
		accept_event()
		_on_drag(motion.position)


func _on_press(at: Vector2) -> void:
	if not input_enabled or rules == null or rules.is_round_over():
		return
	cancel_gesture()
	var item_id: int = _item_at(at)
	if item_id != NONE:
		_press_item = item_id
		_press_position = at
		_pointer = at
		_dragging = false
		_samples.clear()
		_add_sample(at)
		rules.set_held(item_id, true)
		_returning.erase(item_id)
		(_item_views[item_id] as SortingItemView).set_lifted(true)
		return
	# Not on an item: maybe the second half of tap-item-then-tap-crate.
	var target: int = _target_at(at, DROP_GROW)
	if target != NONE and _selected_item != NONE:
		var selected: int = _selected_item
		clear_selection()
		sort_requested.emit(selected, target)
	else:
		clear_selection()


func _on_drag(at: Vector2) -> void:
	_pointer = at
	_add_sample(at)
	if not _dragging and at.distance_to(_press_position) >= DRAG_THRESHOLD:
		_dragging = true
		clear_selection()
	if _dragging:
		_set_hover_target(_target_at(at, SNAP_GROW))


func _on_release(at: Vector2) -> void:
	if _press_item == NONE:
		return
	var item_id: int = _press_item
	_add_sample(at)
	var target: int = NONE
	if _dragging:
		target = _target_at(at, SNAP_GROW)
		if target == NONE:
			target = _flick_target(at)
	_press_item = NONE
	_set_hover_target(NONE)
	var view: SortingItemView = _item_views.get(item_id) as SortingItemView
	if view != null:
		view.set_lifted(false)
	if target != NONE:
		_dragging = false
		sort_requested.emit(item_id, target)
		return
	if _dragging:
		_dragging = false
		_return_to_belt(item_id)
		return
	# A tap: toggle the selection.
	rules.set_held(item_id, false)
	var was_selected: bool = _selected_item == item_id
	clear_selection()
	if not was_selected and view != null:
		_selected_item = item_id
		view.selected = true


## Topmost item within grabbing distance of [param at], or [constant NONE].
func _item_at(at: Vector2) -> int:
	var best: int = NONE
	var best_distance: float = _item_size * ITEM_HIT_RATIO
	for item_id: int in _item_views:
		var view: SortingItemView = _item_views[item_id]
		var distance: float = view.get_centre().distance_to(at)
		if distance <= best_distance:
			best = item_id
			best_distance = distance
	return best


## The crate or bin whose rectangle, grown by [param grow], contains
## [param at] (closest centre wins), or [constant NONE].
func _target_at(at: Vector2, grow: float) -> int:
	var best: int = NONE
	var best_distance: float = INF
	for target: int in _crate_views:
		var view: SortingCrateView = _crate_views[target]
		var rect: Rect2 = Rect2(view.position, view.size).grow(grow)
		var distance: float = rect.get_center().distance_to(at)
		if rect.has_point(at) and distance < best_distance:
			best = target
			best_distance = distance
	return best


## The crate a fast release at [param at] is aimed at, or [constant NONE].
func _flick_target(at: Vector2) -> int:
	var velocity: Vector2 = _flick_velocity()
	if velocity.length() < FLICK_MIN_SPEED:
		return NONE
	var best: int = NONE
	var best_angle: float = FLICK_MAX_ANGLE
	for target: int in _crate_views:
		var to_target: Vector2 = get_target_centre(target) - at
		var angle: float = absf(velocity.angle_to(to_target))
		if angle <= best_angle:
			best = target
			best_angle = angle
	return best


func _flick_velocity() -> Vector2:
	if _samples.size() < 2:
		return Vector2.ZERO
	var newest: Vector3 = _samples[_samples.size() - 1]
	var oldest: Vector3 = _samples[0]
	var seconds: float = newest.x - oldest.x
	if seconds <= 0.0:
		return Vector2.ZERO
	return (Vector2(newest.y, newest.z) - Vector2(oldest.y, oldest.z)) / seconds


func _add_sample(at: Vector2) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	_samples.append(Vector3(now, at.x, at.y))
	while _samples.size() > 2 and now - _samples[0].x > FLICK_SAMPLE_SECONDS:
		_samples.pop_front()


func _set_hover_target(target: int) -> void:
	_hover_target = target
	for view: SortingCrateView in _crate_views.values():
		view.hovered = view.target == target


# --- Item movement -----------------------------------------------------------

func _move_item_views(delta: float) -> void:
	for item: SortingRules.Item in rules.items:
		var view: SortingItemView = _item_views.get(item.id) as SortingItemView
		if view == null:
			continue
		if item.id == _press_item and _dragging:
			view.set_centre(_follow(view.get_centre(), _drag_display_position(), FOLLOW_SHARPNESS, delta))
		elif _returning.has(item.id):
			var belt: Vector2 = _belt_position(item.progress)
			var eased: Vector2 = _follow(view.get_centre(), belt, RETURN_SHARPNESS, delta)
			if eased.distance_to(belt) <= RETURN_DONE_DISTANCE:
				eased = belt
				_returning.erase(item.id)
			view.set_centre(eased)
		elif item.id != _press_item:
			view.set_centre(_belt_position(item.progress))


## Where a dragged item is drawn: under the finger, pulled towards a crate
## the finger is near so it visibly "snaps" in.
func _drag_display_position() -> Vector2:
	if _hover_target == NONE:
		return _pointer
	var crate: SortingCrateView = _crate_views[_hover_target]
	return _pointer.lerp(crate.get_opening_centre(), SNAP_PULL)


## Frame-rate independent exponential ease from [param from] towards [param to].
static func _follow(from: Vector2, to: Vector2, sharpness: float, delta: float) -> Vector2:
	return from.lerp(to, 1.0 - exp(-sharpness * delta))


func _return_to_belt(item_id: int) -> void:
	if rules != null:
		rules.set_held(item_id, false)
	var view: SortingItemView = _item_views.get(item_id) as SortingItemView
	if view != null:
		view.set_lifted(false)
		_returning[item_id] = true


func _take_item_view(item_id: int) -> SortingItemView:
	var view: SortingItemView = _item_views.get(item_id) as SortingItemView
	_item_views.erase(item_id)
	_returning.erase(item_id)
	if _selected_item == item_id:
		_selected_item = NONE
	if _press_item == item_id:
		_press_item = NONE
		_dragging = false
		_set_hover_target(NONE)
	return view


# --- Layout ------------------------------------------------------------------

func _layout(animated: bool) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var portrait: bool = size.y > size.x
	var belt_height: float = clampf(size.y * BELT_HEIGHT_RATIO, MIN_BELT_HEIGHT, MAX_BELT_HEIGHT)
	_item_size = _fit_item_size(belt_height)
	belt_height = minf(belt_height, _item_size / ITEM_SIZE_RATIO)
	var targets: Array[int] = _ordered_targets()
	# maxi: before the first round there are no crates yet, only the belt.
	var columns: int = maxi(1, mini(PORTRAIT_COLUMNS, targets.size()) if portrait else targets.size())
	# Size crates for the most targets a round can have, so they do not
	# shrink when a crate opens mid-round.
	var widest_row: int = PORTRAIT_COLUMNS if portrait else SortingRules.PRODUCE_COUNT + 1
	var crate_width: float = minf((size.x - CRATE_GAP * (widest_row + 1)) / widest_row, MAX_CRATE_WIDTH)
	var crate_size: Vector2 = Vector2(crate_width, crate_width * CRATE_ASPECT)
	var ribbon: float = crate_size.y * SortingCrateView.RUSH_RIBBON_RATIO
	var rows: int = ceili(float(targets.size()) / columns)
	var crates_height: float = rows * (crate_size.y + ribbon) + (rows - 1) * CRATE_GAP
	var throw_gap: float = clampf(size.y * THROW_GAP_RATIO, MIN_THROW_GAP, MAX_THROW_GAP)
	# Spare height goes mostly above the block, so the crates stay near the
	# bottom of the screen (and the player's thumbs).
	var block_height: float = belt_height + throw_gap + crates_height
	var top: float = maxf(0.0, (size.y - block_height) * BLOCK_VERTICAL_BIAS)
	_belt_rect = Rect2(0.0, top, size.x, belt_height)
	var crates_top: float = _belt_rect.end.y + throw_gap + ribbon
	for slot: int in targets.size():
		var row: int = slot / columns
		var in_row: int = mini(columns, targets.size() - row * columns)
		var column: int = slot % columns
		var row_width: float = in_row * crate_size.x + (in_row - 1) * CRATE_GAP
		var x: float = (size.x - row_width) / 2.0 + column * (crate_size.x + CRATE_GAP)
		var y: float = crates_top + row * (crate_size.y + ribbon + CRATE_GAP)
		_place_crate(_crate_views[targets[slot]], Vector2(x, y), crate_size, animated)
	for view: SortingItemView in _item_views.values():
		view.size = Vector2.ONE * _item_size
	queue_redraw()


## Item size for a belt [param belt_height] tall: as big as the belt allows,
## but small enough that items never overlap on a short (portrait) belt,
## even at the round's tightest spacing.
func _fit_item_size(belt_height: float) -> float:
	var belt_length: float = size.x - belt_height * ROLLER_RADIUS_RATIO * 2.0
	var by_spacing: float = belt_length * SortingRules.min_spacing_fraction() * ITEM_SPACING_FILL
	return minf(belt_height * ITEM_SIZE_RATIO, by_spacing)


func _place_crate(view: SortingCrateView, at: Vector2, crate_size: Vector2, animated: bool) -> void:
	view.size = crate_size
	if animated and view.position != Vector2.ZERO:
		var tween: Tween = view.create_tween()
		tween.tween_property(view, "position", at, CRATE_SLIDE_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		view.position = at


## Crate indices in order, then the bin.
func _ordered_targets() -> Array[int]:
	var targets: Array[int] = []
	for target: int in _crate_views:
		if target != SortingRules.BIN:
			targets.append(target)
	targets.sort()
	if _crate_views.has(SortingRules.BIN):
		targets.append(SortingRules.BIN)
	return targets


func _add_crate_view(target: int) -> SortingCrateView:
	var view: SortingCrateView = SortingCrateView.new()
	view.target = target
	_crate_layer.add_child(view)
	_crate_views[target] = view
	return view


## Point on the belt for [param progress] 0..1 (this control's coordinates).
func _belt_position(progress: float) -> Vector2:
	var half_item: float = _item_size / 2.0
	var x: float = lerpf(_belt_rect.position.x + half_item, _belt_rect.end.x - half_item, progress)
	return Vector2(x, _belt_rect.get_center().y)


## Belt surface speed in pixels per second (for the moving slats).
func _belt_speed() -> float:
	return (_belt_rect.size.x - _item_size) / SortingRules.belt_seconds_at(rules.elapsed)


func _draw_belt() -> void:
	var roller_radius: float = _belt_rect.size.y * ROLLER_RADIUS_RATIO
	var surface: Rect2 = _belt_rect.grow_individual(-roller_radius, 0.0, -roller_radius, 0.0)
	draw_rect(surface, BELT_COLOUR, true)
	# Slats scroll with the belt so it visibly moves (and speeds up).
	var x: float = surface.position.x + _belt_scroll
	while x < surface.end.x:
		draw_rect(Rect2(x, surface.position.y, SLAT_WIDTH, surface.size.y), SLAT_COLOUR, true)
		x += SLAT_SPACING
	for end_x: float in [surface.position.x, surface.end.x]:
		var centre: Vector2 = Vector2(end_x, _belt_rect.get_center().y)
		draw_circle(centre, roller_radius, ROLLER_COLOUR, true, -1.0, true)
		draw_circle(centre, roller_radius * ROLLER_HUB_RATIO, ROLLER_HUB_COLOUR, true, -1.0, true)
	draw_rect(Rect2(surface.position.x, surface.position.y - RAIL_HEIGHT, surface.size.x, RAIL_HEIGHT), RAIL_COLOUR, true)
	draw_rect(Rect2(surface.position.x, surface.end.y, surface.size.x, RAIL_HEIGHT), RAIL_COLOUR, true)
	# Down arrow under the far end: "items fall off here".
	var tip: Vector2 = Vector2(surface.end.x, _belt_rect.end.y + RAIL_HEIGHT + DROP_ARROW_GAP + DROP_ARROW_SIZE)
	draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(-DROP_ARROW_SIZE, -DROP_ARROW_SIZE), tip + Vector2(DROP_ARROW_SIZE, -DROP_ARROW_SIZE)]),
		DROP_ARROW_COLOUR)


func _make_layer() -> Control:
	var layer: Control = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return layer
