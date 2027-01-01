extends SceneTree
## UI-only evidence from the actual game scene. 3D intentionally disabled;
## these are not captures of a finished world or performance benchmarks.

var game
var output := OS.get_environment("CAMPUS_SHOTS")
var failed := false

func _initialize() -> void:
	root.disable_3d = true
	RenderingServer.set_default_clear_color(Color("61737a"))
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error("[Overlay] " + message)

func _capture(label: String) -> void:
	# Let queue_free, layout sorting and entrance tweens finish before readback.
	for _i in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "Empty viewport: " + label)
		return
	var file := output.path_join(label + ".webp")
	_check(image.save_webp(file, true, 0.95) == OK, "Could not save " + label)
	print("[Overlay] ", label, " ", image.get_size())

func _run() -> void:
	if output.is_empty() or change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	if not game or not game.get("title_screen") or not game.get("gta_menu"):
		quit(1)
		return
	await _capture("01-title")
	_check(game.title_screen.visible, "Missing title")
	game._enter_campus()
	await _capture("02-hud")
	_check(game.hud.visible and not game.gta_menu.menu_open, "Missing walking HUD")
	game._open_book(8)
	await _capture("03-journal")
	_check(game.gta_menu.menu_open and game.gta_menu.current_tab == 8, "Missing journal")
	game.gta_menu._switch_tab(0)
	await _capture("04-map")
	_check(game.gta_menu.current_tab == 0 and game.gta_menu.map_ctrl.is_visible_in_tree(), "Missing map")
	game.gta_menu._switch_tab(6)
	await _capture("05-controls")
	_check(game.gta_menu.current_tab == 6 and game.gta_menu.panel.is_visible_in_tree(), "Missing controls")
	quit(1 if failed else 0)
