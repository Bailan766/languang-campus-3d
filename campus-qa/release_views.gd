extends SceneTree
## Fixed-camera stills from the shipping Godot scene, including the live wardrobe.
var game
var folder := OS.get_environment("CAMPUS_SHOTS")
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 4: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_webp(folder.path_join(label+".webp"),true,.95) != OK:
		push_error("No capture: " + label)
		failed = true
	print("[Shot] ", label, " draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _view(x: float, z: float, tx: float, tz: float, pitch: float) -> void:
	game.teaching.level = 0
	game.teaching.active_block = ""
	game.rig.perspective = "1p"
	var pos: Vector3 = game._px_to_world(x,z)
	pos.y = game._analytic_ground(pos.x, pos.z)
	game.rig.reset_pose(pos, atan2(x-tx,z-tz), pitch)
	game.rig.on_ground = true

func _run() -> void:
	if folder.is_empty() or change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	if game.campus_root.scene_file_path != "res://assets/campus_hq.glb" or game.interactions.door_nodes.size() != 109:
		quit(1)
		return
	game.perf.set_quality_mode(1)
	await _shot("01-title")
	game.title_screen.play_requested.emit()
	await _shot("02-campus")
	game._open_book(8)
	await _shot("03-journal")
	game.gta_menu._switch_tab(0)
	await _shot("04-map")
	game.gta_menu.set_open(false)
	var touch: MobileTouchHud = game.touch_hud
	root.size = Vector2i(1560, 720)
	if not touch.active_enabled: game.hud.set_touch_ui(touch.toggle_enabled())
	game._sync_controls()
	for frame in 4: await RenderingServer.frame_post_draw
	var start: Vector3 = game.rig.player_pos
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = touch.joy_center + Vector2.UP * touch.joy_radius * .95
	event.pressed = true
	touch._input(event)
	for phase in 3:
		await _shot("run-%d" % phase)
		print("[Touch] phase=", phase, " stride=", game.player_hero.stride_phase, " pos=", game.rig.player_pos)
	event.pressed = false
	touch._input(event)
	if game.rig.player_pos.distance_to(start) < .35 or touch.joy_vec != Vector2.ZERO:
		push_error("Touch movement or release failed")
		failed = true
	game.hud.set_touch_ui(touch.toggle_enabled())
	root.size = Vector2i(1600, 900)
	game._sync_controls()
	game.companion_enabled = false
	game.companion_hero.hide()
	game.hud.hide()
	game.rpg.clock_flowing = false
	_view(463,857,458,794,.045)
	await _shot("05-courtyard")
	_view(690.9,843,695.6,842,-.53)
	await _shot("06-reading")
	game.autumn_season = true
	game.autumn_val = 1.0
	_view(1483,363,1515,315,-.13)
	await _shot("07-track")
	_view(1362,830,1345,767,.04)
	await _shot("08-court")
	game._visit_room(101)
	game.hud.hide()
	await _shot("09-classroom")
	game._apply_lighting(2)
	game.dusk_val = 1.0
	game.night_val = .55
	_view(1291,346,1353,209,.04)
	await _shot("10-dusk")
	game._teleport_to(2)
	game._handle_quick_action("rain")
	game.wet_val = 1.0
	await _shot("11-rain")
	game._apply_lighting(3)
	game.night_val = 1.0
	game._teleport_to(0)
	await _shot("12-night")
	game._handle_quick_action("rain")
	game._apply_lighting(0)
	game.wet_val = 0.0
	game.dusk_val = 0.0
	game.night_val = 0.0
	game.rig.perspective = "3p"
	game._teleport_to(3)
	for i in 3: await process_frame
	game.set_process(false)
	var hero: CharacterVisual = game.player_hero
	var center := hero.global_position
	var camera: Camera3D = game.camera
	camera.fov = 34
	for variant in [1,0,2,3]:
		hero.set_variant(variant)
		hero.rotation.y = 0.0
		hero.update_pose(.015,0.0,true,0.0)
		if not hero.has_student_rig() or hero.classic_avatar or hero.using_local_portrait:
			push_error("Missing public character skeleton")
			failed = true
		camera.global_position = center + Vector3(.38,1.42,-1.48)
		camera.look_at(center + Vector3(0,1.32,0))
		await _shot("student-%d" % variant)
	print("[Release views] complete")
	quit(1 if failed else 0)
