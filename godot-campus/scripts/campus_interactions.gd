extends Node3D
class_name CampusInteractions

## Unified E-key contextual interactions:
## - Open/close MainLobby & Classroom101 doors (animated hinge + dynamic doorway collider)
## - Main Lobby duty-desk campus bell chime
## - South Basketball Court pickup & parabolic shooting mini-game
## - 12-landmark Campus Discovery Tracker (auto-unlock + E check-in)

signal landmark_found(id: String)
signal discovery_updated(count: int, total: int, unlocked_name: String)

var audio: AudioManager
var door_nodes: Array[Dictionary] = []
var lobby_door_open: bool = false
var classroom_door_open: bool = false
var classroom_angle := 0.0

var bell_pos := Vector3.ZERO
var discovered: Dictionary = {}
var landmarks: Array[Dictionary] = []

# Basketball state
var ball_mesh: MeshInstance3D
var hoop_ring: MeshInstance3D
var ball_pos := Vector3.ZERO
var ball_vel := Vector3.ZERO
var ball_held: bool = false
var ball_active: bool = false
var baskets_scored: int = 0
var hoop_pos := Vector3.ZERO
var court_home := Vector3.ZERO

var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673
var uniform_scale: float = 1.0694548813045577


func _px_to_w(px: float, pz: float, y_m: float = 0.0) -> Vector3:
	return Vector3((px - origin_px.x) * m_per_px, y_m, (pz - origin_px.y) * m_per_px)


func setup(campus_root: Node, spawns: Array, p_origin: Vector2, p_m_per_px: float, p_uscale: float, p_audio: AudioManager) -> void:
	origin_px = p_origin
	m_per_px = p_m_per_px
	uniform_scale = p_uscale
	audio = p_audio

	# 1. Discover door nodes exported from Blender (Door_MainLobby, Door_Classroom1)
	if campus_root:
		var ml := campus_root.find_child("Door_MainLobby*", true, false)
		if ml is Node3D:
			door_nodes.append({
				"id": "lobby", "label": "推开/关闭 主楼大门", "node": ml,
				"open": false, "angle": 0.0, "target": 0.0,
				"pos": _px_to_w(781.5, 655.8, 1.4),
				"hinge": _px_to_w(777, 655.7, 1.16), "side": 1.0, "width": 2.85,
			})
	# 2. Main Lobby duty desk bell position
	bell_pos = _px_to_w(793.5, 643.5, 1.8)

	# 3. Interactive Basketball at South Basketball Courts (C2: px ~1365, pz ~808)
	court_home = _px_to_w(1365.0, 812.0, 0.16)
	hoop_pos = _px_to_w(1365.0, 768.0, 3.05)
	ball_pos = court_home

	ball_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	ball_mesh.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.84, 0.36, 0.12)
	bmat.roughness = 0.62
	ball_mesh.material_override = bmat
	ball_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ball_mesh.position = ball_pos
	add_child(ball_mesh)

	# Subtle orange scoring ring at hoop target so player sees where to aim
	hoop_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.21
	tm.outer_radius = 0.25
	tm.rings = 16
	tm.ring_segments = 12
	hoop_ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.30, 0.10)
	rmat.roughness = 0.45
	hoop_ring.material_override = rmat
	hoop_ring.position = hoop_pos
	add_child(hoop_ring)

	# 4. Build 12 discovery checkpoints aligned with SPAWNS
	landmarks.clear()
	for i in range(spawns.size()):
		var s: Dictionary = spawns[i]
		var wp := _px_to_w(s["px"].x, s["px"].y, 0.0)
		landmarks.append({"id": s["id"], "name": s["name"], "pos": wp, "found": false})


func step(dt: float, player_pos: Vector3, camera: Camera3D, ground_fn: Callable) -> void:
	# Animate hinged doors smoothly
	for d in door_nodes:
		if is_equal_approx(float(d.angle), float(d.target)):
			continue
		var node: Node3D = d["node"]
		d["angle"] = lerpf(float(d["angle"]), float(d["target"]), minf(1.0, dt * 8.0))
		node.rotation.y = float(d.get("rest", 0.0)) + float(d["angle"])
		if d["id"] == "classroom":
			classroom_angle = node.rotation.y

	# Auto-discover nearby landmarks within 18m
	for lm in landmarks:
		if not lm["found"]:
			var p2 := Vector2(player_pos.x, player_pos.z)
			var l2 := Vector2(lm["pos"].x, lm["pos"].z)
			if p2.distance_to(l2) < 18.0:
				_mark_discovered(lm)

	# Update basketball physics or hold position
	if ball_held and camera:
		var hold := camera.global_position + (-camera.global_transform.basis.z) * 1.15 + Vector3(0.0, -0.32, 0.0)
		ball_pos = hold
		ball_mesh.position = ball_pos
	elif ball_active:
		ball_vel.y -= 9.8 * dt
		var prev_pos := ball_pos
		ball_pos += ball_vel * dt

		# Rim / hoop swish check (crossing y = hoop_pos.y downward within radius 0.34m)
		if prev_pos.y >= hoop_pos.y and ball_pos.y < hoop_pos.y and ball_vel.y < 0.0:
			var dist_xz := Vector2(ball_pos.x - hoop_pos.x, ball_pos.z - hoop_pos.z).length()
			if dist_xz < 0.34:
				baskets_scored += 1
				if audio:
					audio.play_sfx("ball_swish", 1.5, randf_range(0.96, 1.06))
				discovery_updated.emit(get_discovered_count(), landmarks.size(), "空心三分命中！累计进球: %d" % baskets_scored)
				ball_vel.x *= 0.25
				ball_vel.z *= 0.25

		var gy: float = float(ground_fn.call(ball_pos.x, ball_pos.z)) + 0.13
		if ball_pos.y <= gy:
			ball_pos.y = gy
			if absf(ball_vel.y) > 0.85:
				ball_vel.y = -ball_vel.y * 0.68
				ball_vel.x *= 0.82
				ball_vel.z *= 0.82
				if audio:
					audio.play_sfx("ball_bounce", -4.0, randf_range(0.94, 1.08))
			else:
				ball_vel = Vector3.ZERO
				ball_active = false
		ball_mesh.position = ball_pos
		ball_mesh.rotate_x(dt * 4.5)
		if ball_pos.distance_to(court_home) > 42.0:
			reset_basketball()


func reset_basketball() -> void:
	ball_held = false
	ball_active = false
	ball_vel = Vector3.ZERO
	ball_pos = court_home
	if ball_mesh:
		ball_mesh.position = ball_pos


func _mark_discovered(lm: Dictionary) -> void:
	lm["found"] = true
	discovered[lm["id"]] = true
	landmark_found.emit(str(lm["id"]))
	if audio:
		audio.play_sfx("discover_chime", -3.0, 1.0)
	discovery_updated.emit(get_discovered_count(), landmarks.size(), "已探索地标: " + String(lm["name"]))


func get_discovered_count() -> int:
	return discovered.size()


func _door_near(d: Dictionary, player: Vector3) -> bool:
	var pos: Vector3 = d.pos
	if not d.has("number"):
		return player.distance_to(pos) < 3.8
	return absf(player.y - pos.y) < 1.84 and absf(player.x - pos.x) < 1.68 and absf(player.z - pos.z) < 3.5


func get_prompt(player_pos: Vector3) -> String:
	if ball_held:
		return "[E] 或 [左键] 抛射投篮 · [Backspace] 球回球场"
	for d in door_nodes:
		if _door_near(d, player_pos):
			var state_txt := "关闭" if d["open"] else "推开"
			return "[E] %s (%s)" % [d["label"], state_txt]
	if player_pos.distance_to(bell_pos) < 3.2:
		return "[E] 敲响蓝光中学上课电铃"
	if player_pos.distance_to(ball_pos) < 3.4:
		return "[E] 捡起篮球前往投篮 (当前进球 %d)" % baskets_scored
	if Vector2(player_pos.x - hoop_pos.x, player_pos.z - hoop_pos.z).length() < 16.0 and player_pos.distance_to(court_home) < 28.0:
		return "南侧球场已就位 · 靠近橙色篮球按 [E] 捡球投篮"
	return ""


func trigger_interact(player_pos: Vector3, camera: Camera3D) -> bool:
	if ball_held:
		_shoot_ball(camera)
		return true

	for d in door_nodes:
		if _door_near(d, player_pos):
			if d.has("hinge") and d["open"]:
				var hinge: Vector3 = d.hinge
				var relative := Vector2(player_pos.x - hinge.x, player_pos.z - hinge.z) * float(d.side)
				if relative.y <= 0.4 and relative.x >= -0.68 and relative.length() < float(d.width)+0.4:
					return true
			d["open"] = not bool(d["open"])
			d["target"] = deg_to_rad(98.0) if d["open"] else 0.0
			if d["id"] == "lobby":
				lobby_door_open = bool(d["open"])
			elif d["id"] == "classroom":
				classroom_door_open = bool(d["open"])
			if audio:
				audio.play_sfx("door_open", 0.0, randf_range(0.95, 1.06))
			return true

	if player_pos.distance_to(bell_pos) < 3.4:
		if audio:
			audio.play_sfx("school_bell", 2.0, 1.0)
		discovery_updated.emit(get_discovered_count(), landmarks.size(), "校园电铃已敲响 · 晚自习/课间准备")
		return true

	if player_pos.distance_to(ball_pos) < 3.6:
		ball_held = true
		ball_active = false
		return true

	return false


func try_shoot_held_ball(camera: Camera3D) -> bool:
	if not ball_held:
		return false
	_shoot_ball(camera)
	return true


func _shoot_ball(camera: Camera3D) -> void:
	ball_held = false
	ball_active = true
	var dir := -camera.global_transform.basis.z
	var shoot_dir := (dir + Vector3(0.0, 0.58, 0.0)).normalized()
	var dist_to_hoop := Vector2(ball_pos.x - hoop_pos.x, ball_pos.z - hoop_pos.z).length()
	var spd := clampf(7.2 + dist_to_hoop * 0.42, 7.5, 15.5)
	ball_vel = shoot_dir * spd
	if audio:
		audio.play_sfx("ball_bounce", -5.0, 1.15)
