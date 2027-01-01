extends SceneTree
## Isolated user data only. Exercises the same signals and save paths as the live book.
var game
var errors := 0
func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		print("[Journal] FAIL ",label)

func _run() -> void:
	var sandbox := OS.get_environment("XDG_DATA_HOME").simplify_path()
	if not sandbox.is_absolute_path() or not OS.get_user_data_dir().simplify_path().begins_with(sandbox + "/") or FileAccess.file_exists("user://campus_journal.cfg"):
		quit(2)
		return
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	_check(game.title_screen.visible and not game.hud.visible,"title layer")
	game.title_screen.settings_requested.emit()
	_check(game.gta_menu.menu_open and game.gta_menu.current_tab == 7,"settings from title")
	game.gta_menu.set_open(false)
	_check(game.title_screen.visible and not game.mouse_captured,"return to title")
	game.title_screen.play_requested.emit()
	await process_frame
	await process_frame
	_check(game.rig.perspective == "3p" and game.hud.radar.visible,"third person with radar")
	var cash: int = game.rpg.cash
	game.interactions.discovery_updated.emit(1,12,"敲铃")
	_check(game.rpg.cash == cash,"bell cannot mint landmark rewards")
	var spawn: Vector3 = game.rig.player_pos
	game._open_book(0)
	game.gta_menu.journal_action.emit("travel",1)
	_check(game.rig.player_pos == spawn and game.gta_menu.menu_open,"locked travel")
	game.gta_menu.journal_action.emit("navigate",1)
	_check(game.missions.custom_gps_active and not game.gta_menu.menu_open,"waypoint")
	game._open_book(0)
	game.gta_menu.journal_action.emit("clear_gps",-1)
	_check(not game.missions.has_active_target and not game.missions.custom_gps_active,"clear waypoint")
	for i in [1,2,3,4,5,6,7,8,0]:
		game._open_book(8)
		game.gta_menu.journal_action.emit("mission",i)
		_check(game.missions.mission_id == i and not game.gta_menu.menu_open,"select %d" % i)
	game._journal_action("mission",2)
	game._open_book(8)
	var clock: float = game.missions.bball_timer
	for frame in 5: await process_frame
	_check(game.missions.bball_timer == clock and game.rig.player_pos == spawn,"paused clock and player")
	for tab in [0,1,2,3,4,5,6,7,8,0]:
		game.gta_menu._switch_tab(tab)
		await process_frame
		game._refresh_book()
		_check(game.gta_menu.current_tab == tab,"page navigation")
	game.gta_menu.journal_action.emit("mission",8)
	var spots: Array = game.interactions.landmarks
	game.missions.step_missions(0.01,spots[10].pos,0,spots,game.rpg)
	_check(game.missions.walk_step == 1,"first route stop")
	_check(game._save_session(),"write checkpoint")
	game.missions.walk_step = 0
	game.missions.mission_id = 0
	game.journal.restore(game)
	_check(game.missions.walk_step == 1 and game.missions.mission_id == 8,"restore tracking")
	var reward: int = game.rpg.cash
	for i in [2,1]: game.missions.step_missions(0.02,spots[i].pos,0,spots,game.rpg)
	_check(game.missions.walk_done and game.missions.mission_id == 0 and game.rpg.cash == reward+100,"route completion")
	game._journal_action("mission",8)
	for i in [10,2,1]: game.missions.step_missions(0.02,spots[i].pos,0,spots,game.rpg)
	_check(game.rpg.cash == reward+100,"one-time route bonus")
	game.interactions.step(.01,spots[1].pos,game.camera,game._analytic_ground)
	game._journal_action("travel",1)
	_check(game.rig.player_pos.distance_to(spots[1].pos) < 2.0,"discovered travel")
	game._handle_quick_action("photo")
	await process_frame
	_check(game.rig.app_mode == "photo","enter camera")
	game._handle_quick_action("filter")
	game._handle_quick_action("photo")
	_check(game.rig.app_mode == "walk","exit camera")
	game._open_book(8)
	game.gta_menu.journal_action.emit("title",-1)
	_check(game.title_screen.visible and game.journal.has_save,"save and return")
	print("[Journal] failures=",errors)
	quit(1 if errors else 0)
