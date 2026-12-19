## A compact row of resource amounts, e.g. (C) 120  (M) 6, drawn with the
## same coloured letter circles as the HUD (colours/letters from
## data/resources.json). Used by the build catalogue, placement bar and
## bulldoze refunds.
##
## Usage: [code]var row := CostRow.new(); row.set_amounts({"coins": 120})[/code].
class_name CostRow
extends HBoxContainer

## Diameter of each resource circle.
const ICON_SIZE: Vector2 = Vector2(28, 28)

## Font size of the letter inside the circle and of the amount.
const ICON_FONT_SIZE: int = 16
const AMOUNT_FONT_SIZE: int = 22

## Gap between an icon and its amount, and between resources.
const INNER_SEPARATION: int = 4
const OUTER_SEPARATION: int = 10

## Amount colour when the player can't afford it.
const UNAFFORDABLE_COLOUR: Color = Color(0.85, 0.25, 0.2)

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


func _icon(definition: Dictionary) -> Panel:
	var icon: Panel = Panel.new()
	icon.custom_minimum_size = ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.bg_color = PlaceholderArt.colour_from_definition(definition)
	circle.set_corner_radius_all(int(ICON_SIZE.x / 2.0))
	icon.add_theme_stylebox_override("panel", circle)
	var letter: Label = Label.new()
	letter.text = String(definition.get("icon_text", "?"))
	letter.set_anchors_preset(Control.PRESET_FULL_RECT)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_font_size_override("font_size", ICON_FONT_SIZE)
	letter.add_theme_color_override("font_color", Color.WHITE)
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.add_child(letter)
	return icon


func _amount_label(text: String, lacking: bool) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", AMOUNT_FONT_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lacking:
		label.add_theme_color_override("font_color", UNAFFORDABLE_COLOUR)
	return label
