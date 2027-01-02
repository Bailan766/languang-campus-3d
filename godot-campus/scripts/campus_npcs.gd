class_name CampusNPCs
extends Node3D

## Walkable loops around the plaza, teaching wings, courts, track and garden.
## Keep the long north/south legs outside the classroom footprints.
const PATROL_ROUTES := [
	[Vector2(757, 777), Vector2(757, 1090), Vector2(806, 1090), Vector2(806, 777)],
	[Vector2(678, 817), Vector2(614, 817), Vector2(614, 696), Vector2(678, 696)],
	[Vector2(885, 825), Vector2(949, 825), Vector2(949, 692), Vector2(885, 692)],
	[Vector2(1260, 880), Vector2(1420, 880), Vector2(1420, 740), Vector2(1260, 740)],
	[Vector2(1220, 520), Vector2(1220, 340), Vector2(1440, 340), Vector2(1440, 520)],
	[Vector2(741, 262), Vector2(756, 175), Vector2(892, 200), Vector2(824, 264)],
]
const PAIR_ROUTES := [
	[Vector2(1020, 1093), Vector2(821, 1093)],
	[Vector2(744, 803), Vector2(840, 803)],
	[Vector2(1460, 1119), Vector2(1270, 1119)],
	[Vector2(920, 1119), Vector2(1170, 1119)],
]

var npcs: Array[Dictionary] = []
var _full_pose_range_sq := 30.0 * 30.0


func spawn_npcs(px_to_world: Callable, ground_fn: Callable, is_mobile: bool = false) -> void:
	for n in npcs:
		var v: Node3D = n.get("visual") as Node3D
		if is_instance_valid(v):
			v.queue_free()
	npcs.clear()
	_full_pose_range_sq = 20.0 * 20.0 if is_mobile else 30.0 * 30.0

	for i in range(8 if is_mobile else 12):
		var route: Array = PATROL_ROUTES[i % PATROL_ROUTES.size()]
		var jitter := Vector2((i * 19) % 9 - 4, (i * 23) % 9 - 4)
		var start := i % route.size()
		var direction := 1 if i < PATROL_ROUTES.size() else -1
		var path: Array[Vector3] = []
		for j in range(route.size()):
			var point: Vector2 = route[posmod(start + direction * j, route.size())] + jitter
			path.append(px_to_world.call(point.x, point.y))
		var progress := 0.12 + fmod(i * 0.382, 0.68)
		var speed := 1.18 + 0.115 * ((i * 3) % 7)
		var variant := (i + (1 if direction < 0 else 0)) % 3
		_spawn_walker(path, progress, variant, speed, ground_fn)

	# Paired students cover the same distance at the same pace, but the small
	# fore/aft offset, separate cadence and glances break the marching rhythm.
	for group in range(3 if is_mobile else 4):
		var progress := 0.14 + fmod(group * 0.31, 0.64)
		for side: int in [-1, 1]:
			var path: Array[Vector3] = []
			var offset := Vector2(0.43 + group * 0.09, 1.52 + 0.16 * sin(group)) * side
			for point: Vector2 in PAIR_ROUTES[group]:
				path.append(px_to_world.call(point.x + offset.x, point.y + offset.y))
			var variant := 0 if side == (1 if group % 2 == 0 else -1) else 2
			var pair := _spawn_walker(path, progress, variant, 1.17 + 0.11 * group, ground_fn)
			pair["pair"] = group
			pair["side"] = side

	# Stone benches are centred 84 cm from the table. Offset students along the
	# bench, not off the seat, and angle their shoulders towards one another.
	for px: int in [696, 866]:
		if is_mobile and px == 866:
			continue
		for side: int in [-1, 1]:
			var student := CharacterVisual.new()
			var girl_side := 1 if px == 696 else -1
			student.setup_hero(0 if side == girl_side else 2, true)
			student.set_motion_seed(npcs.size() + 2)
			var seat: Vector3 = px_to_world.call(px, 842)
			var offset := 0.13 if px == 696 else -0.09
			seat.x += side * offset
			seat.z += side * 0.84
			seat.y = ground_fn.call(seat.x, seat.z)
			student.position = seat
			student.set_activity("sit")
			add_child(student)
			var facing := (0.0 if side == 1 else PI) + atan2(offset, 0.84)
			student.update_pose(1.0, 0.0, true, facing)
			npcs.append({"visual": student, "yaw": facing, "seated": true})


func _spawn_walker(path: Array[Vector3], progress: float, variant: int, speed: float,
		ground_fn: Callable) -> Dictionary:
	var walker := CharacterVisual.new()
	walker.setup_hero(variant, true)
	walker.set_motion_seed(npcs.size() + 2)
	var start := path[0].lerp(path[1], progress)
	start.y = ground_fn.call(start.x, start.z)
	walker.position = start
	var heading := atan2(start.x - path[1].x, start.z - path[1].z)
	add_child(walker)
	walker.update_pose(0.2, speed, true, heading)
	var state := {"visual": walker, "waypoints": path, "target_idx": 1,
		"speed": speed, "pace": speed, "yaw": heading, "pause_timer": 0.0,
		"clock": npcs.size() * 2.47, "elapsed": 0.0}
	npcs.append(state)
	return state


func step_npcs(dt: float, ground_fn: Callable, blocked_fn: Callable, eye: Vector3) -> void:
	for n in npcs:
		var hero := n["visual"] as CharacterVisual
		if not is_instance_valid(hero):
			continue
		var distance_sq := hero.position.distance_squared_to(eye)
		# Distant walkers keep a contact disc. Only nearby students need
		# skinned meshes in each directional shadow cascade.
		var casts: bool = n.get("casts", true)
		var shadow_range_sq := _full_pose_range_sq * (1.44 if casts else 1.0)
		var needs_shadow := distance_sq < shadow_range_sq
		if casts != needs_shadow:
			if not n.has("casters"):
				n.casters = hero.current_root.find_children("*", "MeshInstance3D", true, false).filter(
					func(mesh): return mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			for mesh: MeshInstance3D in n.casters:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if needs_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.casts = needs_shadow
		var near_camera := distance_sq < 115.0 * 115.0
		var just_shown := near_camera and not hero.visible
		hero.visible = near_camera
		# Keep locomotion continuous; only amortize distant bone and blink updates.
		var interval := 0.0 if distance_sq <= _full_pose_range_sq else (1.0/30.0 if distance_sq < 60.0*60.0 else 1.0/15.0)
		var pose_dt := float(n.get("pose_dt", 0.0)) + dt
		var pose_due := near_camera and (just_shown or pose_dt + 0.00001 >= interval)
		n.pose_dt = 0.0 if pose_due or not near_camera else pose_dt
		if n.get("seated", false):
			if pose_due:
				hero.update_pose(pose_dt, 0.0, true, float(n.yaw))
			continue
		# Never call update_pose for culled walkers: it restores visibility.
		var elapsed := float(n.elapsed) + dt
		if not near_camera and elapsed < 0.4:
			n.elapsed = elapsed
			continue
		n.elapsed = 0.0
		n.clock = float(n.clock) + elapsed
		_advance_walker(n, hero, elapsed, ground_fn, blocked_fn)
		if pose_due:
			if n.has("pair"):
				var chat := smoothstep(0.52, 0.97, sin(float(n.clock) * 0.91))
				hero.set_social_look(-float(n.side) * sin(float(n.yaw)) * 0.39 * chat)
			hero.update_pose(pose_dt, float(n.pace), true, float(n.yaw))


func _advance_walker(n: Dictionary, hero: CharacterVisual, dt: float,
		ground_fn: Callable, blocked_fn: Callable) -> void:
	var points: Array = n.waypoints
	var target: Vector3 = points[n.target_idx]
	var diff := Vector2(target.x - hero.position.x, target.z - hero.position.z)
	var distance := diff.length()
	var pause := float(n.pause_timer)
	if pause > 0.0:
		n.pause_timer = maxf(0.0, pause - dt)
		if pause > 0.94:
			return
	# Turn before moving off so the feet do not slide sideways at a reversal.
	var desired := atan2(-diff.x, -diff.y)
	var yaw := rotate_toward(float(n.yaw), desired, dt * 3.35)
	n.yaw = yaw
	if pause > 0.0:
		return
	var aligned := smoothstep(0.3, 0.96, cos(desired - yaw))
	var cruise := minf(float(n.speed), sqrt(4.0 * distance)) * aligned
	var pace := move_toward(float(n.pace), cruise, dt * 2.4)
	var next := Vector2(hero.position.x, hero.position.z) + diff.limit_length(pace * dt)
	var gy := float(ground_fn.call(next.x, next.y))
	var blocked := bool(blocked_fn.call(next.x, next.y, gy + 0.5))
	if not blocked:
		hero.position = Vector3(next.x, lerpf(hero.position.y, gy, minf(1.0, dt * 12.0)), next.y)
		n.pace = pace
	if blocked or distance < 0.09:
		n.target_idx = (int(n.target_idx) + 1) % points.size()
		n.pace = 0.0
		if n.has("pair"):
			n.pause_timer = 1.85 + float(n.pair) * 0.19
		else:
			n.pause_timer = 0.42 + 0.33 * sin(float(n.clock))
