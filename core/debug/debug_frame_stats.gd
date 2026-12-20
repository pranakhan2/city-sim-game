## Real (wall-clock) frame times over the last few seconds (node-free).
##
## DebugMode feeds it one sample per frame while debug mode is on. Times
## are measured with the system clock, not the process delta, so they stay
## true while the debug speed control scales or pauses game time.
class_name DebugFrameStats
extends RefCounted

## Samples older than this many milliseconds are dropped.
const WINDOW_MSEC: int = 3000

## Hard cap on stored samples (a very fast machine at 1000 fps).
const MAX_SAMPLES: int = 3000

var _times_msec: PackedInt64Array = []
var _frame_ms: PackedFloat32Array = []


## Records a frame that took [param frame_ms] and ended at [param now_msec].
func add_sample(frame_ms: float, now_msec: int) -> void:
	_times_msec.append(now_msec)
	_frame_ms.append(frame_ms)
	var drop: int = 0
	while drop < _times_msec.size() and (now_msec - _times_msec[drop] > WINDOW_MSEC or _times_msec.size() - drop > MAX_SAMPLES):
		drop += 1
	if drop > 0:
		_times_msec = _times_msec.slice(drop)
		_frame_ms = _frame_ms.slice(drop)


## Average frame time in the window (0 with no samples).
func get_average_ms() -> float:
	if _frame_ms.is_empty():
		return 0.0
	var total: float = 0.0
	for value: float in _frame_ms:
		total += value
	return total / _frame_ms.size()


## Slowest frame in the window (0 with no samples).
func get_worst_ms() -> float:
	var worst: float = 0.0
	for value: float in _frame_ms:
		worst = maxf(worst, value)
	return worst


## Frame times in the window, oldest first (for the graph).
func get_samples() -> PackedFloat32Array:
	return _frame_ms


## Forgets every sample (e.g. after a scene change hitch you don't want to see).
func clear() -> void:
	_times_msec.clear()
	_frame_ms.clear()
