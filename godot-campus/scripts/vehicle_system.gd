extends Node3D
class_name VehicleSystem

## GTA San Andreas Open-World Campus Vehicle System (v5.0.0).
## Supports 6 drivable vehicles from res://assets/campus_vehicles.glb + dynamic menu summoning:
##   0: Vehicle_SuperGT   (Pearl-White Sports Coupe)
##   1: Vehicle_MuscleGT  (Crimson SA Muscle Coupe)
##   2: Vehicle_CampusEV  (Languang Patrol Shuttle EV)
##   3: Vehicle_SchoolBus (Yellow Campus Minibus)
##   4: Vehicle_Scooter   (Mint Campus Moped)
##   5: Vehicle_SportBike (Racing Road Bicycle)
## Features: Nitro boost (Shift/Touch), Drift Tire Smoke + Combo Score (Space), Q Horn, SpotLight headlights, collision guard.

signal horn_honked(world_pos: Vector3)
signal nitro_started
signal drift_points_earned(pts: int, combo: int)
signal speeding_alert(kmh: int)

const VEHICLE_SPECS := [
	{"node": "Vehicle_SuperGT",   "name": "跑车 · 蓝光SuperGT",  "px": Vector2(880.0, 910.0),  "yaw": 0.45,  "max_spd": 29.0, "accel": 16.0, "turn": 2.40, "wheel_r": 0.34, "cam_dist": 6.4, "cam_h": 2.2},
	{"node": "Vehicle_MuscleGT",  "name": "肌肉车 · 圣安地列斯",  "px": Vector2(685.0, 915.0),  "yaw": -0.30, "max_spd": 27.5, "accel": 15.2, "turn": 2.25, "wheel_r": 0.36, "cam_dist": 6.6, "cam_h": 2.3},
	{"node": "Vehicle_CampusEV",  "name": "校园巡逻观光车",       "px": Vector2(1420.0, 1082.0), "yaw": 1.57, "max_spd": 18.0, "accel": 10.5, "turn": 2.15, "wheel_r": 0.26, "cam_dist": 5.8, "cam_h": 2.5},
	{"node": "Vehicle_SchoolBus", "name": "蓝光校园黄中巴校车",   "px": Vector2(960.0, 1082.0), "yaw": 1.57,  "max_spd": 19.5, "accel": 8.8,  "turn": 1.85, "wheel_r": 0.44, "cam_dist": 8.4, "cam_h": 3.2},
	{"node": "Vehicle_Scooter",   "name": "薄荷白校园小电驴",     "px": Vector2(540.0, 795.0),  "yaw": 0.0,   "max_spd": 16.5, "accel": 13.0, "turn": 2.85, "wheel_r": 0.24, "cam_dist": 4.5, "cam_h": 1.9},
	{"node": "Vehicle_SportBike", "name": "校园竞速公路车",       "px": Vector2(1295.0, 815.0), "yaw": -0.35, "max_spd": 14.5, "accel": 11.8, "turn": 2.75, "wheel_r": 0.34, "cam_dist": 4.2, "cam_h": 1.8},
]

var template_root: Node3D = null
var vehicles: Array[Dictionary] = []
var active_idx: int = -1
var drive_speed: float = 0.0
var steer_angle: float = 0.0
var cam_chase_yaw: float = 0.0
var horn_cooldown: float = 0.0
var was_nitro_active: bool = false
var is_nitro_active: bool = false
var smoke_particles: GPUParticles3D
var drift_accum: float = 0.0
var drift_combo: int = 0
var speed_heat_cd: float = 0.0

var virtual_throttle: float = 0.0
var virtual_steer: float = 0.0
var virtual_drift: bool = false
var virtual_nitro: bool = false


func setup_vehicles(px_to_world: Callable, ground_fn: Callable) -> void:
	for v in vehicles:
		var nd: Node3D = v.get("root") as Node3D
		if nd and is_instance_valid(nd):
			nd.queue_free()
	vehicles.clear()

	if template_root and is_instance_valid(template_root):
		template_root.queue_free()
	template_root = null
	if ResourceLoader.exists("res://assets/campus_vehicles.glb"):
		var res: Resource = load("res://assets/campus_vehicles.glb")
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				template_root = inst as Node3D

	for i in range(VEHICLE_SPECS.size()):
		var spec: Dictionary = VEHICLE_SPECS[i]
		var px: Vector2 = spec["px"]
		var wp: Vector3 = px_to_world.call(px.x, px.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		_spawn_vehicle_entry(i, wp, float(spec["yaw"]))

	_setup_tire_smoke()


func _spawn_vehicle_entry(spec_idx: int, wp: Vector3, vyaw: float) -> int:
	var spec: Dictionary = VEHICLE_SPECS[posmod(spec_idx, VEHICLE_SPECS.size())]
	var car_node: Node3D = null
	if template_root:
		var found: Node = _find_child(template_root, str(spec["node"]))
		if found is Node3D:
			car_node = (found as Node3D).duplicate()
			car_node.position = Vector3.ZERO
			car_node.rotation = Vector3.ZERO
	if car_node == null:
		car_node = _build_fallback_vehicle()

	var wrap := Node3D.new()
	wrap.name = "Veh_%s_%d" % [str(spec["node"]), vehicles.size()]
	wrap.position = wp
	wrap.rotation.y = vyaw
	wrap.add_child(car_node)
	add_child(wrap)

	var hl_spot := SpotLight3D.new()
	hl_spot.position = Vector3(0.0, 0.72, -1.9)
	hl_spot.light_color = Color(1.0, 0.96, 0.88)
	hl_spot.light_energy = 0.0
	hl_spot.spot_range = 34.0
	hl_spot.spot_angle = 36.0
	hl_spot.spot_attenuation = 1.25
	hl_spot.shadow_enabled = false
	wrap.add_child(hl_spot)

	var wheels := {
		"fl": _find_child(car_node, "Wheel_FL") as Node3D,
		"fr": _find_child(car_node, "Wheel_FR") as Node3D,
		"rl": _find_child(car_node, "Wheel_RL") as Node3D,
		"rr": _find_child(car_node, "Wheel_RR") as Node3D,
	}

	vehicles.append({
		"idx": spec_idx,
		"root": wrap,
		"spec": spec,
		"wheels": wheels,
		"headlight": hl_spot,
		"yaw": vyaw,
	})
	return vehicles.size() - 1


func spawn_vehicle_near(spec_idx: int, player_pos: Vector3, player_yaw: float, ground_fn: Callable) -> String:
	var fwd := Vector3(-sin(player_yaw), 0.0, -cos(player_yaw))
	var wp := player_pos + fwd * 4.5
	wp.y = float(ground_fn.call(wp.x, wp.z))
	if vehicles.size() >= 12:
		# Recycle earliest custom spawned vehicle beyond initial 6
		var old: Dictionary = vehicles[6]
		(old["root"] as Node3D).queue_free()
		vehicles.remove_at(6)
		if active_idx > 6:
			active_idx -= 1
	var ni := _spawn_vehicle_entry(spec_idx, wp, player_yaw + PI * 0.5)
	return str(vehicles[ni]["spec"]["name"])


func _setup_tire_smoke() -> void:
	if smoke_particles and is_instance_valid(smoke_particles):
		return
	smoke_particles = GPUParticles3D.new()
	smoke_particles.amount = 140
	smoke_particles.lifetime = 0.65
	smoke_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.85, 0.12, 0.4)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0.0, 0.6, 0.0)
	pm.scale_min = 0.35
	pm.scale_max = 0.95
	smoke_particles.process_material = pm
	var qm := SphereMesh.new()
	qm.radius = 0.25
	qm.height = 0.45
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.86, 0.88, 0.92, 0.34)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = smat
	smoke_particles.draw_pass_1 = qm
	add_child(smoke_particles)


func _find_child(root_nd: Node, target: String) -> Node:
	if root_nd.name == target:
		return root_nd
	for c in root_nd.get_children():
		var f := _find_child(c, target)
		if f:
			return f
	return null


func _build_fallback_vehicle() -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(1.6, 0.85, 3.8)
	m.mesh = bx
	m.position = Vector3(0.0, 0.65, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.94, 0.98)
	m.material_override = mat
	root.add_child(m)
	return root


func is_driving() -> bool:
	return active_idx >= 0 and active_idx < vehicles.size()


func get_active_vehicle_name() -> String:
	if not is_driving():
		return ""
	return str(vehicles[active_idx]["spec"]["name"])


func get_speed_kmh() -> int:
	return int(absf(drive_speed) * 3.6)


func find_nearest_vehicle(pos: Vector3, max_dist: float = 3.8) -> int:
	var best_idx: int = -1
	var best_d: float = max_dist
	for i in range(vehicles.size()):
		var vpos: Vector3 = (vehicles[i]["root"] as Node3D).position
		var d: float = Vector2(vpos.x - pos.x, vpos.z - pos.z).length()
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx


func enter_or_exit(player_pos: Vector3) -> Dictionary:
	if is_driving():
		var v: Dictionary = vehicles[active_idx]
		var wrap: Node3D = v["root"] as Node3D
		var left_dir := Vector3(-cos(float(v["yaw"])), 0.0, sin(float(v["yaw"])))
		var exit_pos := wrap.position + left_dir * 1.65
		drive_speed = 0.0
		is_nitro_active = false
		if smoke_particles:
			smoke_particles.emitting = false
		active_idx = -1
		return {"action": "exit", "pos": exit_pos, "name": str(v["spec"]["name"])}

	var near_i := find_nearest_vehicle(player_pos, 3.8)
	if near_i < 0:
		return {"action": "none"}
	active_idx = near_i
	drive_speed = 0.0
	steer_angle = 0.0
	cam_chase_yaw = float(vehicles[active_idx]["yaw"])
	return {"action": "enter", "name": str(vehicles[near_i]["spec"]["name"])}


func trigger_horn() -> void:
	if not is_driving() or horn_cooldown > 0.0:
		return
	horn_cooldown = 0.35
	var pos: Vector3 = (vehicles[active_idx]["root"] as Node3D).position
	horn_honked.emit(pos)


func update_night_lights(night_val: float) -> void:
	for i in range(vehicles.size()):
		var spot: SpotLight3D = vehicles[i]["headlight"] as SpotLight3D
		if spot:
			var want_on: bool = (i == active_idx) and night_val > 0.35
			spot.light_energy = 5.5 if want_on else (1.8 if night_val > 0.55 and i == active_idx else 0.0)


func step_driving(dt: float, camera: Camera3D, ground_fn: Callable, blocked_fn: Callable, inside_fn: Callable, has_nitro_fuel: bool) -> Vector3:
	if horn_cooldown > 0.0:
		horn_cooldown = maxf(0.0, horn_cooldown - dt)
	if speed_heat_cd > 0.0:
		speed_heat_cd = maxf(0.0, speed_heat_cd - dt)
	if not is_driving():
		is_nitro_active = false
		if smoke_particles:
			smoke_particles.emitting = false
		return Vector3.ZERO

	var v: Dictionary = vehicles[active_idx]
	var wrap: Node3D = v["root"] as Node3D
	var spec: Dictionary = v["spec"]
	var max_spd: float = float(spec["max_spd"])
	var accel: float = float(spec["accel"])
	var turn_rate: float = float(spec["turn"])

	var throt: float = ((1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0)) + virtual_throttle
	throt = clampf(throt, -1.0, 1.0)
	var st_in: float = ((1.0 if Input.is_key_pressed(KEY_A) else 0.0) - (1.0 if Input.is_key_pressed(KEY_D) else 0.0)) + (-virtual_steer)
	st_in = clampf(st_in, -1.0, 1.0)
	var drifting: bool = Input.is_key_pressed(KEY_SPACE) or virtual_drift
	var want_nitro: bool = (Input.is_key_pressed(KEY_SHIFT) or virtual_nitro) and throt > 0.1 and has_nitro_fuel
	is_nitro_active = want_nitro
	if is_nitro_active and not was_nitro_active:
		nitro_started.emit()
	was_nitro_active = is_nitro_active

	if Input.is_key_pressed(KEY_Q):
		trigger_horn()

	var spd_cap: float = max_spd * (1.42 if is_nitro_active else 1.0)
	var eff_accel: float = accel * (1.65 if is_nitro_active else 1.0)

	if absf(throt) > 0.05:
		var target_v: float = throt * spd_cap if throt > 0.0 else throt * (max_spd * 0.42)
		var rate: float = eff_accel if not drifting else accel * 0.58
		drive_speed = move_toward(drive_speed, target_v, rate * dt)
	else:
		drive_speed = move_toward(drive_speed, 0.0, (9.5 if drifting else 5.0) * dt)

	steer_angle = lerpf(steer_angle, st_in * 0.48, minf(1.0, dt * 10.0))

	var speed_factor: float = clampf(absf(drive_speed) / 4.5, 0.0, 1.0)
	var sign_dir: float = 1.0 if drive_speed >= -0.05 else -1.0
	var drift_mult: float = 1.52 if drifting else 1.0
	var vyaw: float = float(v["yaw"]) + st_in * turn_rate * speed_factor * sign_dir * drift_mult * dt
	v["yaw"] = vyaw
	wrap.rotation.y = vyaw

	var fwd := Vector3(-sin(vyaw), 0.0, -cos(vyaw))
	var nx: float = wrap.position.x + fwd.x * drive_speed * dt
	var nz: float = wrap.position.z + fwd.z * drive_speed * dt
	var gy: float = float(ground_fn.call(nx, nz))

	var bumper := fwd * (1.95 if drive_speed >= 0.0 else -1.95)
	if not bool(blocked_fn.call(nx + bumper.x, nz + bumper.z, gy + 0.5)) and bool(inside_fn.call(nx, nz)):
		wrap.position.x = nx
		wrap.position.z = nz
		wrap.position.y = lerpf(wrap.position.y, gy, minf(1.0, dt * 18.0))
	else:
		drive_speed = -drive_speed * 0.25

	wrap.rotation.z = lerpf(wrap.rotation.z, -st_in * clampf(absf(drive_speed) / max_spd, 0.0, 1.0) * (0.10 if drifting else 0.045), minf(1.0, dt * 8.0))

	# Drift tire smoke & GTA Drift Score combo
	var is_sliding: bool = drifting and absf(drive_speed) > 7.5 and absf(st_in) > 0.25
	if smoke_particles:
		smoke_particles.global_position = wrap.position - fwd * 1.1 + Vector3(0.0, 0.22, 0.0)
		smoke_particles.emitting = is_sliding or is_nitro_active
	if is_sliding:
		drift_accum += dt * absf(drive_speed) * 4.2
		if drift_accum >= 25.0:
			var pts: int = int(drift_accum)
			drift_accum = 0.0
			drift_combo += 1
			drift_points_earned.emit(pts, drift_combo)
	else:
		drift_combo = 0

	# Speeding alert for campus Wanted System (> 55 km/h triggers heat occasionally)
	var kmh: int = get_speed_kmh()
	if kmh >= 58 and speed_heat_cd <= 0.0:
		speed_heat_cd = 6.5
		speeding_alert.emit(kmh)

	var wheel_r: float = float(spec["wheel_r"])
	var roll_delta: float = -(drive_speed * dt) / maxf(0.1, wheel_r)
	var wheels: Dictionary = v["wheels"]
	for wk in ["fl", "fr", "rl", "rr"]:
		var wnd: Node3D = wheels.get(wk) as Node3D
		if wnd:
			wnd.rotation.x += roll_delta
			if wk == "fl" or wk == "fr":
				wnd.rotation.y = steer_angle

	cam_chase_yaw = lerp_angle(cam_chase_yaw, vyaw, minf(1.0, dt * 5.4))
	var c_dist: float = float(spec["cam_dist"]) + clampf(absf(drive_speed) / max_spd, 0.0, 1.4) * 1.4
	var c_h: float = float(spec["cam_h"])
	var cam_back := Vector3(sin(cam_chase_yaw), 0.0, cos(cam_chase_yaw))
	var desired_cam := wrap.position + cam_back * c_dist + Vector3(0.0, c_h, 0.0)
	desired_cam.y = maxf(desired_cam.y, float(ground_fn.call(desired_cam.x, desired_cam.z)) + 0.9)
	camera.position = camera.position.lerp(desired_cam, minf(1.0, dt * 11.0))
	camera.look_at(wrap.position + Vector3(0.0, 1.1, 0.0), Vector3.UP)
	var target_fov: float = 64.0 + clampf(absf(drive_speed) / max_spd, 0.0, 1.3) * 14.0 + (8.0 if is_nitro_active else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 7.0))

	return wrap.position


func get_radar_points() -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	for v in vehicles:
		var pos: Vector3 = (v["root"] as Node3D).position
		pts.append({"pos": pos, "name": str(v["spec"]["name"])})
	return pts
