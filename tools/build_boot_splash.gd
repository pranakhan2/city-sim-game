## Renders the game logo ([GameLogo], fully revealed) to
## ui/splash/boot_splash.png - the engine boot splash image, which the web
## export also shows on its loading screen while the game downloads.
##
## Needs a real renderer (not --headless), so run it under a virtual display:
## [codeblock]
## xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/build_boot_splash.gd
## [/codeblock]
## Re-run it after changing the logo or renaming the game, then re-import
## (godot --headless --path . --import). The image is drawn on the boot
## splash background colour (application/boot_splash/bg_color), so it
## blends seamlessly into the loading screen and soft edges (smoke, text
## anti-aliasing) keep their real colours.
extends SceneTree

## Where the image is written (project setting application/boot_splash/image).
const OUTPUT_PATH: String = "res://ui/splash/boot_splash.png"

## Logo width in pixels; the height follows GameLogo.DESIGN_SIZE.
const IMAGE_WIDTH: int = 760

## Frames to wait so the font cache and viewport have rendered.
const SETTLE_FRAMES: int = 4


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var logo_script: GDScript = load("res://ui/widgets/game_logo.gd")
	var design_size: Vector2 = logo_script.get("DESIGN_SIZE")
	var image_size: Vector2i = Vector2i(IMAGE_WIDTH, roundi(IMAGE_WIDTH * design_size.y / design_size.x))
	var viewport: SubViewport = SubViewport.new()
	viewport.size = image_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var background: ColorRect = ColorRect.new()
	background.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	background.size = Vector2(image_size)
	viewport.add_child(background)
	var logo: Control = logo_script.new()
	viewport.add_child(logo)
	logo.size = Vector2(image_size)
	logo.call("show_revealed")
	for _frame: int in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var error: Error = image.save_png(OUTPUT_PATH)
	if error == OK:
		print("Boot splash written to ", OUTPUT_PATH, " (", image_size, ")")
	else:
		push_error("Boot splash: could not save %s (%s)" % [OUTPUT_PATH, error_string(error)])
	quit(0 if error == OK else 1)
