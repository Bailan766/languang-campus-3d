extends Node3D
class_name CampusNPCs

## Living Campus Ambient Student NPCs (v5.0.0).
## Patrols major campus walkways (Plaza <-> Avenue <-> Courts <-> Track <-> East/West Wings),
## avoids colliders cleanly, and turns the campus into a lively GTA open-world school.

const PATROL_ROUTES := [
	[Vector2(781, 860), Vector2(781, 1080), Vector2(1180, 1080), Vector2(1420, 1080)],
	[Vector2(660, 860), Vector2(560, 860), Vector2(560, 680), Vector2(660, 680)],
	[Vector2(890, 860), Vector2(1010, 860), Vector2(1010, 680), Vector2(890, 680)],
	[Vector2(1260, 880), Vector2(1420, 880), Vector2(1420, 740), Vector2(1260, 740)],
	[Vector2(1220, 520), Vector2(1220, 340), Vector2(1440, 340), Vector2(1440, 520)],
	[Vector2(789, 260), Vector2(789, 175), Vector2(920, 200), Vector2(650, 200)],
]

var npcs: Array[Dictionary] = []


func spawn_npcs(px_to_world: Callable, ground_fn: Callable, is_mobile: bool = false) -> void:
	for n in npcs:
		var v: Node3D = n.get("visual") as Node3D
		if v and is_instance_valid(v):
			v.queue_free()
	npcs.clear()

	var total: int = 8 if is_mobile else 12
	for i in range(total):
		var route: Array = PATROL_ROUTES[i % PATROL_ROUTES.size()]
		var wp_list: Array[Vector3] = []
		for rp in route:
			var p2: Vector2 = rp
			var jitter := Vector2(float((i * 19) % 13 - 6), float((i * 23) % 11 - 5))
			var w: Vector3 = px_to_world.call(p2.x + jitter.x, p2.y + jitter.y)
			w.y = float(ground_fn.call(w.x, w.z))
			wp_list.append(w)

		var start_idx: int = i % wp_list.size()
		var hero := CharacterVisual.new()
		# Mix all 3 student appearances across living campus
		hero.setup_hero(i % 3, true)
		hero.position = wp_list[start_idx]
		add_child(hero)

		npcs.append({
			"visual": hero,
			"waypoints": wp_list,
			"target_idx": (start_idx + 1) % wp_list.size(),
			"speed": 1.85 + float(i % 4) * 0.32,
			"yaw": 0.0,
			"pause_timer": 0.0,
		})

	# Pairs walk together at different paces. Offsets keep the central road open.
	var routes := [
		[Vector2(1020, 1093), Vector2(821, 1093)],
		[Vector2(744, 803), Vector2(840, 803)],
		[Vector2(1460, 1119), Vector2(1270, 1119)],
		[Vector2(920, 1119), Vector2(1170, 1119)],
	]
	for group in range(3 if is_mobile else 4):
		for side in [-1, 1]:
			var path: Array[Vector3] = []
			var side_offset := Vector2(float(side) * 0.65, float(side) * 1.65)
			for point: Vector2 in routes[group]:
				var wp: Vector3 = px_to_world.call(point.x + side_offset.x, point.y + side_offset.y)
				wp.y = ground_fn.call(wp.x, wp.z)
				path.append(wp)
			var walker := CharacterVisual.new()
			walker.setup_hero(0 if side == 1 else 2, true)
			walker.stride_phase = float(group) + float(side) * 0.53
			walker.position = path[0]
			add_child(walker)
			var heading := PI * 0.5 if path[1].x < path[0].x else -PI * 0.5
			npcs.append({"visual": walker, "waypoints": path, "target_idx": 1,
				"speed": 1.24 + 0.12 * group, "yaw": heading, "pause_timer": 0.0,
				"pair": group, "side": side})

	# Bench centres and seat height match the stone sets in campus_street_details.
	for px in [696, 866]:
		if is_mobile and px == 866:
			continue
		for side in [-1, 1]:
			var student := CharacterVisual.new()
			student.setup_hero(0 if side == 1 else 2, true)
			var seat: Vector3 = px_to_world.call(px, 842)
			seat.z += side * 0.84
			seat.y = ground_fn.call(seat.x, seat.z)
			student.position = seat
			student.set_activity("sit")
			add_child(student)
			var facing := 0.0 if side == 1 else PI
			student.update_pose(1.0, 0.0, true, facing)
			npcs.append({"visual": student, "yaw": facing, "seated": true})


func step_npcs(dt: float, ground_fn: Callable, blocked_fn: Callable, eye: Vector3) -> void:
	for n in npcs:
		var hero: CharacterVisual = n["visual"] as CharacterVisual
		if not hero or not is_instance_valid(hero):
			continue
		# Keep distant routes advancing without spending time posing invisible skeletons.
		var near_camera := hero.position.distance_squared_to(eye) < 115.0 * 115.0
		hero.visible = near_camera
		if not near_camera:
			var accrued := float(n.get("elapsed", 0.0)) + dt
			n["elapsed"] = accrued
			if accrued < 0.4:
				continue
		var step_time := dt if near_camera else float(n.elapsed)
		n["elapsed"] = 0.0
		if n.get("seated", false):
			if near_camera:
				hero.update_pose(step_time, 0.0, true, float(n["yaw"]))
			continue
		var pt: float = float(n["pause_timer"])
		if pt > 0.0:
			n["pause_timer"] = pt - step_time
			if near_camera:
				var glance := 0.0
				if n.has("pair"):
					glance = float(n.side) * signf(float(n.yaw)) * 0.65 * sin(PI * pt / 2.4)
				hero.update_pose(step_time, 0.0, true, float(n["yaw"]) + glance, false)
			continue

		var wps: Array = n["waypoints"]
		var tidx: int = int(n["target_idx"])
		var target: Vector3 = wps[tidx]
		var diff := Vector2(target.x - hero.position.x, target.z - hero.position.z)
		var dist: float = diff.length()
		if dist < 1.1:
			n["target_idx"] = (tidx + 1) % wps.size()
			n["pause_timer"] = 2.4 if n.has("pair") else 0.8
			hero.update_pose(dt, 0.0, true, float(n["yaw"]), false)
			continue

		var dir := diff / maxf(0.001, dist)
		var spd: float = float(n["speed"])
		var nx: float = hero.position.x + dir.x * spd * step_time
		var nz: float = hero.position.z + dir.y * spd * step_time
		var gy: float = float(ground_fn.call(nx, nz))

		if not bool(blocked_fn.call(nx, nz, gy + 0.5)):
			hero.position.x = nx
			hero.position.z = nz
			hero.position.y = lerpf(hero.position.y, gy, minf(1.0, step_time * 12.0))
			var want_yaw: float = atan2(-dir.x, -dir.y)
			n["yaw"] = lerp_angle(float(n["yaw"]), want_yaw, minf(1.0, step_time * 7.0))
			if near_camera:
				hero.update_pose(step_time, spd, true, float(n["yaw"]), false)
		else:
			n["target_idx"] = (tidx + 1) % wps.size()
			hero.update_pose(dt, 0.0, true, float(n["yaw"]), false)
