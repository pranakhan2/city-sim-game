## One-screen key of the current look: palette with roles, type, every button
## state, bars, toggles and the icon set. Shown by style_shots.gd.
extends PanelContainer

const ROLES: Array = [["surface", "Panels"], ["ink", "Text"], ["primary", "Primary action"], ["play", "Play / games"], ["muted", "Quiet text"], ["positive", "Good"], ["negative", "Warnings"], ["gold", "Stars and coins"]]
const ICONS: Array[String] = ["coins", "materials", "supplies", "heart", "build", "games", "menu", "speaker", "star", "home", "people", "lock", "close", "back", "hunger", "energy", "fun", "social", "comfort", "send"]
const IDEAS: Dictionary = {
	UiStyle.Look.PAPER: "Cut-paper stickers and shop signs: ink outlines, flat colour, a hard little shadow.",
	UiStyle.Look.TOYBOX: "Moulded wooden and plastic toys: soft pillows, chunky lips, icons that pop out.",
	UiStyle.Look.LANTERN: "An evening storybook: fir-green lacquer, brass hairlines, warm lamplight.",
}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var portrait: bool = get_viewport_rect().size.y > get_viewport_rect().size.x
	var back: StyleBoxFlat = ThemeBuilder.flat(UiStyle.colour("scrim"), 0)
	back.set_content_margin_all(20.0 if portrait else 26.0)
	add_theme_stylebox_override(&"panel", back)
	var columns: BoxContainer = BoxContainer.new()
	columns.vertical = portrait
	columns.add_theme_constant_override(&"separation", 14 if portrait else 22)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(columns)
	var left: VBoxContainer = _column(columns)
	var name_label: Label = UiKit.label(UiStyle.NAMES[UiStyle.look], &"HeaderLarge")
	left.add_child(name_label)
	left.add_child(UiKit.paragraph(IDEAS[UiStyle.look]))
	left.add_child(UiKit.section("Colour"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	left.add_child(grid)
	for role: Array in ROLES:
		grid.add_child(_swatch(role[0], role[1]))
	var right: VBoxContainer = _column(columns)
	right.add_child(UiKit.section("Buttons"))
	var flow: HFlowContainer = HFlowContainer.new()
	right.add_child(flow)
	flow.add_child(UiKit.action_button("Primary", "send", &"AccentButton"))
	flow.add_child(UiKit.action_button("Play", "games", &"PlayButton"))
	flow.add_child(UiKit.action_button("Secondary", "people"))
	var disabled: Button = UiKit.action_button("Disabled", "lock", &"AccentButton")
	UiKit.set_cost_button_enabled(disabled, false)
	flow.add_child(disabled)
	right.add_child(UiKit.section("Controls"))
	var controls: HBoxContainer = HBoxContainer.new()
	controls.add_theme_constant_override(&"separation", 14)
	right.add_child(controls)
	for on: bool in [true, false]:
		var toggle: CheckButton = CheckButton.new()
		toggle.button_pressed = on
		controls.add_child(toggle)
	var slider: HSlider = HSlider.new()
	slider.value = 60
	slider.custom_minimum_size.x = 90.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls.add_child(slider)
	var bar: ProgressBar = ProgressBar.new()
	bar.value = 70
	bar.show_percentage = false
	bar.custom_minimum_size.y = UiStyle.metric("bar")
	right.add_child(bar)
	right.add_child(UiKit.section("Icons"))
	var icons: HFlowContainer = HFlowContainer.new()
	icons.add_theme_constant_override(&"h_separation", 10 if portrait else 14)
	icons.add_theme_constant_override(&"v_separation", 6 if portrait else 12)
	right.add_child(icons)
	for icon_name: String in ICONS:
		if icon_name in UiIcons.SHAPES or icon_name == "star":
			icons.add_child(UiIcons.create_rect(icon_name, 25.0 if portrait else 28.0))
		else:
			push_warning("no icon " + icon_name)


func _column(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	return column


func _swatch(role: String, use: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chip: Panel = Panel.new()
	chip.custom_minimum_size = Vector2(40, 40)
	var colour: Color = UiStyle.colour(role)
	colour.a = 1.0
	var box: StyleBoxFlat = ThemeBuilder.flat(colour, mini(UiStyle.metric("button_radius"), 14))
	box.border_color = UiStyle.colour("line")
	box.set_border_width_all(maxi(1, UiStyle.metric("border")))
	chip.add_theme_stylebox_override(&"panel", box)
	row.add_child(chip)
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override(&"separation", -3)
	row.add_child(words)
	words.add_child(UiKit.label(use, &"Strong"))
	words.add_child(UiKit.label("#" + colour.to_html(false), &"Caption"))
	return row
