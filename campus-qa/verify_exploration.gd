extends SceneTree
## Run with an isolated user data directory. Exercises the same scene, menu and controls as a player.
const JOURNAL := "user://campus_journal.cfg"
var game
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		print("[Exploration] FAIL ", reason)
		errors += 1


func _key() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = game.input_binder.get_keycode("interact")
	game._input(key)


func _tap() -> void:
	var button: Button = game.touch_hud.btn_interact
	check(button.is_visible_in_tree(), "touch interaction visible")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = button.get_global_rect().get_center()
	touch.pressed = true
	game.touch_hud._input(touch)
	touch.pressed = false
	game.touch_hud._input(touch)


func _button(title: String) -> Button:
	for item: Button in game.gta_menu.content_vbox.find_children("*", "Button", true, false):
		if item.text.contains(title): return item
	return null


func _walk_to(point: Vector3) -> void:
	var offset: Vector3 = point - game.rig.player_pos
	var steps := maxi(1, ceili(offset.length() / 0.25))
	for frame in steps:
		game._resolve_horizontal(offset.x / steps, offset.z / steps)
		game.exploration.step(game, 0.05)
	check(game.rig.player_pos.distance_to(point) < 0.25, "walkable segment to %s" % point)


func _arrive(i: int, approach: Vector3) -> void:
	var stop: Dictionary = game.exploration.STOPS[i]
	var point: Vector3 = game.exploration.points[i]
	check(game._safe_exit(point), "safe stop " + str(stop.title))
	check(game._safe_exit(point + approach), "safe approach " + str(stop.title))
	game._open_book(8)
	var button := _button(stop.title)
	check(button != null and not button.disabled and button.text.contains("导航"), "navigation button " + str(stop.title))
	if button:
		button.pressed.emit()
	check(not game.gta_menu.menu_open, "navigation closes the journal")
	check(game.missions.custom_gps_active and game.missions.custom_gps_target.is_equal_approx(point), "waypoint " + str(stop.title))
	check(game.exploration.tracking(game).contains(stop.title), "tracker " + str(stop.title))
	game.rig.reset_pose(point + approach, 0.0, -0.18)
	game.rig.on_ground = true
	_walk_to(point)
	game._process(0.02)
	check(not game.missions.custom_gps_active, "waypoint clears at " + str(stop.title))
	check(game.hud.prompt_panel.visible and game.hud.prompt_label.text.contains(stop.title), "real HUD prompt " + str(stop.title))


func _run() -> void:
	var previous := ConfigFile.new()
	var had_save := FileAccess.file_exists(JOURNAL)
	if had_save and previous.load(JOURNAL) != OK:
		push_error("Cannot back up the existing test journal")
		quit(1)
		return
	var legacy := ConfigFile.new()
	legacy.set_value("journal", "version", 1)
	legacy.set_value("journal", "walk_step", 1)
	legacy.set_value("journal", "found", ["gate"])
	if legacy.save(JOURNAL) != OK or change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	game.set_process(false)
	game._enter_campus()
	var activity = game.exploration
	check(game.journal.has_save and game.missions.walk_step == 1 and game.interactions.discovered.has("gate"), "legacy journal loads")
	check(activity.stamps.is_empty() and not activity.complete(), "legacy progress starts empty")
	activity.restore(["flag", null, "unknown", "flag", 42], INF)
	check(activity.stamps.size() == 1 and activity.stamps[0] == "flag" and activity.best_seconds == 0, "invalid and duplicate IDs ignored")
	game.journal.restore(game)
	game._journal_action("mission", 8)
	game._open_book(8)
	await process_frame
	var blocked := _button("石桌阅读")
	check(blocked != null and blocked.disabled, "other mission has priority")
	game._journal_action("explore", 0)
	check(game.missions.mission_id == 8 and game.gta_menu.menu_open, "active mission preserved")
	game._journal_action("mission", 0)

	# Visit in non-list order. Arrival by itself never awards a stamp.
	_arrive(3, Vector3.BACK * 5)
	game.rig.yaw = PI
	game.rig.target_yaw = PI
	_key()
	_key()
	check(activity.stamps.is_empty(), "flag must be in front")
	game.rig.reset_pose(game.rig.player_pos, 0.0, -0.18)
	_key()
	check(activity.stamps.has("flag"), "flag framing")

	_arrive(2, Vector3.BACK * 5)
	_key()
	_walk_to(game._px_to_world(985, 651))
	check(activity.stamps.has("gallery"), "covered walk")
	activity.restore([], 0)
	game.journal.restore(game)
	check(activity.stamps.size() == 2 and activity.stamps.has("gallery") and activity.stamps.has("flag"), "partial progress autosaved")

	_arrive(4, Vector3.BACK * 5)
	_key()
	_walk_to(game._px_to_world(1491, 381))
	check(not activity.stamps.has("relay"), "outbound leg alone gives no stamp")
	_walk_to(activity.points[4])
	check(activity.stamps.has("relay") and activity.best_seconds > 0.0, "timed return run")
	var best: float = activity.best_seconds

	_arrive(0, Vector3.LEFT * 5)
	_key()
	check(not activity.stamps.has("reading"), "first page only")
	_key()
	_key()
	_key()
	check(activity.stamps.size() == 4 and activity.stamps.has("reading") and not activity.complete(), "repeat reading has no extra reward")

	if not game.touch_hud.active_enabled:
		game.hud.set_touch_ui(game.touch_hud.toggle_enabled())
	_arrive(1, Vector3.BACK * 5)
	_tap()
	_tap()
	check(not activity.complete(), "early shot ignored")
	for n in 3:
		for frame in 22: activity.step(game, 0.05)
		game._process(0.02)
		check(game.hud.prompt_label.text.contains("现在回球"), "rally timing prompt %d" % n)
		_tap()
	check(activity.complete() and activity.stamps.size() == 5, "five stamps collected")
	check(game.hud.toast_label.text.contains("快速回访"), "unlock feedback")
	activity.restore([], 0)
	game.journal.restore(game)
	check(activity.complete() and is_equal_approx(activity.best_seconds, best), "reward and record restored")
	check(game.missions.walk_step == 1, "other route progress preserved")
	game._open_book(8)
	await process_frame
	await process_frame
	for stop: Dictionary in activity.STOPS:
		var reward := _button(stop.title)
		check(reward != null and reward.text.contains("快速回访"), "reward button " + str(stop.title))
		if reward:
			check(reward.position.x + reward.size.x <= reward.get_parent().size.x + 1, "reward fits row")
	var visit := _button("田径场终点")
	if visit: visit.pressed.emit()
	check(not game.gta_menu.menu_open and game.rig.player_pos.is_equal_approx(activity.points[4]), "fast revisit via journal")
	_key()
	activity.step(game, 2.0)
	_walk_to(game._px_to_world(1491, 381))
	_walk_to(activity.points[4])
	check(is_equal_approx(activity.best_seconds, best) and activity.stamps.size() == 5, "slower replay keeps record")
	activity.restore([], 0.0)
	game.journal.restore(game)
	check(game.rig.player_pos.distance_to(activity.points[4]) < 0.05, "fast revisit checkpoint saved")
	if had_save:
		check(previous.save(JOURNAL) == OK, "restore prior journal")
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(JOURNAL))
	print("[Exploration] failures=", errors)
	quit(1 if errors else 0)
