## Regenerates ui/theme/main_theme.tres from ui/theme/theme_builder.gd.
##
## Usage: godot --headless --path . -s tools/build_theme.gd
extends SceneTree


func _init() -> void:
	var builder: GDScript = load("res://ui/theme/theme_builder.gd")
	var error: Error = builder.build_and_save()
	if error == OK:
		print("Theme written to ", builder.OUTPUT_PATH)
	else:
		push_error("Theme build failed: %s" % error_string(error))
	quit(0 if error == OK else 1)
