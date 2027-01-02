extends SceneTree
var game
var errors := 0
var cues := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		print("[Feel] FAIL ",reason)
		errors += 1

func _sample(rig: CameraRig, dt: float) -> void:
	rig.step(dt,game.camera,game._analytic_ground,game._resolve_horizontal,game._camera_clearance,game._ceiling_at)

func _run() -> void:
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	check(root.gui_get_focus_owner() == game.title_screen.resume_button,"cover focus")
	game._enter_campus()
	if OS.get_environment("CAMPUS_GAMEPLAY_MEDIA") == "1" or ResourceLoader.exists("res://audio/amb_breeze.wav"):
		check(game.audio.get_child_count() == 16, "campus audio inventory")
		for player: AudioStreamPlayer in game.audio.get_children():
			check(player.stream is AudioStreamWAV and player.stream.get_length() > 0, "loaded " + str(player.name))
			check(player.bus == GameSettings.SFX_BUS, "sound effects bus")
		for ambience: AudioStreamPlayer in [game.audio.amb_breeze, game.audio.amb_birds, game.audio.amb_rain]:
			var wave := ambience.stream as AudioStreamWAV
			check(wave != null and wave.loop_mode == AudioStreamWAV.LOOP_FORWARD and wave.loop_end > wave.loop_begin, "ambient loop")
			check(ambience.playing == (AudioServer.get_driver_name() != "Dummy"), "audio device playback")
	var rig: CameraRig = game.rig
	rig.step_triggered.connect(func(_p, _s, _amount): cues += 1)
	for hz in [30,60,120]:
		game._teleport_to(0)
		var dt: float = 1.0 / hz
		var y0 := rig.yaw
		rig.target_yaw += 1.0
		for frame in roundi(hz*.1): _sample(rig,dt)
		check(absf(rig.yaw-y0-(1.0-exp(-2.8))) < .001,"turn %d" % hz)
		cues = 0
		rig.virtual_jump = true
		for frame in hz*2: _sample(rig,dt)
		check(cues == 1 and rig.on_ground and absf(rig.landing_dip) < .002,"held jump %d" % hz)
		rig.virtual_jump = false
		_sample(rig,dt)
	game._on_settings_changed("motion_scale",0.0)
	rig.virtual_jump = true
	for i in 60:
		_sample(rig,1.0/60.0)
		check(is_zero_approx(rig.landing_dip),"motion disabled")
	rig.virtual_jump = false
	game.wet_rain = true
	game.camera.global_position = game._px_to_world(496,775) + Vector3.UP * 1.6
	game._update_weather(.02,true)
	check(not game.rain_particles.visible and not game.rain_particles.emitting and game.audio.shelter == 1.0,"classroom shelter")
	game.camera.global_position = game._px_to_world(781,828) + Vector3.UP * 1.6
	game._update_weather(.02,true)
	check(game.rain_particles.visible and game.rain_particles.emitting and game.audio.shelter == 0.0,"outdoor rain")
	game.wet_rain = false
	var touch: MobileTouchHud = game.touch_hud
	if not touch.active_enabled: touch.toggle_enabled()
	touch._begin_touch(0,touch.joy_center+Vector2.UP*touch.joy_radius*.9)
	touch._begin_touch(1,touch.btn_jump.get_global_rect().get_center())
	check(touch.joy_vec.y < -.5 and touch.jump_held,"multi-touch move and jump")
	game._open_book(8)
	check(touch.joy_vec == Vector2.ZERO and not touch.jump_held,"pause cancels all touches")
	for i in 9:
		game.gta_menu._switch_tab(i)
		var focus := root.gui_get_focus_owner()
		check(is_instance_valid(focus) and game.gta_menu.panel.is_ancestor_of(focus),"tab focus %d" % i)
	var back := InputEventJoypadButton.new()
	back.pressed = true
	back.button_index = JOY_BUTTON_B
	game.gta_menu._input(back)
	check(not game.gta_menu.menu_open,"controller back")
	game._open_directory()
	check(game.teaching.buttons[0].has_focus(),"directory focus")
	game._close_directory()
	print("[Feel] failures=",errors)
	quit(1 if errors else 0)
