extends Node3D
class_name GtaMissions

## One tracked activity. Free exploration resumes when a challenge ends.
const WALK_STOPS := [10,2,1]
const WALK_NAMES := ["南侧篮球场", "林荫道", "东南校门"]
const WALK_NOTES := ["球架下的影子，已经拉到了边线外。", "穿过林荫道，沿着校墙往东走。", "走到校门口了。明天见。"]
var walk_step := 0
var walk_done := false
signal walk_progress_changed

signal mission_event(text: String, is_victory: bool, cash_reward: int)

const RACE_CHECKPOINTS_PX := [
	Vector2(781.5, 920.0), Vector2(1060.0, 1085.0), Vector2(1470.0, 1095.0), Vector2(1380.0, 860.0),
	Vector2(1360.0, 480.0), Vector2(1050.0, 220.0), Vector2(620.0, 220.0), Vector2(781.5, 845.0),
]

const COURIER_STOPS_PX := [
	{"name": "东南校门门卫室", "px": Vector2(1505.0, 1106.0)},
	{"name": "主楼一楼门厅前", "px": Vector2(781.5, 710.0)},
	{"name": "师生食府小卖部", "px": Vector2(506.0, 380.0)},
	{"name": "田径场看台入口", "px": Vector2(1210.0, 450.0)},
	{"name": "西翼101教室走廊", "px": Vector2(506.0, 816.0)},
]

var mission_id: int = 0
var checkpoint_idx: int = 0
var elapsed_sec: float = 0.0
var best_race_sec: float = 9999.0
var bball_start_score: int = 0
var bball_timer: float = 0.0
var drift_score: int = 0
var courier_done: int = 0
var courier_stop_idx: int = 0
var escape_timer: float = 0.0

var custom_gps_active: bool = false
var custom_gps_target := Vector3.ZERO
var has_active_target: bool = false
var active_target := Vector3.ZERO

var race_points: Array[Vector3] = []
var courier_points: Array[Vector3] = []
var beacon_root: Node3D
var ring_mesh: MeshInstance3D
var beam_mesh: MeshInstance3D
var gps_arrow_mesh: MeshInstance3D


func setup_missions(px_to_world: Callable, ground_fn: Callable) -> void:
	race_points.clear()
	for p2 in RACE_CHECKPOINTS_PX:
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		race_points.append(wp)

	courier_points.clear()
	for cs in COURIER_STOPS_PX:
		var cp: Vector3 = px_to_world.call(cs["px"].x, cs["px"].y)
		cp.y = float(ground_fn.call(cp.x, cp.z))
		courier_points.append(cp)

	if not beacon_root:
		beacon_root = Node3D.new()
		add_child(beacon_root)

		var ring := TorusMesh.new()
		ring.inner_radius = 1.65
		ring.outer_radius = 2.05
		ring_mesh = MeshInstance3D.new()
		ring_mesh.mesh = ring
		ring_mesh.rotation.x = PI * 0.5
		ring_mesh.position.y = 1.25
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.18, 0.88, 1.0, 0.85)
		rmat.emission_enabled = true
		rmat.emission = Color(0.18, 0.88, 1.0)
		rmat.emission_energy_multiplier = 2.8
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mesh.material_override = rmat
		beacon_root.add_child(ring_mesh)

		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.35
		cyl.bottom_radius = 1.35
		cyl.height = 18.0
		beam_mesh = MeshInstance3D.new()
		beam_mesh.mesh = cyl
		beam_mesh.position.y = 9.0
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.78, 0.22, 0.16)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.76, 0.18)
		bmat.emission_energy_multiplier = 1.6
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam_mesh.material_override = bmat
		beacon_root.add_child(beam_mesh)
		beacon_root.visible = false

		# Floating overhead GTA direction arrow
		var cone := PrismMesh.new()
		cone.size = Vector3(0.42, 0.72, 0.16)
		gps_arrow_mesh = MeshInstance3D.new()
		gps_arrow_mesh.mesh = cone
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.24, 0.94, 1.0, 0.88)
		gmat.emission_enabled = true
		gmat.emission = Color(0.24, 0.94, 1.0)
		gmat.emission_energy_multiplier = 2.0
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gps_arrow_mesh.material_override = gmat
		gps_arrow_mesh.visible = false
		add_child(gps_arrow_mesh)


func set_custom_gps(wp: Vector3) -> void:
	custom_gps_target = wp
	custom_gps_active = true
	mission_event.emit("已标记目的地", false, 0)


func add_drift_score(pts: int) -> void:
	if mission_id == 4:
		drift_score += pts


func cycle_mission(baskets_scored: int, landmarks: Array, rpg: GtaRpgSystem = null) -> int:
	return select_mission((mission_id + 1) % 9,baskets_scored,landmarks,rpg)


func select_mission(index: int, baskets_scored: int, landmarks: Array, rpg: GtaRpgSystem = null) -> int:
	if index < 0 or index > 8: return mission_id
	if mission_id == 6 and index != 6 and rpg: rpg.clear_wanted()
	mission_id = index
	has_active_target = false
	checkpoint_idx = 0
	elapsed_sec = 0.0
	bball_start_score = baskets_scored
	bball_timer = 60.0
	drift_score = 0
	courier_done = 0
	courier_stop_idx = 1
	escape_timer = 25.0

	match mission_id:
		0:
			has_active_target = custom_gps_active
			if custom_gps_active: active_target = custom_gps_target
			mission_event.emit("已停止追踪", false, 0)
		1:
			has_active_target = true
			active_target = race_points[0]
			mission_event.emit("任务1: 校园极速大奖赛 (8检查点，通关奖励 ¥300!)", false, 0)
		2:
			has_active_target = true
			if landmarks.size() > 10: active_target = landmarks[10]["pos"]
			mission_event.emit("任务2: 南区篮球 60秒三分挑战 (每球¥40)", false, 0)
		3:
			mission_event.emit("校园巡礼 · 探索十二处地标", false, 0)
		4:
			has_active_target = false
			mission_event.emit("任务4: 漂移挑战 (按住 Space 飘移攒满 800 分奖励 ¥250!)", false, 0)
		5:
			has_active_target = true
			active_target = courier_points[courier_stop_idx]
			mission_event.emit("任务5: 校园快车快递员 (运送物资至 4 个校区站点，每单 ¥80!)", false, 0)
		6:
			has_active_target = false
			if rpg: rpg.add_heat(210.0, "主任警报演习")
			mission_event.emit("任务6: 教导主任三星追缉逃脱 (躲避巡逻车坚持 25 秒赏金 ¥350!)", false, 0)
		7:
			mission_event.emit("寻找二十枚校徽", false, 0)
		8:
			if landmarks.size() > WALK_STOPS[walk_step]:
				active_target = landmarks[WALK_STOPS[walk_step]].pos
				has_active_target = true
			mission_event.emit("放学路上 · 去" + WALK_NAMES[walk_step],false,0)
	return mission_id


func clear_marker() -> void:
	custom_gps_active = false
	if mission_id == 0:
		has_active_target = false
		if beacon_root: beacon_root.hide()
		if gps_arrow_mesh: gps_arrow_mesh.hide()


func step_missions(dt: float, actor_pos: Vector3, baskets_scored: int, landmarks: Array, rpg: GtaRpgSystem = null) -> void:
	if mission_id == 0:
		if custom_gps_active:
			has_active_target = true
			active_target = custom_gps_target
			if Vector2(actor_pos.x - active_target.x, actor_pos.z - active_target.z).length() < 4.5:
				clear_marker()
				mission_event.emit("已到达目的地", false, 0)
		else:
			has_active_target = false

	elif mission_id == 1 and not race_points.is_empty():
		elapsed_sec += dt
		active_target = race_points[checkpoint_idx]
		has_active_target = true
		if Vector2(actor_pos.x - active_target.x, actor_pos.z - active_target.z).length() < 5.0:
			checkpoint_idx += 1
			if checkpoint_idx >= race_points.size():
				if elapsed_sec < best_race_sec:
					best_race_sec = elapsed_sec
				mission_id = 0
				has_active_target = false
				mission_event.emit("竞速大奖赛夺冠! 用时 %.1fs  奖励 +¥300!" % elapsed_sec, true, 300)
				checkpoint_idx = 0
				elapsed_sec = 0.0
			else:
				mission_event.emit("通过检查点 %d/%d!" % [checkpoint_idx, race_points.size()], false, 0)

	elif mission_id == 2:
		bball_timer = maxf(0.0, bball_timer - dt)
		if landmarks.size() > 10: active_target = landmarks[10]["pos"]
		has_active_target = true
		var gained: int = baskets_scored - bball_start_score
		if bball_timer <= 0.0:
			var bonus: int = gained * 40
			mission_id = 0
			has_active_target = false
			mission_event.emit("三分挑战结束! 命中 %d 球  +¥%d" % [gained, bonus], gained >= 2, bonus)
			bball_start_score = baskets_scored
			bball_timer = 60.0

	elif mission_id == 3:
		has_active_target = false
		for lm in landmarks:
			if not bool(lm.get("found", false)):
				active_target = lm["pos"]
				has_active_target = true
				break

		if not has_active_target and not landmarks.is_empty():
			mission_id = 0
			mission_event.emit("校园巡礼 · 所有地标已打卡",true,0)

	elif mission_id == 4:
		has_active_target = false
		if drift_score >= 800:
			if rpg and drift_score > rpg.best_drift_pts:
				rpg.best_drift_pts = drift_score
			mission_id = 0
			mission_event.emit("飘移大师达成! (%d 分)  奖励 +¥250!" % drift_score, true, 250)
			drift_score = 0

	elif mission_id == 5 and not courier_points.is_empty():
		active_target = courier_points[courier_stop_idx]
		has_active_target = true
		if Vector2(actor_pos.x - active_target.x, actor_pos.z - active_target.z).length() < 4.8:
			courier_done += 1
			courier_stop_idx = (courier_stop_idx + 1) % courier_points.size()
			if courier_done >= 4:
				mission_id = 0
				has_active_target = false
				mission_event.emit("四站全部送达 · 本单 +¥80，合计 ¥320", true, 80)
				courier_done = 0
			else:
				mission_event.emit("送达 (%d/4): 下一站 %s  +¥80" % [courier_done, str(COURIER_STOPS_PX[courier_stop_idx]["name"])], false, 80)

	elif mission_id == 6:
		has_active_target = false
		escape_timer -= dt
		if escape_timer <= 0.0:
			if rpg: rpg.clear_wanted()
			mission_event.emit("完美甩脱教导巡逻车! 赏金 +¥350!", true, 350)
			mission_id = 0

	elif mission_id == 7 and rpg:
		var nxt := rpg.get_next_uncollected_crest()
		has_active_target = (nxt != Vector3.ZERO)
		if has_active_target:
			active_target = nxt
		else:
			mission_id = 0
			mission_event.emit("校徽已集齐",true,0)

	elif mission_id == 8 and landmarks.size() > WALK_STOPS[walk_step]:
		has_active_target = true
		active_target = landmarks[WALK_STOPS[walk_step]].pos
		if Vector2(actor_pos.x-active_target.x, actor_pos.z-active_target.z).length() < 9.0:
			var note: String = WALK_NOTES[walk_step]
			walk_step += 1
			if walk_step == WALK_STOPS.size():
				var first := not walk_done
				walk_done = true
				walk_step = 0
				mission_id = 0
				has_active_target = false
				mission_event.emit(note,true,100 if first else 0)
			else:
				active_target = landmarks[WALK_STOPS[walk_step]].pos
				mission_event.emit(note,false,0)
			walk_progress_changed.emit()

	if beacon_root:
		beacon_root.visible = has_active_target
		if has_active_target:
			beacon_root.position = active_target
			if ring_mesh:
				ring_mesh.rotation.z += dt * 2.2
				ring_mesh.position.y = 1.45 + sin(Time.get_ticks_msec() * 0.005) * 0.25

	if gps_arrow_mesh:
		var show_arr: bool = has_active_target and Vector2(actor_pos.x - active_target.x, actor_pos.z - active_target.z).length() > 7.5
		gps_arrow_mesh.visible = show_arr
		if show_arr:
			gps_arrow_mesh.position = actor_pos + Vector3(0.0, 2.75, 0.0)
			var dir := Vector3(active_target.x - actor_pos.x, 0.0, active_target.z - actor_pos.z).normalized()
			gps_arrow_mesh.look_at(gps_arrow_mesh.position + dir, Vector3.UP)
			gps_arrow_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func get_hud_summary(baskets_scored: int, discovered_cnt: int, total_landmarks: int, rpg: GtaRpgSystem = null) -> String:
	match mission_id:
		0:
			return "前往标记地点" if custom_gps_active else "自由漫游"
		1:
			var best_str: String = (" | 最佳 %.1fs" % best_race_sec) if best_race_sec < 900.0 else ""
			return "大奖赛: 点 %d/%d | %.1fs%s" % [checkpoint_idx + 1, race_points.size(), elapsed_sec, best_str]
		2:
			return "三分挑战: 命中 %d 球 | 剩余 %ds" % [baskets_scored - bball_start_score, int(ceilf(bball_timer))]
		3:
			return "全校巡礼: 已打卡 %d / %d 地标" % [discovered_cnt, total_landmarks]
		4:
			return "飘移大师: %d / 800 分 (按住Space漂移)" % drift_score
		5:
			return "校园快车 (%d/4): 前往 %s" % [courier_done, str(COURIER_STOPS_PX[courier_stop_idx]["name"])]
		6:
			return "三星追缉逃脱倒计时: %d 秒!" % maxi(0, int(ceilf(escape_timer)))
		7:
			var cnt: int = rpg.collected_crests.size() if rpg else 0
			return "校徽收集 · %d / 20" % cnt
		8:
			return "放学路上  %d / 3  ·  %s" % [walk_step + 1, WALK_NAMES[walk_step]]
	return ""
