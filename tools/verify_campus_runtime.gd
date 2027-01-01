extends SceneTree

## Copy only into the imported CI project. Run with Xvfb, an isolated XDG_DATA_HOME,
## --rendering-method gl_compatibility --script res://ci_probe.gd -- --output=/absolute/path
## R2 pose resets separate probes; only the recorded W segments are continuous walks.

const MAIN := "res://scenes/main.tscn"
const SIZE := Vector2i(1920, 1080)
const REQUIRED_MESHES := [
	"Classroom101_Interior", "Classroom_StudyDetails", "Classroom_DailyTaskBoard",
	"Classroom_RearBanner", "Campus_StreetDetails", "Campus_StreetScooters",
	"District_Walls_0", "Campus_GardenPlaza", "Campus_GardenBorders", "Bulletin_Face_0", "Bulletin_Face_Back_0", "Campus_ACUnits", "Campus_V502_Facade", "Campus_3D_Frames_Railings",
]

var game
var output := ""
var report := {"timings": [], "shots": [], "walks": [], "variants": [],
	"scope": "Discrete original-scene views and input segments; not a playthrough or GPU benchmark."}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	var sandbox := OS.get_environment("XDG_DATA_HOME").simplify_path()
	var user_dir := OS.get_user_data_dir().simplify_path()
	if not sandbox.is_absolute_path() or not user_dir.begins_with(sandbox + "/") \
			or sandbox == OS.get_environment("HOME").path_join(".local/share"):
		return _fail("Expected an isolated XDG_DATA_HOME")
	if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output) != OK:
		return _fail("Invalid --output directory")
	if DisplayServer.get_name() == "headless" or RenderingServer.get_video_adapter_name().is_empty():
		return _fail("Graphical rendering required")
	if DisplayServer.get_name() != "X11" or RenderingServer.get_rendering_device() != null:
		return _fail("This probe requires X11 + OpenGL compatibility")
	if ProjectSettings.get_setting("application/run/main_scene") != MAIN:
		return _fail("Unexpected main scene")
	report.merge({"scene": MAIN, "sha": OS.get_environment("GITHUB_SHA"),
		"engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"renderer": "gl_compatibility", "adapter": RenderingServer.get_video_adapter_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"compatibility_overrides": ["no TAA/SSAO", "native scale, no dynamic FSR"]})
	if change_scene_to_file(MAIN) != OK:
		return _fail("Cannot load " + MAIN)
	await process_frame
	await process_frame
	game = current_scene
	if not game or not game.has_method("_teleport_to"):
		return _fail("CampusMain script unavailable")
	for system in ["camera", "rig", "input_binder", "campus_root", "player_hero", "interactions",
			"vehicles", "npcs", "missions", "aerial", "hud", "perf", "rpg", "vice", "gta_menu"]:
		if not game.get(system) or not game.get(system).is_inside_tree():
			return _fail("Missing system: " + system)
	root.use_taa = false
	game.env_res.ssao_enabled = false
	game.perf.set_quality_mode(1) # Native resolution only; leave the game's lighting/shadows intact.
	await RenderingServer.frame_post_draw
	var error := _validate_world()
	if not error.is_empty():
		return _fail(error)
	if not game.hud.walk_button.visible or game.hud.radar.visible:
		return _fail("Walking HUD did not start compact")
	var traffic: Node3D = game.vehicles.traffic_cars[0].node
	var initial_pos: Vector3 = traffic.global_position
	if game.leaf_litter.visible or not await _view("campus_plaza"):
		return _fail("Summer plaza failed")
	report.traffic_motion_m = initial_pos.distance_to(traffic.global_position)
	if report.traffic_motion_m < 0.1:
		return _fail("Traffic frozen while on foot")
	_tap(KEY_V)
	await RenderingServer.frame_post_draw
	if game.rig.perspective != "3p" or not game.player_hero.is_visible_in_tree():
		return _fail("V did not reveal the third-person player")
	if not await _exercise_heroes():
		return _fail("Player switch, skin, movement or pose check failed")
	if not await _walk_through_school():
		return _fail("Corridor / classroom input failed at " + str(game.rig.player_pos))
	if not await _details():
		return _fail("Detail view or seasonal transition failed")
	game.hud.visible = true
	if not await _tour():
		return _fail("Tour, map or season control regression")
	if not await _teaching_rounds():
		return _fail("Classroom verification failed at " + str(report.get("current_room", 0)))
	if OS.get_environment("CAMPUS_GAMEPLAY_MEDIA") == "1":
		if not await _record_walk():
			return _fail("Could not capture the 1080p tour")
	var file := FileAccess.open(output.path_join("runtime_metadata.json"), FileAccess.WRITE)
	if not file:
		return _fail("Cannot create runtime metadata")
	file.store_string(JSON.stringify(report, "\t"))
	file.flush()
	if file.get_error() != OK:
		return _fail("Cannot write runtime metadata")
	file.close()
	print("[CampusQA] PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("[CampusQA] FAIL: " + message)
	quit(1)


func _validate_world() -> String:
	var campus: Node3D = game.campus_root
	if campus.name != &"CampusHQ" or campus.scene_file_path != "res://assets/campus_hq.glb":
		return "Missing original campus GLB (layout fallback is not a pass)"
	if game.colliders.is_empty() or game.campus_poly.size() < 3 or game.aerial.aerial_shots.size() != 21:
		return "R2 layout, registration or aerial tracks missing"
	if game.interactions.door_nodes.size() != 109 or game.teaching.rooms.size() != 108:
		return "Missing interactive doors"
	var meshes := campus.find_children("*", "MeshInstance3D", true, false)
	report.mesh_count = meshes.size()
	var missing := REQUIRED_MESHES.duplicate()
	var panes := 0
	var baked := false
	for mi: MeshInstance3D in meshes:
		if not mi.is_visible_in_tree() or not mi.mesh or mi.mesh.get_surface_count() == 0:
			continue
		missing.erase(str(mi.name))
		for i in mi.mesh.get_surface_count():
			var raw_mat := mi.get_active_material(i)
			var finish := raw_mat as ShaderMaterial
			if finish and finish.shader == game.classroom_finish:
				baked = finish.get_shader_parameter("irradiance") is Texture2D and finish.get_shader_parameter("grain") is Texture2D
				if not baked:
					return "Missing teaching shell textures"
				report.finished_shells = int(report.get("finished_shells", 0)) + 1
			elif finish and ((game.facade_pane_shader != null and finish.shader == game.facade_pane_shader) or finish.resource_name.begins_with("Mat_FacadePane")):
				var raw_alpha = finish.get_shader_parameter("base_alpha")
				if raw_alpha != null and (float(raw_alpha) <= 0.0 or float(raw_alpha) >= 1.0):
					return "Opaque teaching-wing glass shader"
				panes += 1
			var mat := raw_mat as BaseMaterial3D
			if mat and mat.resource_name.begins_with("Mat_FacadePane"):
				if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or mat.albedo_color.a >= 1.0:
					return "Opaque teaching-wing glass"
				panes += 1
			if mat and mat.resource_name.begins_with("Mat_CyclesBaked_Classroom101"):
				baked = mat.albedo_texture != null
	report.transparent_surfaces = panes
	if int(report.get("finished_shells", 0)) != 108:
		return "Expected 108 classroom lightmaps, got " + str(report.get("finished_shells", 0))
	if not missing.is_empty() or panes == 0 or not baked:
		return "Missing meshes %s, pane surfaces %d, baked 101 %s" % [missing, panes, baked]
	var trees := {}
	for node: MultiMeshInstance3D in game.find_children("R2Trees_*", "MultiMeshInstance3D", true, false):
		var mm := node.multimesh
		if mm and mm.mesh and mm.mesh.get_surface_count() > 0 and node.is_visible_in_tree():
			var part := str(node.name).get_slice("_", 2)
			trees[part] = trees.get(part, 0) + mm.instance_count
	report.tree_parts = trees
	if game.trees_data.size() != 698 or trees.size() != 3 or trees.values().count(698) != 3:
		return "Missing R2 tree meshes: " + str(trees)
	if not game.vehicles.template_root or game.vehicles.vehicles.is_empty():
		return "Missing vehicle templates"
	for vehicle in game.vehicles.vehicles:
		if not str(vehicle.car_node.name).begins_with("Vehicle_"):
			return "Fallback vehicle: " + str(vehicle.root.name)
	var seated := 0
	var students := 0
	for npc in game.npcs.npcs:
		if npc.visual.is_inside_tree() and npc.visual.has_student_rig():
			students += 1
			if npc.get("seated", false) and npc.visual._sit_mix > 0.95:
				seated += 1
	report.seated_npcs = seated
	if seated != 4:
		return "Missing seated poses " + str(seated)
	report.rigged_npcs = students
	if students < 20:
		return "No rigged students"
	return ""


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _exercise_heroes() -> bool:
	var hero = game.player_hero
	for idx in [0, 1, 2, 3, 4, 0]:
		if not report.variants.is_empty():
			_tap(KEY_U)
			await RenderingServer.frame_post_draw
		var body: Node3D = hero.current_root
		print("[CampusQA] variant ", idx, " -> ", body)
		if hero.variant_idx != idx or not body or not body.is_visible_in_tree():
			return false
		if idx == 4:
			if body != hero.classic_avatar:
				return false
		elif hero.classic_avatar or body.scene_file_path != hero.HERO_PATHS[idx]:
			return false
		report.variants.append(idx)
		if idx not in [0, 2] or report.variants.size() > 5:
			continue
		if not hero.has_student_rig():
			return false
		var skin: Skeleton3D
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			if mi.skin and mi.skin.get_bind_count() > 0 and mi.is_visible_in_tree():
				skin = mi.get_node_or_null(mi.skeleton) as Skeleton3D
				if skin:
					break
		if not skin or skin.find_bone("ShinL") < 0 or skin.find_bone("ForearmR") < 0:
			return false
		if not await _walk(1.8, "walk_uniform_%d" % idx, skin):
			return false
		game.hud.visible = false
		if idx == 2:
			_key(KEY_SHIFT, true)
			var ran := await _walk(3.2, "sprint_uniform", skin)
			_key(KEY_SHIFT, false)
			if not ran or hero._run_mix < 0.3:
				return false
	return true


func _walk(distance: float, label: String, skin: Skeleton3D = null) -> bool:
	var start: Vector3 = game.rig.player_pos
	var reference := {}
	var motion := {}
	if skin:
		for bone in ["ShinL", "ForearmR"]:
			reference[bone] = skin.get_bone_pose_rotation(skin.find_bone(bone))
			motion[bone] = 0.0
	print("[CampusQA] W: ", label)
	_key(KEY_W, true)
	var reached := false
	for i in 180:
		await RenderingServer.frame_post_draw
		for bone in reference:
			var q := skin.get_bone_pose_rotation(skin.find_bone(bone))
			motion[bone] = maxf(motion[bone], q.angle_to(reference[bone]))
		if start.distance_to(game.rig.player_pos) >= distance:
			reached = true
			break
	_key(KEY_W, false)
	print("[CampusQA] moved ", start, " -> ", game.rig.player_pos, ", radians ", motion)
	if not reached or (skin and minf(motion.ShinL, motion.ForearmR) <= 0.01):
		return false
	report.walks.append({"label": label, "from": _xyz(start), "to": _xyz(game.rig.player_pos),
		"max_pose_delta_rad": motion})
	return _capture(label)


func _pose(px: float, pz: float, look_x: float, look_z: float, pitch: float) -> void:
	var p: Vector3 = game._px_to_world(px, pz)
	p.y = game._analytic_ground(p.x, p.z)
	game.rig.reset_pose(p, atan2(px - look_x, pz - look_z), pitch)


func _walk_through_school() -> bool:
	# Between the actual columns of LW1. Then use the original 101 spawn, not an interior warp.
	_pose(617, 649, 617, 634, -0.13)
	if not await _walk(3.1, "west_corridor"):
		return false
	game._teleport_to(3)
	if not await _walk(6.8, "classroom_approach"):
		return false
	var threshold: Vector3 = game._px_to_world(506, 786.1)
	if not game._is_blocked(threshold.x, threshold.z, 0.085):
		return false
	_tap(KEY_E)
	var door: Node3D = game.campus_root.find_child("Door_Classroom1*", true, false)
	for i in 45:
		await RenderingServer.frame_post_draw
		if door and door.rotation.y > deg_to_rad(90.0):
			break
	if not game.interactions.classroom_door_open or not door or door.rotation.y <= deg_to_rad(90.0):
		return false
	report.door_angle_degrees = rad_to_deg(door.rotation.y)
	if game._is_blocked(threshold.x, threshold.z, 0.085):
		return false
	if not await _walk(6.0, "classroom_entry"):
		return false
	var pos: Vector3 = game.rig.player_pos
	var px: Vector2 = game._world_to_px(pos.x, pos.z)
	var wall: Vector3 = game._px_to_world(495, 786.1)
	if not game._is_blocked(wall.x, wall.z, 0.085):
		return false
	var distance: float = game._camera_clearance(game._px_to_world(495, 783) + Vector3.UP * 1.56, Vector3.BACK, 4.2)
	if distance > 0.7:
		return false
	return absf(px.x - 506.0) < 1.0 and px.y < 785.0 and px.y > 770.0


func _details() -> bool:
	# First use the native third-person camera inside 101, then its unobstructed first-person view.
	_pose(495, 774.5, 481, 774.5, -0.08)
	if not await _view("classroom_third_person"):
		return false
	_tap(KEY_V)
	await RenderingServer.frame_post_draw
	if game.rig.perspective != "1p":
		return false
	_pose(506, 774.5, 481, 774.5, -0.065)
	if not await _view("classroom_front"):
		return false
	_pose(487.5, 774.5, 511.1, 774.5, -0.055)
	if not await _view("classroom_rear"):
		return false
	_pose(455, 855, 455, 775, 0.23)
	if not await _view("west_facade"):
		return false
	_pose(725, 725, 755, 655, 0.16)
	if not await _view("main_facade_detail"):
		return false
	_pose(1538, 1113, 1518, 1100, -0.29)
	if not await _view("gate_blossom"):
		return false
	_pose(1058, 1082, 1061, 1069, 0.91)
	if not await _view("avenue_canopy"):
		return false
	_pose(1372, 612, 1152, 370, 0.081)
	if not await _view("campus_horizon"):
		return false
	game._apply_lighting(2)
	if not await _view("horizon_sunset"):
		return false
	_pose(940, 1106, 1380, 1080, 0.04)
	if not await _view("avenue_dusk_district"):
		return false
	game._apply_lighting(0)
	_pose(390, 832, 387, 845, -0.2)
	if not await _view("scooters"):
		return false
	_pose(505, 829, 515, 843, -0.18)
	if not await _view("table_tennis"):
		return false
	_pose(684, 846, 696, 842, -0.19)
	if not await _view("stone_table"):
		return false
	var center: Vector3 = game._px_to_world(696, 842)
	var nearby := 0
	for npc in game.npcs.npcs:
		if npc.visual.is_visible_in_tree() and npc.visual.has_student_rig() \
				and npc.visual.global_position.distance_to(center) < 2.0:
			nearby += 1
	report.stone_table_students = nearby
	if nearby < 2:
		return false
	_tap(KEY_V)
	game._teleport_to(2)
	if not await _view("summer_avenue"):
		return false
	_tap(KEY_K)
	for i in 100:
		await RenderingServer.frame_post_draw
		if game.autumn_val > 0.9:
			break
	if game.autumn_val <= 0.9 or game.rig.perspective != "3p":
		return false
	if not game.leaf_litter.is_visible_in_tree() or game.leaf_litter.get_child_count() == 0:
		return false
	if not await _view("autumn_avenue"):
		return false
	_tap(KEY_K)
	for i in 60:
		await RenderingServer.frame_post_draw
		if game.autumn_val < 0.1:
			break
	return not game.leaf_litter.visible and not game.leaf_particles.emitting


func _tour() -> bool:
	_tap(KEY_F7)
	await RenderingServer.frame_post_draw
	if not game.hud.radar.visible or game.hud.walk_button.visible or not game.vice.arcade_visible:
		return false
	_tap(KEY_F7)
	_tap(KEY_V)
	var stops := [1, 2, 0, 3]
	var names := ["tour_gate", "tour_avenue", "tour_plaza", "tour_classroom"]
	for i in stops.size():
		if i == 1:
			game.hud.walk_button.pressed.emit()
		else:
			_tap(KEY_F6)
		await RenderingServer.frame_post_draw
		if game.tour_index != i or game.hud.spawn_opt.selected != stops[i] or not game.hud.walk_button.visible or game.vice.arcade_visible:
			return false
		if not await _view(names[i]):
			return false
		if i == 2:
			game.hud.visible = false
			_pose(721, 821, 780, 657, 0.12)
			if not await _view("plaza_wide"):
				return false
			game._apply_lighting(2)
			if not await _view("plaza_sunset"):
				return false
			_pose(746, 745, 784, 658, 0.11)
			if not await _view("plaza_dusk_hero"):
				return false
			game._apply_lighting(0)
			game.hud.visible = true
	report.tour_stops = names
	return true


# The directory buttons select a landing, not the room interior. Exercise
# the game movement resolver through every individual doorway in both directions.
func _teaching_rounds() -> bool:
	var plan = game.teaching
	var checks := []
	_tap(KEY_F8)
	await RenderingServer.frame_post_draw
	if not plan.panel.visible or plan.buttons.size() != 27 or plan.floor_buttons.size() != 4:
		return false
	if not await _view("classroom_directory"):
		return false
	var models := {}
	for mi: MeshInstance3D in game.campus_root.find_children("*", "MeshInstance3D", true, false):
		models[str(mi.name)] = mi
	for fl in 4:
		for button: Button in plan.buttons:
			var n := (fl+1)*100+int(button.get_meta("suffix"))
			report.current_room = n
			if not plan.panel.visible:
				game._open_directory()
			plan.floor_buttons[fl].pressed.emit()
			button.pressed.emit()
			var room: Dictionary = plan.rooms[n]
			var door: Dictionary = room.door
			if plan.panel.visible or plan.level != fl or game.rig.player_pos.distance_to(room.landing) > 0.01:
				return false
			var prefix := "Classroom_" if n == 101 else "Classroom_%d_" % n
			for part in ["StudyDetails","Schoolbags","Chalkboard","DailyTaskBoard","RearBanner","PodiumScreen","WallCharts"]:
				var mi := models.get(prefix + part) as MeshInstance3D
				if not mi or not mi.mesh or not mi.is_visible_in_tree():
					print("[CampusQA] missing ",prefix,part)
					return false
				var centre: Vector3 = mi.global_transform * mi.get_aabb().get_center()
				if centre.distance_to(room.landing) > 14.0:
					print("[CampusQA] displaced ",prefix,part,centre)
					return false
			if door.open: # 101 was opened in the continuous keyboard check.
				game.interactions.trigger_interact(room.landing, game.camera)
				game.interactions.step(.15, room.landing, game.camera, game._analytic_ground)
			var target: Vector3 = room.landing
			target.z = room.hinge.z
			if not game._is_blocked(target.x,target.z,target.y):
				print("[CampusQA] door did not block ",n)
				return false
			game._handle_interact()
			game.interactions.step(.15, room.landing, game.camera, game._analytic_ground)
			if not door.open or door.angle < 1.57 or game._is_blocked(target.x,target.z,target.y):
				print("[CampusQA] could not open ",n)
				return false
			# The same threshold one storey away must still collide.
			var other_floor := (fl+1)%4
			var other: Dictionary = plan.rooms[100*(other_floor+1)+n%100]
			if other.door.open or not game._is_blocked(target.x, target.z, other.landing.y):
				print("[CampusQA] door state leaked ",n," -> ",other.number)
				return false
			game._resolve_horizontal(0, -3.3*room.side)
			var inside: Vector3 = game.rig.player_pos
			if absf(inside.z-target.z) < 1.60 or absf(game._analytic_ground(inside.x,inside.z)-inside.y) > .01:
				print("[CampusQA] blocked entry ",n,inside,target)
				return false
			if n in [205, 319, 422, 427]:
				game.hud.visible = false
				var centre: Vector3 = game._px_to_world(float(room.mid)+10*room.side*room.sx, float(room.front)-12.5*room.side)
				game.rig.reset_pose(Vector3(centre.x,inside.y,centre.z), PI/2.0 if room.side > 0 else -PI/2.0, -0.075)
				if not await _view("classroom_%d" % n):
					return false
				game.rig.reset_pose(inside, 0 if room.side > 0 else PI, 0)
				game.hud.visible = true
			game._resolve_horizontal(0, 3.3*room.side)
			if game.rig.player_pos.distance_to(room.landing) > .04:
				return false
			game._handle_interact()
			game.interactions.step(.15, room.landing, game.camera, game._analytic_ground)
			if door.open or not game._is_blocked(target.x,target.z,target.y):
				return false
			checks.append({"number":n, "wing":room.block, "entry":_xyz(inside), "subject":room.subject})
	report.classrooms = checks
	report.independent_thresholds = checks.size()
	if not _check_landings():
		return false
	game._visit_room(401)
	game.hud.visible = false
	_pose(521,791.2,490,787.0,-0.05)
	if not await _view("fourth_floor_gallery"):
		return false
	game._apply_lighting(2)
	_pose(490,792,630,992,0.047)
	if not await _view("balcony_dusk"):
		return false
	game._apply_lighting(0)
	game.hud.visible = true
	report.erase("current_room")
	game._teleport_to(0)
	print("[CampusQA] verified entrances and returns ",checks.size())
	return checks.size() == 108


# Operate the end-of-corridor controls at each floor and walk against the guard rails.
func _check_landings() -> bool:
	var plan = game.teaching
	var landings := []
	for wing: Dictionary in plan.blocks:
		var suffix := int(wing.rooms.back())
		for fl in 4:
			var n := (fl+1)*100+suffix
			report.current_room = n
			game._visit_room(n)
			var room: Dictionary = plan.rooms[n]
			var lift: Vector3 = game._px_to_world(wing.lift, wing.front + 3.9*wing.side)
			lift.y = room.landing.y
			game._resolve_horizontal(lift.x-room.landing.x,0)
			if game.rig.player_pos.distance_to(lift) > .04:
				print("[CampusQA] corridor blocked before lift ",n,game.rig.player_pos,lift)
				return false
			if fl > 0:
				game._resolve_horizontal(0,2.3*wing.side)
				var rail_pos: Vector2 = game._world_to_px(game.rig.player_pos.x,game.rig.player_pos.z)
				if (rail_pos.y-wing.front)*wing.side > 6.01 or absf(plan.ground(rail_pos)-lift.y) > .01:
					return false
				game._resolve_horizontal(0,lift.z-game.rig.player_pos.z)
			game._handle_interact()
			if not plan.panel.visible or plan.selection != fl:
				print("[CampusQA] could not use lift ",n)
				return false
			var dest := (fl+1)%4
			plan.floor_buttons[dest].pressed.emit()
			for button: Button in plan.buttons:
				if int(button.get_meta("suffix")) == suffix:
					button.pressed.emit()
					break
			var dest_n := (dest+1)*100+suffix
			if plan.panel.visible or plan.level != dest or game.rig.player_pos.distance_to(plan.rooms[dest_n].landing) > .01:
				return false
			landings.append([n,dest_n])
	report.lift_transitions = landings
	print("[CampusQA] verified corridor lift transitions ",landings.size())
	return landings.size() == 32


# A separate sequence of scripted camera takes in the actual running scene.
# Keep this separate from the input checks above, with no post-render substitutions.
func _record_walk() -> bool:
	var folder := OS.get_environment("RUNNER_TEMP").path_join("campus-reel")
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	if game.rig.perspective != "1p":
		return false
	game.hud.visible = false
	game.companion_enabled = false
	game.rig.feel_mode = 1
	var takes := [
		[Vector2(706, 825), Vector2(738, 825), Vector2(781, 655), 0.125],
		[Vector2(1056, 1105), Vector2(1038, 1105), Vector2(789, 1106), 0.025],
		[Vector2(1038, 1105), Vector2(1020, 1105), Vector2(789, 1106), 0.025],
		[Vector2(682, 849), Vector2(684, 837), Vector2(696, 842), -0.17],
		[Vector2(506, 774.5), Vector2(496, 774.5), Vector2(481, 774.5), -0.07],
	]
	var frame := 0
	for i in takes.size():
		var take: Array = takes[i]
		var start: Vector2 = take[0]
		var end: Vector2 = take[1]
		var target: Vector2 = take[2]
		if i == 2:
			_tap(KEY_K)
		if i == 3:
			game._apply_lighting(2)
		if i == 4:
			game._apply_lighting(0)
		for k in 36:
			var p := start.lerp(end, k / 36.0)
			_pose(p.x, p.y, target.x, target.y, float(take[3]))
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if shot.get_size() != SIZE or shot.save_jpg(folder.path_join("%04d.jpg" % frame), 0.96) != OK:
				return false
			frame += 1
	report.reel = {"frames": frame, "fps": 15, "camera": "scripted in-engine"}
	return frame == 180


func _view(label: String) -> bool:
	var started := Time.get_ticks_msec()
	for i in 3:
		await RenderingServer.frame_post_draw
	report.timings.append({"label": label, "ms_per_frame": (Time.get_ticks_msec() - started) / 3.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)})
	return _capture(label)


func _xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _capture(label: String) -> bool:
	var camera: Camera3D = game.camera
	if root.get_camera_3d() != camera or game.rig.app_mode != "walk":
		return false
	if game.rig.perspective == "3p" and not camera.is_position_in_frustum(game.rig.player_pos + Vector3.UP):
		return false
	var image := root.get_texture().get_image()
	if not image or image.is_empty() or image.get_size() != SIZE:
		return false
	# Exclude the HUD margins. This rejects blank frames, not visual defects; inspect the PNGs too.
	var samples := {}
	for y in range(240, 850, 30):
		for x in range(380, 1540, 40):
			samples[image.get_pixel(x, y).to_rgba32()] = true
	var filename := label + ".png"
	if label == "classroom_front":
		var sum_light := 0.0
		for y in range(540, 900, 6):
			for x in range(400, 1520, 8):
				sum_light += image.get_pixel(x, y).get_luminance()
		report.classroom_desk_luminance = sum_light / 8400.0
		print("[CampusQA] classroom desk luminance ", report.classroom_desk_luminance)
	if label == "campus_plaza":
		var clipped := []
		for left in [270, 1210]:
			var count := 0
			for y in range(250, 600):
				for x in range(left, left + 445):
					var c := image.get_pixel(x, y)
					if mini(c.r8, mini(c.g8, c.b8)) >= 250:
						count += 1
			clipped.append(count / 155750.0)
		report.facade_near_white = clipped
		print("[CampusQA] near-white facade fractions ", clipped)
		if maxf(clipped[0], clipped[1]) > 0.20:
			image.save_png(output.path_join("facade_regression.png"))
			return false
	if samples.size() < 32 or image.save_png(output.path_join(filename)) != OK:
		return false
	report.shots.append({"file": filename, "width": image.get_width(), "height": image.get_height(),
		"position": _xyz(camera.global_position), "rotation": _xyz(camera.global_rotation),
		"fov": camera.fov, "player": _xyz(game.rig.player_pos), "variant": game.player_hero.variant_idx,
		"mode": game.rig.perspective, "hud": game.hud.visible, "lighting": game.lighting_idx,
		"autumn": game.autumn_val, "scale": root.scaling_3d_scale, "msaa": root.msaa_3d,
		"taa": root.use_taa, "ssao": game.env_res.ssao_enabled, "frame": Engine.get_frames_drawn()})
	print("[CampusQA] captured ", filename)
	return true
