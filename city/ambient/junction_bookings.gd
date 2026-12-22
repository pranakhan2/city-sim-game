## Who may drive into which junction, dead end or bend (part of
## [CarTraffic]) - no nodes, so the rules are easy to follow and test.
##
## Cars book such a cell before driving into it and give it back once their
## tail is out:
## - a junction or dead end takes one car at a time;
## - a bend takes cars one way at a time (a car's nose swings across the
##   other lane on the turn, so two must not meet there).
## A car that has to wait joins the queue for the cell; the longest-waiting
## car that could go right now goes first, so nobody waits for ever and a
## car that is stuck for another reason holds nobody up.
class_name JunctionBookings
extends RefCounted

## Cell -> {TrafficCar: heading it enters with}.
var _holders: Dictionary = {}
## Cell -> {TrafficCar: {"since": int, "ready": bool}}.
var _queues: Dictionary = {}
## Counts up, for the order of arrival.
var _ticket: int = 0


## Forgets everything.
func clear() -> void:
	_holders.clear()
	_queues.clear()


## True if [param car] may drive into [param cell] heading [param heading].
## [param is_bend]: cars going the same way may follow each other.
func is_free(cell: Vector2i, car: TrafficCar, heading: int, is_bend: bool) -> bool:
	var holders: Dictionary = _holders.get(cell, {})
	for other: TrafficCar in holders:
		if other != car and not (is_bend and int(holders[other]) == heading):
			return false
	return true


## True if [param car] has booked [param cell].
func holds(cell: Vector2i, car: TrafficCar) -> bool:
	return (_holders.get(cell, {}) as Dictionary).has(car)


## Books [param cell] for [param car].
func book(cell: Vector2i, car: TrafficCar, heading: int) -> void:
	if not _holders.has(cell):
		_holders[cell] = {}
	_holders[cell][car] = heading


## Gives [param cell] back.
func release(cell: Vector2i, car: TrafficCar) -> void:
	_erase(_holders, cell, car)


## Gives back everything [param car] has booked or queues for.
func release_all(car: TrafficCar) -> void:
	for cell: Vector2i in _holders.keys():
		release(cell, car)
	for cell: Vector2i in _queues.keys():
		leave_queue(cell, car)


## [param car] is waiting for [param cell]; [param ready] = it could go if
## it were its turn.
func queue_up(cell: Vector2i, car: TrafficCar, ready: bool) -> void:
	if not _queues.has(cell):
		_queues[cell] = {}
	if not _queues[cell].has(car):
		_ticket += 1
		_queues[cell][car] = {"since": _ticket, "ready": ready}
	_queues[cell][car]["ready"] = ready


## [param car] no longer waits for [param cell].
func leave_queue(cell: Vector2i, car: TrafficCar) -> void:
	_erase(_queues, cell, car)


## True if another car that could go has waited for [param cell] longer.
func is_someone_first(cell: Vector2i, car: TrafficCar) -> bool:
	var queue: Dictionary = _queues.get(cell, {})
	var since: int = int(queue[car]["since"]) if queue.has(car) else _ticket + 1
	for other: TrafficCar in queue:
		if other != car and bool(queue[other]["ready"]) and int(queue[other]["since"]) < since:
			return true
	return false


static func _erase(table: Dictionary, cell: Vector2i, car: TrafficCar) -> void:
	if not table.has(cell):
		return
	(table[cell] as Dictionary).erase(car)
	if (table[cell] as Dictionary).is_empty():
		table.erase(cell)
