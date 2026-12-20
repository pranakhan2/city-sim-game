## The list of debug-panel sections and their controls (node-free).
##
## DebugMode owns one instance and forwards its [code]register_*[/code]
## calls here; the debug panel (ui/debug/debug_panel.gd) draws whatever is
## registered. Keeping the data apart from the UI means any system can add
## controls without touching ui/debug, and the rules can be smoke-tested.
##
## A section is a titled tab. It holds entries in the order they were
## registered, and optionally a builder callable that adds custom controls
## after them. Registering an entry for a section that does not exist yet
## creates it. Registering a section or entry again with the same title /
## label replaces the old one, so providers can safely re-register.
class_name DebugRegistry
extends RefCounted

## Something was registered or removed (the panel rebuilds).
signal changed

## Kinds of entry the panel knows how to draw.
enum Kind {
	ACTION,  ## A button: callable()
	TOGGLE,  ## A check button: getter() -> bool, setter(bool)
	SLIDER,  ## A slider with a value label: getter() -> float, setter(float)
	INFO,  ## A read-only line refreshed while the panel is open: getter() -> String
}

## Order given to sections registered without one (built-in sections use
## smaller numbers so they come first).
const DEFAULT_ORDER: int = 100


## One control in a section.
class Entry:
	extends RefCounted
	## What kind of control to draw.
	var kind: Kind = Kind.ACTION
	## Button text / toggle text / slider or info caption.
	var label: String = ""
	## ACTION: called on press. TOGGLE / SLIDER: called with the new value.
	var callable: Callable
	## TOGGLE / SLIDER / INFO: reads the current value.
	var getter: Callable
	## SLIDER range and step.
	var min_value: float = 0.0
	var max_value: float = 1.0
	var step: float = 1.0


## One titled tab of the panel.
class Section:
	extends RefCounted
	## Tab title, also the key the section is registered under.
	var title: String = ""
	## Lower numbers come first.
	var order: int = DEFAULT_ORDER
	## Optional: builder(container: VBoxContainer) adds custom controls after
	## the entries, each time the section is shown.
	var builder: Callable
	## Optional: visible_when() -> bool hides the tab when it does not apply
	## (e.g. "Mini-game" outside a mini-game). Invalid = always shown.
	var visible_when: Callable
	## Entries in registration order.
	var entries: Array[Entry] = []

	## True if the tab should be offered right now.
	func is_visible() -> bool:
		return not visible_when.is_valid() or bool(visible_when.call())


var _sections: Dictionary = {}


## Creates or updates the section [param title]. [param builder] (optional)
## is called with a VBoxContainer to fill each time the section is shown.
## A section that already has entries keeps them.
func register_section(title: String, builder: Callable = Callable(), order: int = DEFAULT_ORDER,
		visible_when: Callable = Callable()) -> void:
	var section: Section = _get_or_create(title)
	section.builder = builder
	section.order = order
	section.visible_when = visible_when
	changed.emit()


## Adds a button labelled [param label] that calls [param on_pressed].
func register_action(section_title: String, label: String, on_pressed: Callable) -> void:
	var entry: Entry = Entry.new()
	entry.kind = Kind.ACTION
	entry.label = label
	entry.callable = on_pressed
	_add_entry(section_title, entry)


## Adds an on/off switch: [param getter]() -> bool shows the state,
## [param setter](bool) applies a change.
func register_toggle(section_title: String, label: String, getter: Callable, setter: Callable) -> void:
	var entry: Entry = Entry.new()
	entry.kind = Kind.TOGGLE
	entry.label = label
	entry.getter = getter
	entry.callable = setter
	_add_entry(section_title, entry)


## Adds a slider from [param min_value] to [param max_value]:
## [param getter]() -> float shows the value, [param setter](float) applies it.
func register_slider(section_title: String, label: String, min_value: float, max_value: float,
		step: float, getter: Callable, setter: Callable) -> void:
	var entry: Entry = Entry.new()
	entry.kind = Kind.SLIDER
	entry.label = label
	entry.min_value = min_value
	entry.max_value = max_value
	entry.step = step
	entry.getter = getter
	entry.callable = setter
	_add_entry(section_title, entry)


## Adds a read-only line; [param getter]() -> String is re-read a few times a
## second while the section is on screen.
func register_info(section_title: String, label: String, getter: Callable) -> void:
	var entry: Entry = Entry.new()
	entry.kind = Kind.INFO
	entry.label = label
	entry.getter = getter
	_add_entry(section_title, entry)


## Removes a whole section (e.g. a system being replaced).
func unregister_section(title: String) -> void:
	if _sections.erase(title):
		changed.emit()


## The section titled [param title], or null.
func get_section(title: String) -> Section:
	return _sections.get(title)


## Every section, sorted by order then title.
func get_sections() -> Array[Section]:
	var sections: Array[Section] = []
	for section: Variant in _sections.values():
		sections.append(section)
	sections.sort_custom(func(a: Section, b: Section) -> bool:
		return a.title < b.title if a.order == b.order else a.order < b.order)
	return sections


## Sections whose visible_when allows them right now, in display order.
func get_visible_sections() -> Array[Section]:
	var visible: Array[Section] = []
	for section: Section in get_sections():
		if section.is_visible():
			visible.append(section)
	return visible


func _get_or_create(title: String) -> Section:
	if not _sections.has(title):
		var section: Section = Section.new()
		section.title = title
		_sections[title] = section
	return _sections[title]


func _add_entry(section_title: String, entry: Entry) -> void:
	var section: Section = _get_or_create(section_title)
	for index: int in section.entries.size():
		if section.entries[index].label == entry.label:
			section.entries[index] = entry
			changed.emit()
			return
	section.entries.append(entry)
	changed.emit()
