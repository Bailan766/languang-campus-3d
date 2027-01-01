extends Node3D
class_name GtaRpgSystem

## GTA San Andreas Campus RPG Progression, Wanted Stars, 20 Hidden Golden Crests, Patrol EV & Save State (v5.0.0).

signal status_toast(msg: String)
signal cash_earned(amount: int)
signal wanted_changed(stars: int)

const SAVE_PATH := "user://languang_sa_save.json"

const CREST_SPOTS_PX := [
	Vector2(781.5, 660.0), Vector2(781.5, 770.0), Vector2(496.0, 774.5), Vector2(455.0, 650.0),
	Vector2(1112.0, 650.0), Vector2(506.0, 356.0), Vector2(488.0, 480.0), Vector2(1040.0, 530.0),
	Vector2(1365.0, 815.0), Vector2(1285.0, 815.0), Vector2(1445.0, 815.0), Vector2(1182.0, 440.0),
	Vector2(1353.0, 228.0), Vector2(1353.0, 652.0), Vector2(690.0, 200.0), Vector2(888.0, 200.0),
	Vector2(1505.0, 1106.0), Vector2(1140.0, 1106.0), Vector2(395.0, 845.0), Vector2(1165.0, 845.0),
]

var health: float = 100.0
var stamina: float = 100.0
var cash: int = 500
var respect: int = 10
var driving_skill: float = 15.0
var basketball_skill: float = 10.0

var wanted_stars: int = 0
var wanted_heat: float = 0.0
var wanted_decay_timer: float = 0.0
var best_drift_pts: int = 0

var super_jump_cheat: bool = false
var inf_nitro_cheat: bool = false
var clock_hours: float = 10.5
var clock_flowing: bool = false

var collected_crests: Array[int] = []
var crest_nodes: Array[Node3D] = []
var crest_positions: Array[Vector3] = []

var patrol_root: Node3D
var patrol_pos := Vector3(50.0, 0.1, 60.0)
var patrol_yaw: float = 0.0
var siren_timer: float = 0.0
var beacon_l: OmniLight3D
var beacon_r: OmniLight3D

var tuck_shop_pos := Vector3.ZERO
var audio_ref: AudioManager


func setup_rpg(px_to_world: Callable, ground_fn: Callable, p_audio: AudioManager) -> void:
	audio_ref = p_audio
	load_save()

	tuck_shop_pos = px_to_world.call(506.0, 356.0)
	tuck_shop_pos.y = float(ground_fn.call(tuck_shop_pos.x, tuck_shop_pos.z))

	# Spawn 20 spinning golden hidden Languang crests across the campus
	for cn in crest_nodes:
		if cn and is_instance_valid(cn):
			cn.queue_free()
	crest_nodes.clear()
	crest_positions.clear()

	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.82, 0.18)
	star_mat.metallic = 0.88
	star_mat.roughness = 0.18
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.72, 0.14)
	star_mat.emission_energy_multiplier = 1.8

	for i in range(CREST_SPOTS_PX.size()):
		var p2: Vector2 = CREST_SPOTS_PX[i]
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z)) + 1.15
		crest_positions.append(wp)

		var nd := Node3D.new()
		nd.position = wp
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.10
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.rotation.x = PI * 0.5
		mi.material_override = star_mat
		nd.add_child(mi)
		nd.visible = not collected_crests.has(i)
		add_child(nd)
		crest_nodes.append(nd)

	# Patrol Security EV (chases player if wanted_stars >= 1)
	if patrol_root and is_instance_valid(patrol_root):
		patrol_root.queue_free()
	patrol_root = Node3D.new()
	patrol_root.visible = false
	add_child(patrol_root)

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.5, 0.9, 3.2)
	body.mesh = bmesh
	body.position.y = 0.65
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.12, 0.34, 0.68)
	bmat.roughness = 0.28
	body.material_override = bmat
	patrol_root.add_child(body)

	var roof := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(1.38, 0.12, 2.2)
	roof.mesh = rmesh
	roof.position.y = 1.65
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.96, 0.98)
	roof.material_override = rmat
	patrol_root.add_child(roof)

	beacon_l = OmniLight3D.new()
	beacon_l.position = Vector3(-0.35, 1.85, 0.4)
	beacon_l.light_color = Color(0.15, 0.55, 1.0)
	beacon_l.omni_range = 14.0
	beacon_l.light_energy = 2.5
	patrol_root.add_child(beacon_l)

	beacon_r = OmniLight3D.new()
	beacon_r.position = Vector3(0.35, 1.85, 0.4)
	beacon_r.light_color = Color(1.0, 0.16, 0.18)
	beacon_r.omni_range = 14.0
	beacon_r.light_energy = 2.5
	patrol_root.add_child(beacon_r)


func add_cash(amt: int, save_now: bool = true) -> void:
	cash += amt
	cash_earned.emit(amt)
	if audio_ref:
		audio_ref.play_sfx("cash_pickup", -3.0, 1.0)
	if save_now:
		save_progress()


func add_heat(pts: float, reason: String = "") -> void:
	var prev_stars: int = wanted_stars
	wanted_heat = clampf(wanted_heat + pts, 0.0, 500.0)
	wanted_decay_timer = 15.0
	wanted_stars = clampi(int(ceilf(wanted_heat / 95.0)), 0, 5)
	if wanted_stars > prev_stars:
		wanted_changed.emit(wanted_stars)
		if not reason.is_empty():
			status_toast.emit("通缉警星 %d ★ (%s) · 换装或甩开巡逻车即可解除!" % [wanted_stars, reason])
		if audio_ref:
			audio_ref.play_sfx("siren_patrol", -4.0, 1.0)


func clear_wanted() -> void:
	if wanted_stars > 0 or wanted_heat > 0.0:
		wanted_heat = 0.0
		wanted_stars = 0
		wanted_decay_timer = 0.0
		wanted_changed.emit(0)
		if patrol_root:
			patrol_root.visible = false
		status_toast.emit("通缉已解除 · 威望 +%d" % 5)
		respect += 5


func is_near_tuck_shop(pos: Vector3) -> bool:
	return Vector2(pos.x - tuck_shop_pos.x, pos.z - tuck_shop_pos.z).length() < 4.5


func buy_tuck_snack() -> void:
	var cost: int = 15 if cash >= 15 else 0
	cash -= cost
	health = 100.0
	stamina = 100.0
	respect += 2
	if audio_ref:
		audio_ref.play_sfx("cash_pickup", -2.0, 1.1)
	status_toast.emit("蓝光小卖部补给成功! 体力与生命已满 (消费 ¥%d)" % cost)
	save_progress()


func step_rpg(dt: float, actor_pos: Vector3, is_sprinting: bool, is_nitro: bool, ground_fn: Callable, blocked_fn: Callable, inside_fn: Callable) -> void:
	if clock_flowing:
		clock_hours = fmod(clock_hours + dt * 0.18, 24.0)

	# Stamina / Nitro management
	if inf_nitro_cheat:
		stamina = 100.0
	elif is_nitro:
		stamina = maxf(0.0, stamina - dt * 24.0)
	elif is_sprinting:
		stamina = maxf(0.0, stamina - dt * 9.5)
	else:
		stamina = minf(100.0, stamina + dt * 16.0)

	# Hidden Golden Crests spin & pickup check
	var t_now: float = Time.get_ticks_msec() * 0.003
	for i in range(crest_nodes.size()):
		var nd: Node3D = crest_nodes[i]
		if not nd or not nd.visible:
			continue
		nd.rotation.y = t_now + float(i) * 0.4
		nd.position.y = crest_positions[i].y + sin(t_now * 1.4 + float(i)) * 0.14
		var d: float = Vector2(actor_pos.x - crest_positions[i].x, actor_pos.z - crest_positions[i].z).length()
		if d < 2.35:
			nd.visible = false
			if not collected_crests.has(i):
				collected_crests.append(i)
			respect += 10
			add_cash(100, true)
			if collected_crests.size() >= crest_nodes.size():
				inf_nitro_cheat = true
				status_toast.emit("全校 20 枚黄金校徽集齐!! 解锁【永久无限氮气】!")
			else:
				status_toast.emit("收集黄金校徽 (%d / %d)  +¥100" % [collected_crests.size(), crest_nodes.size()])

	# Wanted decay & Patrol Security EV chase
	if wanted_stars > 0:
		if not patrol_root.visible:
			patrol_pos = actor_pos + Vector3(36.0, 0.0, 28.0)
			patrol_pos.y = float(ground_fn.call(patrol_pos.x, patrol_pos.z))
			patrol_root.visible = true
		patrol_root.position = patrol_pos
		var diff := Vector2(actor_pos.x - patrol_pos.x, actor_pos.z - patrol_pos.z)
		var dist: float = diff.length()
		if dist > 4.2:
			var dir := diff / dist
			var p_spd: float = 9.0 + float(wanted_stars) * 2.2
			var nx: float = patrol_pos.x + dir.x * p_spd * dt
			var nz: float = patrol_pos.z + dir.y * p_spd * dt
			var gy: float = float(ground_fn.call(nx, nz))
			if not bool(blocked_fn.call(nx, nz, gy + 0.5)) and bool(inside_fn.call(nx, nz)):
				patrol_pos.x = nx
				patrol_pos.z = nz
				patrol_pos.y = lerpf(patrol_pos.y, gy, minf(1.0, dt * 10.0))
			patrol_yaw = lerp_angle(patrol_yaw, atan2(-dir.x, -dir.y), minf(1.0, dt * 6.0))
			patrol_root.rotation.y = patrol_yaw
		else:
			# Close patrol bump slows/ticks gentle warning without unfair instant game-over
			health = maxf(25.0, health - dt * 4.0)

		# Alternating red/blue patrol strobe + periodic siren chirp
		siren_timer += dt
		var flash: bool = fmod(siren_timer, 0.40) < 0.20
		if beacon_l: beacon_l.light_energy = 4.5 if flash else 0.2
		if beacon_r: beacon_r.light_energy = 0.2 if flash else 4.5
		if dist < 24.0 and fmod(siren_timer, 4.5) < dt:
			if audio_ref: audio_ref.play_sfx("siren_patrol", -6.0, 1.0)

		if dist > 38.0:
			wanted_decay_timer -= dt
			if wanted_decay_timer <= 0.0:
				clear_wanted()


func get_next_uncollected_crest() -> Vector3:
	for i in range(crest_nodes.size()):
		if crest_nodes[i] and crest_nodes[i].visible:
			return crest_positions[i]
	return Vector3.ZERO


func get_clock_str() -> String:
	var h: int = int(floorf(clock_hours)) % 24
	var m: int = int(floorf((clock_hours - floorf(clock_hours)) * 60.0)) % 60
	return "%02d:%02d" % [h, m]


func save_progress() -> bool:
	var data := {
		"cash": cash,
		"respect": respect,
		"driving_skill": driving_skill,
		"basketball_skill": basketball_skill,
		"best_drift_pts": best_drift_pts,
		"collected_crests": collected_crests,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.flush()
		return f.get_error() == OK
	return false


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		cash = int(d.get("cash", cash))
		respect = int(d.get("respect", respect))
		driving_skill = float(d.get("driving_skill", driving_skill))
		basketball_skill = float(d.get("basketball_skill", basketball_skill))
		best_drift_pts = int(d.get("best_drift_pts", 0))
		var cr = d.get("collected_crests", [])
		if cr is Array:
			collected_crests.clear()
			for v in cr:
				if (v is float or v is int) and int(v) >= 0 and int(v) < CREST_SPOTS_PX.size() and not collected_crests.has(int(v)):
					collected_crests.append(int(v))
			inf_nitro_cheat = collected_crests.size() == CREST_SPOTS_PX.size()
