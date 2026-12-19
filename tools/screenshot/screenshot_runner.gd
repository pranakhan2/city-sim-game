## Opens a scene, lets it settle for a few frames, saves a PNG and quits.
## Run through tools/screenshot.sh (which provides a virtual display).
##
## User arguments (after "--"): <res://scene.tscn> <absolute/out.png> [frames]
##
## The scene sees the player's real save (loaded at startup) but any writes
## go to a scratch file, so taking screenshots never changes your progress.
extends Node

## Where saves go while a screenshot is being taken.
const SCRATCH_SAVE_PATH: String = "user://screenshot_save.json"

## Frames to wait before capturing, so layouts, tweens and the camera settle.
const DEFAULT_SETTLE_FRAMES: int = 45


func _ready() -> void:
	SaveManager.save_path = SCRATCH_SAVE_PATH
	_capture.call_deferred()


func _capture() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: screenshot_runner -- <res://scene.tscn> <out.png> [frames]")
		get_tree().quit(2)
		return
	var packed: PackedScene = load(args[0])
	if packed == null:
		push_error("screenshot: cannot load %s" % args[0])
		get_tree().quit(1)
		return
	add_child(packed.instantiate())
	var frames: int = int(args[2]) if args.size() > 2 else DEFAULT_SETTLE_FRAMES
	for _frame: int in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(args[1])
	if error == OK:
		print("screenshot saved: ", args[1])
	else:
		push_error("screenshot: could not save %s (%s)" % [args[1], error_string(error)])
	SaveManager.delete_save()
	get_tree().quit(0 if error == OK else 1)
