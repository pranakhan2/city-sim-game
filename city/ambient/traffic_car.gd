## One ambient car (plain data, driven by [CarTraffic]).
##
## [member axle], [member yaw] and [member position] are only ever read off
## [member path] at [member distance] ([method read_pose]), never steered
## directly - see [DrivePath] for why.
class_name TrafficCar
extends RefCounted

## What the car is up to.
enum State {
	PARKED,  ## Standing in [member bay].
	DRIVING,  ## On its way (or waiting to pull out).
	STRANDED,  ## Its road was taken away: stopping, then gone once nobody looks.
	FADING,  ## Fading away on the spot (its road or bay is gone under it).
}

## How the trip under way ends.
enum Goal { PARK, LEAVE_TOWN, CIRCULATE }

var node: MeshInstance3D
var style: String
## Bumper to bumper, half the width, and the bumpers' distance from the
## rear axle (world units, as drawn).
var length: float
var half_width: float
var front: float
var rear: float
## From the rear axle forwards to the middle of the body.
var middle: float
## Whether this kind of vehicle uses parking bays / can turn round at a dead end.
var can_park: bool = true
var can_turn_round: bool = true

var state: State = State.PARKED
var goal: Goal = Goal.PARK
## The bay it stands in, or has reserved for the end of its trip.
var bay: ParkingBays.Bay
## The bay it is pulling out of (still taken until it is on the road).
var leaving_bay: ParkingBays.Bay
## Seconds until a parked car may set off again.
var parked_left: float = 0.0
## Parked with nowhere to go (swapped for another car once out of view).
var is_stuck: bool = false

var path: DrivePath
var distance: float = 0.0
var speed: float = 0.0
## Current acceleration (it builds up, so cars don't lurch off).
var acceleration: float = 0.0
## Waiting in its bay for a gap in the traffic.
var is_pulling_out: bool = false
## Seconds left standing between forwards and reverse.
var gear_pause: float = 0.0
## Index into the path's gear changes: the next one.
var next_gear_change: int = 0
## Where a stranded car stops (distance on the path).
var stop_at: float = INF

## Zebras on the way: [crossing id, distance where the body reaches it,
## distance where the tail is past it], in order.
var crossings: Array[Array] = []
## Junctions, dead ends and bends on the way: {"cell", "heading", "bend",
## "enter": bumper reaches the cell, "exit": tail is out}, in order.
var zones: Array[Dictionary] = []

## Seconds stuck behind others, and seconds left ignoring them.
var waited: float = 0.0
var ignore_others_left: float = 0.0
## Zebra it is stopped at (-1 none), for how long, and the one it has
## taken its turn at.
var waiting_crossing: int = -1
var crossing_wait: float = 0.0
var priority_crossing: int = -1
## Someone stepped out late: brake harder than usual.
var must_brake_hard: bool = false

## Seconds left in state FADING / until a stranded car fades.
var fade_left: float = 0.0

## Pose: rear axle (world x, z), heading (radians about +y, 0 = +z), unit
## forward vector (x, z), ground height and middle of the body.
var axle: Vector2
var yaw: float = 0.0
var forward: Vector2 = Vector2.DOWN
var position: Vector3


## Updates the pose from the path.
func read_pose() -> void:
	set_pose(path.point_at(distance), path.heading_at(distance), path.height_at(distance))


## Puts the car somewhere directly (parked cars).
func set_pose(at: Vector2, heading: float, height: float) -> void:
	axle = at
	yaw = heading
	forward = DrivePath.forward_of(heading)
	var centre: Vector2 = axle + forward * middle
	position = Vector3(centre.x, height, centre.y)


## Three points along the middle of the body (rear, middle, front), each
## half a width in from the bumpers: others keep clear of circles round them.
func body_points() -> PackedVector2Array:
	return [axle + forward * (half_width - rear), axle + forward * middle, axle + forward * (front - half_width)]
