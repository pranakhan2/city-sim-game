## Fading an ambient actor (car or townsperson) out on the spot - the last
## resort when the player takes away the very road it is standing on. In
## every other case actors drive or walk out of sight; nothing in the town
## ever shrinks or pops.
##
## The shared vertex-colour material is opaque (that is what keeps the town
## cheap to draw), so a fading actor gets its own see-through copy for the
## moment it takes.
class_name ActorFade
extends RefCounted

## Seconds a fade takes.
const SECONDS: float = 0.5


## Makes [param node] ready to fade.
static func begin(node: GeometryInstance3D) -> void:
	var material: StandardMaterial3D = PlaceholderArt.get_vertex_colour_material().duplicate()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	node.material_override = material


## Shows [param node] with [param share] (1 = solid, 0 = gone) of its fade left.
static func apply(node: GeometryInstance3D, share: float) -> void:
	(node.material_override as StandardMaterial3D).albedo_color.a = clampf(share, 0.0, 1.0)
