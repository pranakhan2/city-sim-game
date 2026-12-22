## Renders the whole icon set of the current look at several sizes, to
## judge weight and legibility. Run through tools/screenshot.sh.
extends Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back: ColorRect = ColorRect.new()
	back.color = UiStyle.colour("surface")
	back.color.a = 1.0
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flow)
	var names: Array = UiIcons.SHAPES.keys() + ["star", "star_off", "gear"]
	for points: float in [64.0, 28.0]:
		for icon_name: String in names:
			flow.add_child(UiIcons.create_rect(icon_name, points))
	for index: int in 3:
		var face: TextureRect = UiIcons.create_rect("star", 72.0)
		face.texture = UiIcons.get_portrait([Color("#d9534f"), Color("#3f7cc4"), Color("#9b59b6")][index], [Color("#5a3522"), Color("#e2c27a"), Color("#2b2b2b")][index], index != 1)
		flow.add_child(face)
