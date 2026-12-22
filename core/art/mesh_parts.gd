## Collects coloured primitive shapes (boxes, cylinders, spheres, prisms or
## any mesh) and bakes them into ONE vertex-coloured [ArrayMesh].
##
## This is how every placeholder visual is built: a whole building, road
## piece, furniture item, car or person becomes a single mesh drawn with
## the one shared material [method PlaceholderArt.get_vertex_colour_material],
## so it costs one draw call (and can be instanced with a MultiMesh)
## instead of one per box. Rounded shapes use low segment counts that suit
## the flat, toy-like style (see the LOW_POLY_* constants).
##
## [codeblock]
## var parts: MeshParts = MeshParts.new()
## parts.add_box(Vector3(1, 2, 1), Vector3(0, 1, 0), Color.RED)
## parts.add_sphere(0.4, Vector3(0, 2.4, 0), Color.GREEN)
## var mesh: ArrayMesh = parts.commit()
## [/codeblock]
class_name MeshParts
extends RefCounted

## Segment counts for rounded shapes. Small parts (eyes, wheels, flowers)
## use the SMALL counts; bigger ones (tree canopies, basins) the normal ones.
const LOW_POLY_SEGMENTS: int = 10
const LOW_POLY_RINGS: int = 5
const SMALL_SEGMENTS: int = 6
const SMALL_RINGS: int = 3

## Primitive meshes are shared between parts of the same shape and size
## (only their arrays are read), so building many meshes stays cheap.
static var _primitive_cache: Dictionary = {}

var _vertices: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colours: PackedColorArray = PackedColorArray()
var _indices: PackedInt32Array = PackedInt32Array()


## True if nothing has been added yet.
func is_empty() -> bool:
	return _indices.is_empty()


## A box of [param size] centred at [param centre], optionally turned by [param basis].
func add_box(size: Vector3, centre: Vector3, colour: Color, basis: Basis = Basis()) -> void:
	var key: String = "box_%s" % size
	if not _primitive_cache.has(key):
		var box: BoxMesh = BoxMesh.new()
		box.size = size
		_primitive_cache[key] = box
	add_mesh(_primitive_cache[key], Transform3D(basis, centre), colour)


## An upright cylinder (or cone when the radii differ) centred at [param centre].
func add_cylinder(top_radius: float, bottom_radius: float, height: float, centre: Vector3, colour: Color,
		segments: int = LOW_POLY_SEGMENTS, basis: Basis = Basis()) -> void:
	var key: String = "cyl_%s_%s_%s_%d" % [top_radius, bottom_radius, height, segments]
	if not _primitive_cache.has(key):
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = top_radius
		cylinder.bottom_radius = bottom_radius
		cylinder.height = height
		cylinder.radial_segments = segments
		cylinder.rings = 1
		_primitive_cache[key] = cylinder
	add_mesh(_primitive_cache[key], Transform3D(basis, centre), colour)


## A sphere of [param radius] centred at [param centre]; [param scale]
## squashes or stretches it (e.g. a hair cap).
func add_sphere(radius: float, centre: Vector3, colour: Color, segments: int = LOW_POLY_SEGMENTS,
		rings: int = LOW_POLY_RINGS, scale: Vector3 = Vector3.ONE) -> void:
	add_mesh(get_sphere_mesh(radius, segments, rings), Transform3D(Basis.from_scale(scale), centre), colour)


## A capsule (rounded body) of [param radius] and total [param height], upright.
func add_capsule(radius: float, height: float, centre: Vector3, colour: Color) -> void:
	add_mesh(get_capsule_mesh(radius, height), Transform3D(Basis(), centre), colour)


## A triangular prism (pitched roof, play emblem) of [param size].
func add_prism(size: Vector3, centre: Vector3, colour: Color, basis: Basis = Basis()) -> void:
	var key: String = "prism_%s" % size
	if not _primitive_cache.has(key):
		var prism: PrismMesh = PrismMesh.new()
		prism.size = size
		_primitive_cache[key] = prism
	add_mesh(_primitive_cache[key], Transform3D(basis, centre), colour)


## Any mesh's first surface, placed by [param transform] and painted [param colour].
func add_mesh(mesh: Mesh, transform: Transform3D, colour: Color) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis: Basis = transform.basis.inverse().transposed()
	var offset: int = _vertices.size()
	_vertices.append_array(transform * vertices)
	for normal: Vector3 in normals:
		_normals.append((normal_basis * normal).normalized())
	var first_colour: int = _colours.size()
	_colours.resize(first_colour + vertices.size())
	for index: int in vertices.size():
		_colours[first_colour + index] = colour
	if indices.is_empty():
		for index: int in vertices.size():
			_indices.append(offset + index)
	else:
		for index: int in indices:
			_indices.append(offset + index)


## Adds everything collected in [param other], moved by [param transform].
func add_parts(other: MeshParts, transform: Transform3D = Transform3D.IDENTITY) -> void:
	if not other.is_empty():
		_append_arrays(other, transform)


## A flat quad facing up (+y) with corners [param from] and [param to] on
## the xz plane at height [param y] (used for ground tiles).
func add_flat_quad(from: Vector2, to: Vector2, y: float, colour: Color) -> void:
	var offset: int = _vertices.size()
	_vertices.append_array([Vector3(from.x, y, from.y), Vector3(to.x, y, from.y), Vector3(to.x, y, to.y), Vector3(from.x, y, to.y)])
	for _corner: int in 4:
		_normals.append(Vector3.UP)
		_colours.append(colour)
	# Clockwise seen from above = front face in Godot.
	_indices.append_array([offset, offset + 1, offset + 2, offset, offset + 2, offset + 3])


## A flat convex shape facing up (+y) at height [param y]: [param corners]
## on the xz plane, in order (either way round).
func add_flat_shape(corners: PackedVector2Array, y: float, colour: Color) -> void:
	var ordered: PackedVector2Array = corners.duplicate()
	if Geometry2D.is_polygon_clockwise(ordered):
		ordered.reverse()
	var offset: int = _vertices.size()
	for corner: Vector2 in ordered:
		_vertices.append(Vector3(corner.x, y, corner.y))
		_normals.append(Vector3.UP)
		_colours.append(colour)
	for index: int in range(1, ordered.size() - 1):
		_indices.append_array([offset, offset + index, offset + index + 1])


## The baked mesh (one surface, vertex colours, the shared vertex-colour
## material). Returns an empty mesh if nothing was added.
func commit() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_INDEX] = _indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, PlaceholderArt.get_vertex_colour_material())
	return mesh


## A shared low-poly sphere mesh (cached per size and detail).
static func get_sphere_mesh(radius: float, segments: int = LOW_POLY_SEGMENTS, rings: int = LOW_POLY_RINGS) -> SphereMesh:
	var key: String = "sphere_%s_%d_%d" % [radius, segments, rings]
	if not _primitive_cache.has(key):
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 2.0
		sphere.radial_segments = segments
		sphere.rings = rings
		_primitive_cache[key] = sphere
	return _primitive_cache[key]


## A shared low-poly capsule mesh (cached per size).
static func get_capsule_mesh(radius: float, height: float) -> CapsuleMesh:
	var key: String = "capsule_%s_%s" % [radius, height]
	if not _primitive_cache.has(key):
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = radius
		capsule.height = height
		capsule.radial_segments = LOW_POLY_SEGMENTS
		capsule.rings = LOW_POLY_RINGS
		_primitive_cache[key] = capsule
	return _primitive_cache[key]


func _append_arrays(other: MeshParts, transform: Transform3D) -> void:
	var offset: int = _vertices.size()
	var normal_basis: Basis = transform.basis.inverse().transposed()
	_vertices.append_array(transform * other._vertices)
	for normal: Vector3 in other._normals:
		_normals.append((normal_basis * normal).normalized())
	_colours.append_array(other._colours)
	for index: int in other._indices:
		_indices.append(offset + index)
