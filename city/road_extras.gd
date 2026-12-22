## Draws what goes with the roads but is not a road piece: the kerbside
## parking bays ([ParkingBays]) and, where a road runs into the district
## edge, the stretch beyond it into a tunnel (where cars come from and go
## to out of town, see [CarTraffic]).
##
## Like [TownBatch] each look is one cached mesh in one [MultiMesh], so
## however many there are they cost at most two draw calls. Used by [CityView].
class_name RoadExtras
extends Node3D

var _bays: MultiMeshInstance3D
var _tunnels: MultiMeshInstance3D


func _init() -> void:
	_bays = _create_batch("ParkingBays", PlaceholderArt.get_parking_bay_mesh())
	_tunnels = _create_batch("TunnelRoads", PlaceholderArt.get_tunnel_road_mesh())


## Redraws for the roads [param walkways] was built from.
func rebuild(walkways: Walkways) -> void:
	var bay_transforms: Array[Transform3D] = []
	for bay: ParkingBays.Bay in walkways.get_parking_bays():
		var middle: Vector2 = (walkways.cell_centre(bay.first) + walkways.cell_centre(bay.second)) / 2.0
		bay_transforms.append(_placed(middle, bay.heading))
	_upload(_bays, bay_transforms)
	var tunnel_transforms: Array[Transform3D] = []
	for way_out: Dictionary in walkways.get_ways_out():
		var direction: int = way_out["direction"]
		var edge: Vector2 = walkways.cell_centre(way_out["cell"]) + RoadLanes.direction_vector(direction) * PlaceholderArt.CELL_SIZE / 2.0
		tunnel_transforms.append(_placed(edge, direction))
	_upload(_tunnels, tunnel_transforms)


static func _placed(at: Vector2, heading: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, DrivePath.yaw_of(heading)), Vector3(at.x, 0.0, at.y))


func _create_batch(batch_name: String, mesh: Mesh) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = batch_name
	instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	instance.multimesh.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


static func _upload(instance: MultiMeshInstance3D, transforms: Array[Transform3D]) -> void:
	instance.visible = not transforms.is_empty()
	instance.multimesh.instance_count = transforms.size()
	for index: int in transforms.size():
		instance.multimesh.set_instance_transform(index, transforms[index])
