extends SceneTree
## Environment review only. No player, costume or performance acceptance.
var game
var folder := OS.get_environment("CAMPUS_SHOTS")
func _initialize() -> void:
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_webp(folder.path_join(label+".webp"),true,.94) != OK:
		push_error("No capture: " + label)
		quit(1)

func _run() -> void:
	if folder.is_empty() or change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	if game.campus_root.scene_file_path != "res://assets/campus_hq.glb" or game.interactions.door_nodes.size() != 109:
		push_error("Expected campus mesh and 109 working doors")
		quit(1)
		return
	print("[World] door nodes: ",game.interactions.door_nodes.size()," trees: ",game.trees_data.size())
	await _shot("01-title")
	game._enter_campus()
	game.rig.perspective = "1p"
	game.companion_enabled = false
	game.companion_hero.hide()
	game.npcs.hide()
	game.hud.set_walk_mode(true)
	game._teleport_to(0)
	await _shot("02-plaza")
	game._open_book(0)
	await _shot("03-map")
	game.gta_menu.set_open(false)
	game.hud.hide()
	game._teleport_to(2)
	await _shot("04-avenue")
	game._visit_room(101)
	game.hud.hide()
	await _shot("05-corridor")
	game._teleport_to(1)
	await _shot("06-gate")
	quit(0)
