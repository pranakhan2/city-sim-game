## PLACEHOLDER city view for Milestone 1 (Foundation).
##
## Proves the shared pieces work together: a ground plane and sample
## buildings from PlaceholderArt, the CameraRig (pan/zoom/rotate with mouse
## and touch), the HUD updating from EventBus, and - in debug builds - buttons
## that grant a reward and open the example mini-game so the
## economy -> HUD -> save loop can be seen working.
##
## The city engineer replaces the contents of this script (grid, placement,
## real buildings from GameState) but should keep the CameraRig and Hud nodes.
extends Node3D

## Size of the placeholder ground in grid cells.
const GROUND_CELLS: Vector2i = Vector2i(24, 24)

## Direction of the sun (pitch, yaw, roll in degrees): low enough for soft
## readable shadows, angled so building sides are shaded differently.
const SUN_ROTATION_DEGREES: Vector3 = Vector3(-55.0, 35.0, 0.0)

## Buildings shown in a row to preview the catalogue.
const SHOWCASE_BUILDING_IDS: Array[String] = ["house", "cafe", "library", "park", "market", "workshop"]

## Gap in cells between showcased buildings.
const SHOWCASE_GAP_CELLS: int = 1

## Grid row (z) the showcase sits on.
const SHOWCASE_ROW: int = -2

## Number of road cells drawn in front of the showcase.
const ROAD_LENGTH_CELLS: int = 18

## Placeholder family colours, one per person.
const FAMILY_COLOURS: Array[Color] = [Color(0.3, 0.5, 0.9), Color(0.9, 0.4, 0.5), Color(0.95, 0.75, 0.3)]

## Height of the tap marker and how far it floats above the ground.
const TAP_MARKER_SIZE: Vector3 = Vector3(1.8, 0.08, 1.8)
const TAP_MARKER_COLOUR: Color = Color(1.0, 1.0, 1.0)

## Reward profile the debug button grants (3-star payout).
const DEBUG_REWARD_PROFILE: String = "debug"
const DEBUG_REWARD_STARS: int = 3

## Example mini-game the debug button opens.
const EXAMPLE_MINIGAME_SCENE: String = "res://minigames/example/example_minigame.tscn"
const EXAMPLE_MINIGAME_ID: String = "example"

@onready var _world: Node3D = $World
@onready var _sun: DirectionalLight3D = $Sun
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _hud: Hud = $Hud

var _tap_marker: MeshInstance3D


func _ready() -> void:
	_sun.rotation_degrees = SUN_ROTATION_DEGREES
	_world.add_child(PlaceholderArt.create_ground(GROUND_CELLS))
	_build_showcase()
	_build_family_preview()
	_build_tap_marker()
	_camera_rig.tapped.connect(_on_world_tapped)
	if OS.is_debug_build():
		_add_debug_buttons()


func _build_showcase() -> void:
	var x_cell: int = -int(ROAD_LENGTH_CELLS / 2.0)
	for building_id: String in SHOWCASE_BUILDING_IDS:
		var definition: Dictionary = GameData.get_building(building_id)
		var footprint: Array = definition.get("footprint", [1, 1])
		var building: Node3D = PlaceholderArt.create_building(building_id)
		var centre_offset: Vector2 = Vector2(float(footprint[0]), float(footprint[1])) / 2.0
		# Buildings sit behind the road row, their front edge touching it.
		building.position = Vector3(x_cell + centre_offset.x, 0.0, SHOWCASE_ROW - centre_offset.y) * PlaceholderArt.CELL_SIZE
		_world.add_child(building)
		x_cell += int(footprint[0]) + SHOWCASE_GAP_CELLS
	for road_index: int in ROAD_LENGTH_CELLS:
		var road: Node3D = PlaceholderArt.create_building("road")
		road.position = Vector3(-ROAD_LENGTH_CELLS / 2.0 + road_index + 0.5, 0.0, SHOWCASE_ROW + 0.5) * PlaceholderArt.CELL_SIZE
		_world.add_child(road)


func _build_family_preview() -> void:
	for index: int in FAMILY_COLOURS.size():
		var person: Node3D = PlaceholderArt.create_person(FAMILY_COLOURS[index])
		person.position = Vector3(index - 1.0, 0.0, SHOWCASE_ROW + 1.5) * PlaceholderArt.CELL_SIZE
		_world.add_child(person)


func _build_tap_marker() -> void:
	_tap_marker = PlaceholderArt.create_box(TAP_MARKER_SIZE, TAP_MARKER_COLOUR)
	_tap_marker.visible = false
	_world.add_child(_tap_marker)


## Shows a marker on the tapped cell - demonstrates CameraRig.tapped and
## screen_to_ground for the city engineer.
func _on_world_tapped(screen_position: Vector2) -> void:
	var point: Vector3 = _camera_rig.screen_to_ground(screen_position)
	if point == Vector3.INF:
		return
	var cell: Vector2i = Vector2i(floori(point.x / PlaceholderArt.CELL_SIZE), floori(point.z / PlaceholderArt.CELL_SIZE))
	_tap_marker.position = Vector3(cell.x + 0.5, TAP_MARKER_SIZE.y / 2.0, cell.y + 0.5) * Vector3(PlaceholderArt.CELL_SIZE, 1.0, PlaceholderArt.CELL_SIZE)
	_tap_marker.visible = true


# --- Temporary debug tools (debug builds only) ------------------------------

func _add_debug_buttons() -> void:
	_hud.add_action_button("+Reward", _on_debug_reward_pressed)
	_hud.add_action_button("Play", _on_debug_minigame_pressed)


func _on_debug_reward_pressed() -> void:
	Economy.grant(Economy.calculate_reward(DEBUG_REWARD_PROFILE, DEBUG_REWARD_STARS))


func _on_debug_minigame_pressed() -> void:
	SceneRouter.open_minigame_scene(EXAMPLE_MINIGAME_SCENE, EXAMPLE_MINIGAME_ID)
