extends SceneTree
## After the asset import, run with --headless --path godot-campus --script <absolute path>.
## No rendering or teleport-to-interior shortcuts: use the actual walk resolver.
var game
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		errors.append(reason)
		print("[Navigation] FAIL ", reason)

func _at(p: Vector2) -> Vector3:
	var v: Vector3 = game._px_to_world(p.x,p.y)
	v.y = game._analytic_ground(v.x,v.z)
	return v

func _walk(delta: Vector2) -> void:
	var n := maxi(1,ceili(delta.length() / .14))
	for j in n:
		game._resolve_horizontal(delta.x/n,delta.y/n)
		var v: Vector3 = game.rig.player_pos
		game.rig.player_pos.y = game._analytic_ground(v.x,v.z)

func _run() -> void:
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	game = current_scene
	if not game or not game.get("campus_root") or not game.get("player_hero"):
		quit(1)
		return
	game._enter_campus()
	_check(game.campus_root.scene_file_path == "res://assets/campus_hq.glb", "campus asset")
	_check(game.interactions.door_nodes.size() == 109,"animated doors")
	_check(game.trees_data.size() == 698,"tree records")
	for tree: Array in game.trees_data:
		_check(game.commons.tree_hit(Vector2(tree[0],tree[1]),.36),"tree grid")
	var tree_parts := [0,0,0]
	var shoot_count := 0
	var batches := game.find_children("R2Trees_*", "MultiMeshInstance3D", true, false) as Array
	for batch: MultiMeshInstance3D in batches:
		var part := int(str(batch.name).get_slice("_",2))
		tree_parts[part] += batch.multimesh.instance_count
		_check(batch.custom_aabb.has_volume(),"tree bounds")
		if batch.visibility_range_end < 130.0:
			shoot_count += batch.multimesh.instance_count
			_check(batch.multimesh.mesh.surface_get_material(0).resource_name == "Tree_Branches", "keep distant leaves")
	_check(tree_parts == [698,698,698] and shoot_count == 698,"tree detail distribution")
	_check(batches.size() <= 84, "tree batch budget")
	var plan_data: Dictionary = game._read_json("res://data/trackside.json", {})
	_check(plan_data.get("fence_runs", []).size() == 7, "fence data")
	for run: Array in plan_data.get("fence_runs", []):
		var middle := _at(Vector2(run[0]+run[2], run[1]+run[3]) * .5)
		_check(game._is_blocked(middle.x, middle.z, middle.y),"track fence" + str(run))
	for point in [Vector2(1515,323), Vector2(1515,443), Vector2(1515,566), Vector2(1297,141), Vector2(1408,141), Vector2(1222,440), Vector2(1210,450)]:
		var gap := _at(point)
		_check(not game._is_blocked(gap.x, gap.z, gap.y), "field opening " + str(point))
	for point in [Vector2(1353,208), Vector2(461,843), Vector2(696,842), Vector2(962,702)]:
		var prop := _at(point)
		_check(game._is_blocked(prop.x, prop.z, prop.y), "prop " + str(point))
	for spawn: Dictionary in game.SPAWNS:
		var pos := _at(spawn.px)
		_check(not game._is_blocked(pos.x, pos.z, pos.y), "spawn " + str(spawn.id))
	var hero = game.player_hero
	_check(hero.variant_idx == 1 and not hero.classic_avatar,"default sailor outfit")
	var local := OS.get_cmdline_user_args().has("--expect-local")
	_check(hero.using_local_portrait == local and not game.companion_hero.using_local_portrait,"local portrait scope")
	if local:
		_check(hero.has_student_rig(),"portrait rig")
	else:
		_check(hero.current_root.scene_file_path == hero.HERO_PATHS[1],"sailor model")
	for idx in [2,3,4,0,1]:
		hero.cycle_variant()
		if idx != 4:
			_check(hero.has_student_rig(), "skinned character %d" % idx)
			if hero.has_student_rig():
				var knee: int = hero._rig.find_bone("ShinL")
				var initial: Quaternion = hero._rig.get_bone_pose_rotation(knee)
				var peak := 0.0
				for frame in 48:
					hero.update_pose(1.0/60.0, 4.2,true,0.0)
					peak = maxf(peak,initial.angle_to(hero._rig.get_bone_pose_rotation(knee)))
				_check(peak > .1, "running pose %d" % idx)
		_check(hero.variant_idx == idx and hero.using_local_portrait == (local and idx == 1),"cycle %d" % idx)
		_check(hero.current_root != null and (idx == 4 or hero.classic_avatar == null),"model %d" % idx)
	if local:
		_check(hero.has_student_rig(),"portrait rig after switching")
		var hair: int = hero._rig.find_bone("HairBack")
		var rest: Quaternion = hero._rig.get_bone_pose_rotation(hair)
		var max_delta := 0.0
		for frame in 60:
			hero.update_pose(1.0/60.0,4.5,true,0.0,false)
			var pose: Quaternion = hero._rig.get_bone_pose_rotation(hair)
			max_delta = maxf(max_delta,pose.angle_to(rest))
		_check(max_delta > .001 and max_delta < .25,"hair motion")
		print("[Navigation] hair max delta (rad) ",max_delta)
	var plan = game.commons
	_check(plan.halls.size() == 23,"hall count")
	for hall: Dictionary in plan.halls:
		var label := str(hall.key) + str(hall.front)
		var dir: Vector2 = hall.inward
		var depth := float(hall.d)+4.0 if hall.through else minf(11,float(hall.d)-3.0)
		var start := _at(hall.front-dir*(hall.arc+4.0))
		var end := _at(hall.front+dir*depth)
		var delta: Vector2 = dir * (depth+hall.arc+4.0) * game.m_per_px
		var lintel := _at(hall.front+dir*.5)
		_check(absf(game._ceiling_at(lintel.x,lintel.z)-hall.floor-2.42)<.01,label+" lintel")
		game.rig.reset_pose(start,0,0)
		_walk(delta)
		_check(game.rig.player_pos.distance_to(end)<.04,label+" entry: "+str(game.rig.player_pos)+" expected "+str(end))
		_walk(-delta)
		_check(game.rig.player_pos.distance_to(start)<.04,label+" return")
		for side in [-1,1]:
			var right: Vector2 = hall.right * side
			var jamb := _at(hall.front+right*6.0)
			_check(game._is_blocked(jamb.x,jamb.z,jamb.y), label+" wall")
			var inside := _at(hall.front+dir*3.0)
			var ray := Vector3(right.x,0,right.y)
			var limit: float = game._camera_clearance(inside+Vector3.UP*1.5,ray,14.0)
			_check(limit < hall.w*game.m_per_px+.12,label+" camera "+str(side))
			game.rig.reset_pose(inside,0,0)
			game._resolve_horizontal(ray.x*13.0,ray.z*13.0)
			_check(game.rig.player_pos.distance_to(inside) < hall.w*game.m_per_px,label+" high-speed wall")
	var landing := _at(Vector2(781.5,660))
	game.rig.reset_pose(landing,0,0)
	game._resolve_horizontal(0,-3.2)
	_check(game.rig.player_pos.z > 0.25,"closed lobby")
	game.rig.reset_pose(landing,0,0)
	game.interactions.trigger_interact(landing,game.camera)
	game.interactions.step(.15,landing,game.camera,game._analytic_ground)
	_walk(Vector2(0,-3.2))
	_check(game.rig.player_pos.z < -1.4,"open lobby")
	_walk(Vector2(0,3.2))
	_check(game.rig.player_pos.distance_to(landing)<.04,"lobby return")
	_check(game.teaching.rooms.size()==108,"classroom count")
	for number in game.teaching.rooms:
		var room: Dictionary = game.teaching.rooms[number]
		game._visit_room(number)
		var x: float = room.landing.x
		var z: float = room.hinge.z
		_check(game._is_blocked(x,z,room.landing.y),"closed %d" % number)
		game.interactions.trigger_interact(room.landing,game.camera)
		game.interactions.step(.15,room.landing,game.camera,game._analytic_ground)
		game._resolve_horizontal(0,-3.3*room.side)
		_check(absf(game.rig.player_pos.z-z)>1.6 and room.door.open,"enter %d" % number)
		game._resolve_horizontal(0,3.3*room.side)
		_check(game.rig.player_pos.distance_to(room.landing)<.04,"exit %d" % number)
		game.interactions.trigger_interact(room.landing,game.camera)
		game.interactions.step(.15,room.landing,game.camera,game._analytic_ground)
		_check(game._is_blocked(x,z,room.landing.y),"reclose %d" % number)
	print("[Navigation] public=",plan.halls.size()," + lobby, classrooms=",game.teaching.rooms.size()," local=",local," failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
