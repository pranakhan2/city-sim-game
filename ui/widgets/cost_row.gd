## A compact row of resource amounts - icon and number per resource, e.g. in
## the build catalogue, on care buttons and for refunds.
##
## Usage: [code]var row := CostRow.new(); row.set_amounts({"coins": 120})[/code].
class_name CostRow
extends HBoxContainer

## Gap between an icon and its amount, and between resources (points).
const INNER_GAP: float = 2.0
const OUTER_GAP: float = 7.0

## Shown instead of icons when the amounts are empty.
const FREE_TEXT: String = "Free"


func _init() -> void:
	add_theme_constant_override("separation", UiStyle.pxi(OUTER_GAP))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param amounts] (resource id -> amount). With
## [param mark_unaffordable], amounts the player lacks are drawn in red.
## [param multiplier] scales every amount (e.g. a line of 6 roads).
func set_amounts(amounts: Dictionary, mark_unaffordable: bool = false, multiplier: int = 1) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if amounts.is_empty():
		add_child(UiKit.label(FREE_TEXT, &"SmallStrong"))
		return
	for definition: Dictionary in GameData.get_resource_definitions():
		var resource_id: String = String(definition.get("id", ""))
		if not amounts.has(resource_id):
			continue
		var amount: int = int(amounts[resource_id]) * multiplier
		var pair: HBoxContainer = UiKit.row(INNER_GAP)
		pair.add_child(UiIcons.create_rect(resource_id, UiStyle.ICON_SMALL))
		var number: Label = UiKit.label(Hud.format_amount(amount), &"SmallStrong")
		if mark_unaffordable and GameState.get_resource(resource_id) < amount:
			number.add_theme_color_override(&"font_color", UiStyle.NEGATIVE)
		pair.add_child(number)
		add_child(pair)
