## A little paper sign over something in the 3D town: a name tag, a need
## bubble, a "no road" warning. Put it where its pointer should rest, set
## its content, and show or hide it like any Node3D.
##
## It draws nothing itself: [WorldTagLayer] finds every tag in the scene,
## draws them on the screen at a constant, readable size and keeps them from
## covering each other.
class_name WorldTag
extends Node3D

## Scene tree group [WorldTagLayer] reads.
const GROUP: StringName = &"world_tags"

## What gives way to what in a crowd: lower ones move or hide first.
enum Priority { NEW_FACE, NAME, VISIT, WANT, WARNING }

## Words on the sign ("" = only the icon, in a round bubble).
var text: String = ""
## Icon name ([UiIcons]), or "" for words only.
var icon_name: String = ""
## Tints the paper (transparent = plain paper).
var colour: Color = Color.TRANSPARENT
var priority: Priority = Priority.NAME
## How many lines up [WorldTagLayer] last moved it (kept while it still
## fits, so signs do not jump about).
var lane: int = 0


func _init(tag_priority: Priority = Priority.NAME) -> void:
	priority = tag_priority
	add_to_group(GROUP)
