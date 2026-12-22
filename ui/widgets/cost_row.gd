## A compact row of resource amounts, e.g. (C) 120  (M) 6, drawn with the
## same resource icons as the HUD. Used by the build catalogue, placement bar and
## bulldoze refunds.
##
## Usage: [code]var row := CostRow.new(); row.set_amounts({"coins": 120})[/code].
class_name CostRow
extends HBoxContainer

## Size of each resource icon.
const ICON_POINTS: float = 17.0

## Gap between an icon and its amount, and between resources.
const INNER_SEPARATION: int = 3
const OUTER_SEPARATION: int = 7

## Shown instead of icons when the amounts are empty.
const FREE_TEXT: String = "Free"


func _init() -> void:
	add_theme_constant_override("separation", OUTER_SEPARATION)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param amounts] (resource id -> amount). With
## [param mark_unaffordable], amounts the player lacks are drawn in red.
## [param multiplier] scales every amount (e.g. a line of 6 roads).
func set_amounts(amounts: Dictionary, mark_unaffordable: bool = false, multiplier: int = 1) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if amounts.is_empty():
		add_child(_amount_label(FREE_TEXT, false))
		return
	for definition: Dictionary in GameData.get_resource_definitions():
		var resource_id: String = String(definition.get("id", ""))
		if not amounts.has(resource_id):
			continue
		var amount: int = int(amounts[resource_id]) * multiplier
		var lacking: bool = mark_unaffordable and GameState.get_resource(resource_id) < amount
		var pair: HBoxContainer = HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", INNER_SEPARATION)
		pair.add_child(_icon(definition))
		pair.add_child(_amount_label(Hud.format_amount(amount), lacking))
		add_child(pair)


func _icon(definition: Dictionary) -> TextureRect:
	return UiIcons.create_rect(String(definition.get("id", "")), ICON_POINTS)


func _amount_label(text: String, lacking: bool) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = &"Strong"
	label.add_theme_font_size_override("font_size", UiStyle.text_size("small") + 1)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lacking:
		label.add_theme_color_override("font_color", UiStyle.colour("negative"))
	return label
