extends Node3D
class_name VehicleSystem

## Veloce-Caliber Driving Physics & GTA Vice City 8-Vehicle System (v6.0.0).
## Vehicles: SuperGT, MuscleGT, CampusEV, SchoolBus, Scooter, SportBike, Infernus, Cheetah.
## Features: 6-Speed Gearbox + RPM, Burnout, 360 Donuts, Launch Control, Pooled Skidmarks,
##   5 Driving Cameras, BodyPaint Repainting, Live Campus Traffic, 4 Speed Traps & Time-Attack Circuit.

signal horn_honked(world_pos: Vector3)
signal nitro_started
signal drift_points_earned(pts: int, combo: int)
signal speeding_alert(kmh: int)
signal time_attack_update(msg: String)
signal launch_boost_triggered

const VEHICLE_SPECS := [
	{"node": "Vehicle_SuperGT",   "name": "超跑 · 蓝光SuperGT",    "px": Vector2(880.0, 910.0),  "yaw": 0.45,  "max_spd": 31.0, "accel": 17.5, "turn": 2.45, "wheel_r": 0.34, "cam_dist": 6.2, "cam_h": 2.1},
	{"node": "Vehicle_MuscleGT",  "name": "肌肉车 · 圣安地列斯",   "px": Vector2(685.0, 915.0),  "yaw": -0.30, "max_spd": 29.0, "accel": 16.0, "turn": 2.30, "wheel_r": 0.36, "cam_dist": 6.5, "cam_h": 2.2},
	{"node": "Vehicle_CampusEV",  "name": "校园巡逻观光车",        "px": Vector2(1420.0, 1082.0),"yaw": 1.57,  "max_spd": 19.0, "accel": 11.0, "turn": 2.15, "wheel_r": 0.26, "cam_dist": 5.8, "cam_h": 2.4},
	{"node": "Vehicle_SchoolBus", "name": "蓝光校园黄中巴校车",    "px": Vector2(1272.0, 1082.0), "yaw": 1.57,  "max_spd": 20.5, "accel": 9.2,  "turn": 1.85, "wheel_r": 0.44, "cam_dist": 8.4, "cam_h": 3.1},
	{"node": "Vehicle_Scooter",   "name": "薄荷白校园小电驴",      "px": Vector2(540.0, 795.0),  "yaw": 0.0,   "max_spd": 17.5, "accel": 13.5, "turn": 2.85, "wheel_r": 0.24, "cam_dist": 4.4, "cam_h": 1.9},
	{"node": "Vehicle_SportBike", "name": "校园竞速公路车",        "px": Vector2(1295.0, 815.0), "yaw": -0.35, "max_spd": 15.5, "accel": 12.2, "turn": 2.75, "wheel_r": 0.34, "cam_dist": 4.1, "cam_h": 1.8},
	{"node": "Vehicle_Infernus",  "name": "罪城超跑 · Infernus",   "px": Vector2(825.0, 1068.0), "yaw": 1.57,  "max_spd": 35.0, "accel": 20.0, "turn": 2.55, "wheel_r": 0.35, "cam_dist": 6.3, "cam_h": 2.0},
	{"node": "Vehicle_Cheetah",   "name": "罪城经典 · Cheetah",    "px": Vector2(1180.0, 1068.0),"yaw": -1.57, "max_spd": 33.5, "accel": 19.0, "turn": 2.60, "wheel_r": 0.34, "cam_dist": 6.2, "cam_h": 2.0},
]

const CAM_MODE_NAMES := ["追尾标准", "漂移广角", "引擎盖", "保险杠贴地", "电影环绕"]
const SPEED_TRAP_PX := [Vector2(980.0, 1106.0), Vector2(1380.0, 1106.0), Vector2(1210.0, 560.0), Vector2(610.0, 890.0)]
const CIRCUIT_PX := [
	Vector2(1020.0, 1106.0), Vector2(1460.0, 1106.0), Vector2(1365.0, 810.0),
	Vector2(1165.0, 520.0), Vector2(781.5, 420.0), Vector2(540.0, 620.0), Vector2(620.0, 990.0),
]

var template_root: Node3D = null
var vehicles: Array[Dictionary] = []
var active_idx: int = -1
var drive_speed: float = 0.0
var steer_angle: float = 0.0
var cam_chase_yaw: float = 0.0
var cam_mode: int = 0
var cam_orbit_ang: float = 0.0
var horn_cooldown: float = 0.0
var was_nitro_active: bool = false
var is_nitro_active: bool = false
var is_burning_out: bool = false
var burnout_charge: float = 0.0
var launch_boost_timer: float = 0.0
var gear_idx: int = 1
var rpm_ratio: float = 0.15
var drift_multiplier: float = 1.0
var drift_accum: float = 0.0
var drift_combo: int = 0
var speed_heat_cd: float = 0.0
var pitch_offset: float = 0.0
var prev_speed: float = 0.0

var virtual_throttle: float = 0.0
var virtual_brake: float = 0.0
var virtual_steer: float = 0.0
var virtual_drift: bool = false
var virtual_nitro: bool = false

var smoke_particles: GPUParticles3D
var skid_pool: Array[MeshInstance3D] = []
var skid_cursor: int = 0
var skid_timer: float = 0.0

var traffic_cars: Array[Dictionary] = []
var speed_traps: Array[Vector3] = []
var speed_trap_cd: float = 0.0

var ta_active: bool = false
var ta_cp_idx: int = 0
var ta_timer: float = 0.0
var ta_best_sec: float = 0.0
var ta_points: Array[Vector3] = []
var ta_beacon: MeshInstance3D

var sfx_launch_player: AudioStreamPlayer
var binder_ref: InputBinder = null


func setup_vehicles(px_to_world: Callable, ground_fn: Callable, p_binder: InputBinder = null) -> void:
	binder_ref = p_binder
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
	_setup_skidmarks()
	_setup_launch_sfx()
	_setup_speed_traps_and_circuit(px_to_world, ground_fn)
	_setup_live_traffic(px_to_world, ground_fn)
	_load_ta_pb()


func _setup_launch_sfx() -> void:
	if sfx_launch_player and is_instance_valid(sfx_launch_player):
		return
	sfx_launch_player = AudioStreamPlayer.new()
	sfx_launch_player.bus = GameSettings.SFX_BUS
	if ResourceLoader.exists("res://audio/sfx_launch.wav"):
		sfx_launch_player.stream = load("res://audio/sfx_launch.wav")
	add_child(sfx_launch_player)


# The template lives outside the tree so only the spawned copies render.
func _exit_tree() -> void:
	if is_instance_valid(template_root):
		template_root.free()
		template_root = null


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
	else:
		_polish_vehicle_materials(car_node)

	var wrap := Node3D.new()
	wrap.name = "Veh_%s_%d" % [str(spec["node"]), vehicles.size()]
	wrap.position = wp
	wrap.rotation.y = vyaw
	wrap.add_child(car_node)

	# Baked Ground Contact Shadow Disc beneath chassis
	var sh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.35, 4.95)
	sh.mesh = pm
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.03, 0.04, 0.05, 0.44)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sm
	wrap.add_child(sh)

	add_child(wrap)

	var hl_spot := SpotLight3D.new()
	hl_spot.position = Vector3(0.0, 0.72, -1.9)
	hl_spot.light_color = Color(1.0, 0.96, 0.88)
	hl_spot.light_energy = 0.0
	hl_spot.spot_range = 38.0
	hl_spot.spot_angle = 38.0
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
		"car_node": car_node,
		"spec": spec,
		"wheels": wheels,
		"headlight": hl_spot,
		"yaw": vyaw,
		"durability": 100.0,
	})
	return vehicles.size() - 1


func _polish_vehicle_materials(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mi := node as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			var low := (bm.resource_name + " " + mi.name).to_lower()
			if low.contains("glass") or low.contains("wind"):
				bm.roughness = 0.08
				bm.metallic = 0.45
				bm.clearcoat_enabled = true
				bm.clearcoat = 1.0
				bm.clearcoat_roughness = 0.04
			elif low.contains("body") or low.contains("paint") or low.contains("car"):
				bm.roughness = clampf(bm.roughness, 0.16, 0.28)
				bm.clearcoat_enabled = true
				bm.clearcoat = 0.92
				bm.clearcoat_roughness = 0.07
			mi.set_surface_override_material(s, bm)
	for child in node.get_children():
		_polish_vehicle_materials(child)


func spawn_vehicle_near(spec_idx: int, player_pos: Vector3, player_yaw: float, ground_fn: Callable) -> String:
	var fwd := Vector3(-sin(player_yaw), 0.0, -cos(player_yaw))
	var wp := player_pos + fwd * 4.8
	wp.y = float(ground_fn.call(wp.x, wp.z))
	if vehicles.size() >= 14:
		var old: Dictionary = vehicles[VEHICLE_SPECS.size()]
		(old["root"] as Node3D).queue_free()
		vehicles.remove_at(VEHICLE_SPECS.size())
		if active_idx > VEHICLE_SPECS.size():
			active_idx -= 1
	var ni := _spawn_vehicle_entry(spec_idx, wp, player_yaw + PI * 0.5)
	return str(vehicles[ni]["spec"]["name"])


func _setup_tire_smoke() -> void:
	if smoke_particles and is_instance_valid(smoke_particles):
		return
	smoke_particles = GPUParticles3D.new()
	smoke_particles.amount = 90 if (OS.has_feature("android") or OS.get_name() == "Android") else 160
	smoke_particles.lifetime = 0.65
	smoke_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.85, 0.12, 0.4)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, 0.65, 0.0)
	pm.scale_min = 0.35
	pm.scale_max = 1.05
	smoke_particles.process_material = pm
	var qm := SphereMesh.new()
	qm.radius = 0.25
	qm.height = 0.45
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.88, 0.90, 0.94, 0.36)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = smat
	smoke_particles.draw_pass_1 = qm
	add_child(smoke_particles)


func _setup_skidmarks() -> void:
	if not skid_pool.is_empty():
		return
	var sk_mat := StandardMaterial3D.new()
	sk_mat.albedo_color = Color(0.05, 0.05, 0.06, 0.72)
	sk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.32, 0.85)
	for _i in range(64):
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = sk_mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		skid_pool.append(mi)


func _drop_skidmark(pos: Vector3, yaw_r: float) -> void:
	if skid_pool.is_empty():
		return
	var fwd := Vector3(-sin(yaw_r), 0.0, -cos(yaw_r))
	var right := Vector3(cos(yaw_r), 0.0, -sin(yaw_r))
	for sx in [-0.75, 0.75]:
		var mi: MeshInstance3D = skid_pool[skid_cursor % skid_pool.size()]
		skid_cursor += 1
		mi.visible = true
		mi.position = pos - fwd * 1.18 + right * sx + Vector3(0.0, 0.04, 0.0)
		mi.rotation = Vector3(0.0, yaw_r, 0.0)


func _setup_speed_traps_and_circuit(px_to_world: Callable, ground_fn: Callable) -> void:
	speed_traps.clear()
	for p2 in SPEED_TRAP_PX:
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		speed_traps.append(wp)

	ta_points.clear()
	for cp2 in CIRCUIT_PX:
		var wp: Vector3 = px_to_world.call(cp2.x, cp2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		ta_points.append(wp)

	if not ta_beacon or not is_instance_valid(ta_beacon):
		ta_beacon = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 2.6
		cm.height = 5.5
		ta_beacon.mesh = cm
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.16, 0.94, 1.0, 0.30)
		bm.emission_enabled = true
		bm.emission = Color(0.16, 0.94, 1.0)
		bm.emission_energy_multiplier = 2.2
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ta_beacon.material_override = bm
		ta_beacon.visible = false
		add_child(ta_beacon)


func _setup_live_traffic(px_to_world: Callable, ground_fn: Callable) -> void:
	for tc in traffic_cars:
		var nd: Node3D = tc.get("node") as Node3D
		if nd and is_instance_valid(nd):
			nd.queue_free()
	traffic_cars.clear()
	if not template_root:
		return

	var picks := ["Vehicle_CampusEV", "Vehicle_Cheetah", "Vehicle_Scooter", "Vehicle_SuperGT"]
	for i in range(4):
		var found: Node = _find_child(template_root, picks[i % picks.size()])
		if not (found is Node3D):
			continue
		var inst := (found as Node3D).duplicate() as Node3D
		inst.position = Vector3.ZERO
		inst.rotation = Vector3.ZERO
		var wrap := Node3D.new()
		wrap.add_child(inst)
		var px_x: float = 380.0 + float(i) * 320.0
		var lane_z := 1113.0 if i % 2 == 0 else 1099.0
		var wp: Vector3 = px_to_world.call(px_x, lane_z)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		wrap.position = wp
		add_child(wrap)
		traffic_cars.append({
			"node": wrap,
			"dir": 1.0 if i % 2 == 0 else -1.0,
			"speed": 7.5 + float(i) * 1.4,
			"px_z": lane_z,
		})


func toggle_time_attack() -> bool:
	ta_active = not ta_active
	ta_cp_idx = 0
	ta_timer = 0.0
	if ta_beacon:
		ta_beacon.visible = ta_active and ta_points.size() > 0
		if ta_beacon.visible:
			ta_beacon.position = ta_points[0] + Vector3(0.0, 2.75, 0.0)
	if ta_active:
		var pb_str: String = ("最快PB %.1fs" % ta_best_sec) if ta_best_sec > 0.0 else "首次挑战"
		time_attack_update.emit("环校计时刷圈开始! (第1/7点 · %s)" % pb_str)
	else:
		time_attack_update.emit("已退出环校计时赛")
	return ta_active


func cycle_cam_mode() -> String:
	cam_mode = (cam_mode + 1) % CAM_MODE_NAMES.size()
	return CAM_MODE_NAMES[cam_mode]


func repaint_active_vehicle(col: Color) -> void:
	if not is_driving():
		return
	var car_node: Node3D = vehicles[active_idx]["car_node"] as Node3D
	_tint_body_paint_recursive(car_node, col)


func repaint_active_or_nearest(col: Color) -> void:
	if is_driving():
		repaint_active_vehicle(col)
	elif vehicles.size() > 0:
		var car_node: Node3D = vehicles[0]["car_node"] as Node3D
		_tint_body_paint_recursive(car_node, col)


func _tint_body_paint_recursive(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is BaseMaterial3D and mat.resource_name.begins_with("BodyPaint"):
					var dup := mat.duplicate() as BaseMaterial3D
					dup.albedo_color = col
					dup.clearcoat_enabled = true
					dup.clearcoat = 1.0
					dup.clearcoat_roughness = 0.05
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_tint_body_paint_recursive(c, col)


func repair_active_vehicle() -> void:
	if is_driving():
		vehicles[active_idx]["durability"] = 100.0


func flip_active_vehicle(ground_fn: Callable) -> void:
	if not is_driving():
		return
	var wrap: Node3D = vehicles[active_idx]["root"] as Node3D
	wrap.rotation.x = 0.0
	wrap.rotation.z = 0.0
	wrap.position.y = float(ground_fn.call(wrap.position.x, wrap.position.z)) + 0.1
	drive_speed = 0.0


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
	mat.resource_name = "BodyPaint_Fallback"
	mat.albedo_color = Color(0.92, 0.94, 0.98)
	m.material_override = mat
	root.add_child(m)
	return root


func is_driving() -> bool:
	return active_idx >= 0 and active_idx < vehicles.size()


func get_active_vehicle_pos() -> Vector3:
	if not is_driving():
		return Vector3.ZERO
	return (vehicles[active_idx]["root"] as Node3D).position


func get_active_vehicle_name() -> String:
	if not is_driving():
		return ""
	return str(vehicles[active_idx]["spec"]["name"])


func get_speed_kmh() -> int:
	return int(absf(drive_speed) * 3.6)


func get_gear_label() -> String:
	if drive_speed < -0.5:
		return "R"
	if absf(drive_speed) < 0.4 and not is_burning_out:
		return "N"
	return str(clampi(gear_idx, 1, 6))


func get_durability() -> float:
	if not is_driving():
		return 100.0
	return float(vehicles[active_idx].get("durability", 100.0))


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


func enter_or_exit(player_pos: Vector3, can_exit := Callable()) -> Dictionary:
	if is_driving():
		var v: Dictionary = vehicles[active_idx]
		var wrap: Node3D = v["root"] as Node3D
		var left_dir := Vector3(-cos(float(v["yaw"])), 0.0, sin(float(v["yaw"])))
		var exit_pos := wrap.position + left_dir * 1.7
		if can_exit.is_valid():
			var found := false
			for yaw in [0.0,PI,PI*.5,-PI*.5]:
				var offset := left_dir.rotated(Vector3.UP,float(yaw)) * (1.7 if absf(cos(float(yaw))) > .5 else 3.2)
				var clear := true
				for step in range(1,13):
					if not can_exit.call(wrap.position+offset*float(step)/12.0):
						clear = false
						break
				if clear:
					exit_pos = wrap.position+offset
					found = true
					break
			if not found:
				return {"action":"blocked"}
		drive_speed = 0.0
		is_nitro_active = false
		is_burning_out = false
		burnout_charge = 0.0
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
	burnout_charge = 0.0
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
			var want_on: bool = (i == active_idx) and night_val > 0.30
			spot.light_energy = 6.0 if want_on else 0.0


func step_traffic(dt: float, player_pos: Vector3, px_to_world: Callable, ground_fn: Callable) -> void:
	for tc in traffic_cars:
		var nd: Node3D = tc["node"] as Node3D
		var dir: float = float(tc["dir"])
		var base_spd: float = float(tc["speed"])
		var d_player: float = nd.position.distance_to(player_pos)
		var eff_spd: float = base_spd if d_player > 12.0 else 0.5
		nd.position.x += dir * eff_spd * dt
		nd.rotation.y = -PI * 0.5 if dir > 0.0 else PI * 0.5
		var limit_l: Vector3 = px_to_world.call(220.0, float(tc["px_z"]))
		var limit_r: Vector3 = px_to_world.call(1466.0, float(tc["px_z"]))
		if nd.position.x > limit_r.x and dir > 0.0:
			nd.position.x = limit_l.x
		elif nd.position.x < limit_l.x and dir < 0.0:
			nd.position.x = limit_r.x
		nd.position.y = float(ground_fn.call(nd.position.x, nd.position.z))


func step_driving(dt: float, camera: Camera3D, ground_fn: Callable, blocked_fn: Callable, inside_fn: Callable, has_nitro_fuel: bool, px_to_world: Callable, player_pos: Vector3) -> Vector3:
	if horn_cooldown > 0.0:
		horn_cooldown = maxf(0.0, horn_cooldown - dt)
	if speed_heat_cd > 0.0:
		speed_heat_cd = maxf(0.0, speed_heat_cd - dt)
	if speed_trap_cd > 0.0:
		speed_trap_cd = maxf(0.0, speed_trap_cd - dt)
	if launch_boost_timer > 0.0:
		launch_boost_timer = maxf(0.0, launch_boost_timer - dt)

	if not is_driving():
		is_nitro_active = false
		is_burning_out = false
		if smoke_particles:
			smoke_particles.emitting = false
		return Vector3.ZERO

	var v: Dictionary = vehicles[active_idx]
	var wrap: Node3D = v["root"] as Node3D
	var spec: Dictionary = v["spec"]
	var max_spd: float = float(spec["max_spd"])
	var accel: float = float(spec["accel"])
	var turn_rate: float = float(spec["turn"])

	var k_fwd: bool = binder_ref.is_action_pressed("move_fwd") if binder_ref else Input.is_key_pressed(KEY_W)
	var k_back: bool = binder_ref.is_action_pressed("move_back") if binder_ref else Input.is_key_pressed(KEY_S)
	var k_left: bool = binder_ref.is_action_pressed("move_left") if binder_ref else Input.is_key_pressed(KEY_A)
	var k_right: bool = binder_ref.is_action_pressed("move_right") if binder_ref else Input.is_key_pressed(KEY_D)
	var k_drift: bool = binder_ref.is_action_pressed("jump_drift") if binder_ref else Input.is_key_pressed(KEY_SPACE)
	var k_nitro: bool = binder_ref.is_action_pressed("sprint_nitro") if binder_ref else Input.is_key_pressed(KEY_SHIFT)

	var gas_amt: float = clampf((1.0 if k_fwd else 0.0) + maxf(0.0, virtual_throttle), 0.0, 1.0)
	var brk_amt: float = clampf((1.0 if k_back else 0.0) + virtual_brake + maxf(0.0, -virtual_throttle), 0.0, 1.0)
	var throt: float = gas_amt - brk_amt
	var st_in: float = clampf(((1.0 if k_left else 0.0) - (1.0 if k_right else 0.0)) + (-virtual_steer), -1.0, 1.0)
	var drifting: bool = k_drift or virtual_drift

	# Veloce Burnout + Donut + Launch Control!
	var was_burnout: bool = is_burning_out
	is_burning_out = (gas_amt > 0.35 and brk_amt > 0.35 and absf(drive_speed) < 3.5)
	if is_burning_out:
		burnout_charge = minf(1.5, burnout_charge + dt)
		drive_speed = move_toward(drive_speed, 0.0, 22.0 * dt)
		rpm_ratio = lerpf(rpm_ratio, 0.96, minf(1.0, dt * 12.0))
		# Pivot rear around front nose -> 360 Donut spin!
		if absf(st_in) > 0.2:
			v["yaw"] = float(v["yaw"]) + st_in * 3.1 * dt
			wrap.rotation.y = float(v["yaw"])
	elif was_burnout and gas_amt > 0.35 and brk_amt < 0.2 and burnout_charge >= 0.40:
		# Release brake after burnout -> LAUNCH CONTROL!
		launch_boost_timer = 1.25
		drive_speed = maxf(drive_speed, max_spd * 0.58)
		burnout_charge = 0.0
		if sfx_launch_player:
			sfx_launch_player.play()
		launch_boost_triggered.emit()
	elif not is_burning_out:
		burnout_charge = maxf(0.0, burnout_charge - dt * 2.0)

	var want_nitro: bool = ((k_nitro or virtual_nitro) and gas_amt > 0.1 and has_nitro_fuel) or (launch_boost_timer > 0.0)
	is_nitro_active = want_nitro
	if is_nitro_active and not was_nitro_active:
		nitro_started.emit()
	was_nitro_active = is_nitro_active

	var spd_cap: float = max_spd * (1.42 if is_nitro_active else 1.0)
	var eff_accel: float = accel * (1.75 if is_nitro_active else 1.0)

	if not is_burning_out:
		if absf(throt) > 0.05:
			var target_v: float = throt * spd_cap if throt > 0.0 else throt * (max_spd * 0.45)
			var rate: float = eff_accel if not drifting else accel * 0.60
			drive_speed = move_toward(drive_speed, target_v, rate * dt)
		else:
			drive_speed = move_toward(drive_speed, 0.0, (9.8 if drifting else 4.8) * dt)

	# 6-speed gearbox & RPM ratio
	var norm_spd: float = clampf(absf(drive_speed) / maxf(1.0, spd_cap), 0.0, 1.0)
	gear_idx = clampi(1 + int(norm_spd * 5.2), 1, 6)
	var gear_span: float = 1.0 / 6.0
	var in_gear: float = fposmod(norm_spd, gear_span) / gear_span
	if not is_burning_out:
		rpm_ratio = clampf(0.20 + in_gear * 0.72 + (0.12 if is_nitro_active else 0.0), 0.14, 1.0)

	steer_angle = lerpf(steer_angle, st_in * 0.48, minf(1.0, dt * 10.0))
	var speed_factor: float = clampf(absf(drive_speed) / 4.2, 0.0, 1.0)
	var sign_dir: float = 1.0 if drive_speed >= -0.05 else -1.0
	var drift_mult: float = (1.58 * drift_multiplier) if drifting else 1.0
	var vyaw: float = float(v["yaw"]) + st_in * turn_rate * speed_factor * sign_dir * drift_mult * dt
	v["yaw"] = vyaw
	wrap.rotation.y = vyaw

	var fwd := Vector3(-sin(vyaw), 0.0, -cos(vyaw))
	var nx: float = wrap.position.x + fwd.x * drive_speed * dt
	var nz: float = wrap.position.z + fwd.z * drive_speed * dt
	var gy: float = float(ground_fn.call(nx, nz))

	var bumper := fwd * (1.95 if drive_speed >= 0.0 else -1.95)
	var clear_path := true
	var steps := maxi(1,ceili(absf(drive_speed*dt)/.30))
	var flank := Vector3(-fwd.z,0,fwd.x)*.68
	for i in range(1,steps+1):
		var point := wrap.position + fwd*drive_speed*dt*float(i)/steps + bumper
		for corner in [point,point+flank,point-flank]:
			if not inside_fn.call(corner.x,corner.z) or blocked_fn.call(corner.x,corner.z,gy+.5):
				clear_path = false
				break
		if not clear_path:
			break
	if clear_path and bool(inside_fn.call(nx, nz)):
		wrap.position.x = nx
		wrap.position.z = nz
		wrap.position.y = lerpf(wrap.position.y, gy, minf(1.0, dt * 18.0))
	else:
		var impact_v: float = absf(drive_speed)
		if impact_v > 10.0:
			v["durability"] = maxf(0.0, float(v["durability"]) - impact_v * 0.65)
		drive_speed = -drive_speed * 0.25

	# Suspension Pitch (dive/squat) & Roll
	var long_accel: float = clampf((drive_speed - prev_speed) / maxf(0.008, dt), -24.0, 24.0)
	prev_speed = drive_speed
	pitch_offset = lerpf(pitch_offset, long_accel * 0.0022, minf(1.0, dt * 10.0))
	wrap.rotation.x = pitch_offset
	wrap.rotation.z = lerpf(wrap.rotation.z, -st_in * norm_spd * (0.11 if drifting else 0.05), minf(1.0, dt * 8.0))

	# Tire Smoke, Persistent Skidmarks & Drift Combo
	var is_sliding: bool = is_burning_out or (drifting and absf(drive_speed) > 7.0 and absf(st_in) > 0.22)
	if smoke_particles:
		smoke_particles.global_position = wrap.position - fwd * 1.15 + Vector3(0.0, 0.22, 0.0)
		smoke_particles.emitting = is_sliding or is_nitro_active or float(v["durability"]) < 32.0
	if is_sliding:
		skid_timer += dt
		if skid_timer >= 0.055:
			skid_timer = 0.0
			_drop_skidmark(wrap.position, vyaw)
		drift_accum += dt * (28.0 if is_burning_out else absf(drive_speed) * 4.5)
		if drift_accum >= 22.0:
			var pts: int = int(drift_accum)
			drift_accum = 0.0
			drift_combo += 1
			drift_points_earned.emit(pts, drift_combo)
	else:
		drift_combo = 0

	# Speeding heat & 4 Speed Traps
	var kmh: int = get_speed_kmh()
	if kmh >= 62 and speed_heat_cd <= 0.0:
		speed_heat_cd = 6.5
		speeding_alert.emit(kmh)
	if speed_trap_cd <= 0.0 and kmh >= 75:
		for stp in speed_traps:
			if Vector2(wrap.position.x - stp.x, wrap.position.z - stp.z).length() < 5.5:
				speed_trap_cd = 5.0
				time_attack_update.emit("测速雷达抓拍! 极速 %d KM/H · 狂飙奖励 +$80" % kmh)
				drift_points_earned.emit(80, maxi(1, drift_combo))
				break

	# Time-Attack Campus Circuit
	if ta_active and ta_points.size() > 0:
		ta_timer += dt
		var goal: Vector3 = ta_points[ta_cp_idx]
		if Vector2(wrap.position.x - goal.x, wrap.position.z - goal.z).length() < 6.5:
			ta_cp_idx += 1
			if ta_cp_idx >= ta_points.size():
				var rec: float = ta_timer
				var prev_pb: float = ta_best_sec
				if ta_best_sec <= 0.0 or rec < ta_best_sec:
					ta_best_sec = rec
					_save_ta_pb()
				var delta_str: String = (" (破纪录! 快了 %.1fs)" % (prev_pb - rec)) if (prev_pb > 0.0 and rec < prev_pb) else ""
				time_attack_update.emit("环校计时完赛! %.1f 秒%s" % [rec, delta_str])
				drift_points_earned.emit(300, 3)
				ta_active = false
				if ta_beacon:
					ta_beacon.visible = false
			else:
				if ta_beacon:
					ta_beacon.position = ta_points[ta_cp_idx] + Vector3(0.0, 2.75, 0.0)
				time_attack_update.emit("检查点 %d/%d · 当前 %.1fs" % [ta_cp_idx, ta_points.size(), ta_timer])

	# Wheel spin & steering
	var wheel_r: float = float(spec["wheel_r"])
	var roll_delta: float = -35.0 * dt if is_burning_out else (-(drive_speed * dt) / maxf(0.1, wheel_r))
	var wheels: Dictionary = v["wheels"]
	for wk in ["fl", "fr", "rl", "rr"]:
		var wnd: Node3D = wheels.get(wk) as Node3D
		if wnd:
			if not is_burning_out or wk == "rl" or wk == "rr":
				wnd.rotation.x += roll_delta
			if wk == "fl" or wk == "fr":
				wnd.rotation.y = steer_angle

	# 5-Mode Vehicle Camera Rig
	cam_chase_yaw = lerp_angle(cam_chase_yaw, vyaw, minf(1.0, dt * 5.6))
	if cam_mode == 2:
		# Hood cam
		camera.position = wrap.position + fwd * 0.45 + Vector3(0.0, 1.38, 0.0)
		camera.look_at(camera.position + fwd * 12.0, Vector3.UP)
	elif cam_mode == 3:
		# Bumper cam
		camera.position = wrap.position + fwd * 1.9 + Vector3(0.0, 0.62, 0.0)
		camera.look_at(camera.position + fwd * 14.0, Vector3.UP)
	elif cam_mode == 4:
		# Cinematic orbit cam
		cam_orbit_ang += dt * 0.48
		var orb := Vector3(sin(cam_chase_yaw + cam_orbit_ang), 0.0, cos(cam_chase_yaw + cam_orbit_ang))
		camera.position = wrap.position + orb * (float(spec["cam_dist"]) + 1.8) + Vector3(0.0, 2.6, 0.0)
		camera.look_at(wrap.position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	else:
		# 0 = Standard Chase, 1 = Wide Drift Cam
		var mult_d: float = 1.28 if cam_mode == 1 else 1.0
		var c_dist: float = float(spec["cam_dist"]) * mult_d + norm_spd * 1.45
		var c_h: float = float(spec["cam_h"]) * (1.18 if cam_mode == 1 else 1.0)
		var cam_back := Vector3(sin(cam_chase_yaw), 0.0, cos(cam_chase_yaw))
		var desired_cam := wrap.position + cam_back * c_dist + Vector3(0.0, c_h, 0.0)
		desired_cam.y = maxf(desired_cam.y, float(ground_fn.call(desired_cam.x, desired_cam.z)) + 0.9)
		camera.position = camera.position.lerp(desired_cam, minf(1.0, dt * 11.0))
		camera.look_at(wrap.position + Vector3(0.0, 1.05, 0.0), Vector3.UP)

	var target_fov: float = 64.0 + norm_spd * 15.0 + (9.0 if is_nitro_active else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 7.5))
	return wrap.position


func _save_ta_pb() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("time_attack", "best_sec", ta_best_sec)
	cfg.save("user://languang_ta_pb.cfg")


func _load_ta_pb() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://languang_ta_pb.cfg") == OK:
		ta_best_sec = float(cfg.get_value("time_attack", "best_sec", 0.0))


func get_radar_points() -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	for v in vehicles:
		var pos: Vector3 = (v["root"] as Node3D).position
		pts.append({"pos": pos, "name": str(v["spec"]["name"])})
	return pts
