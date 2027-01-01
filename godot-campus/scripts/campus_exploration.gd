extends RefCounted
## 课后探索。只存已盖章的地点和个人最好成绩，重进校园时可从任何地点开始。

# 导航落在桌边和台前的空地。look 是回访时的取景方向，坐标均来自校园平面图。
const STOPS := [
	{"id":"reading", "title":"石桌阅读", "px":Vector2(690,842), "look":Vector2(696,842),
		"action":"翻开桌上的书", "note":"书页里夹着一片叶子，背面写着「明天见」。"},
	{"id":"rally", "title":"乒乓球台", "px":Vector2(461,850), "look":Vector2(461,843),
		"action":"发球，回击三次", "note":"第三拍擦过球网，落在了白线上。"},
	{"id":"gallery", "title":"东翼连廊", "px":Vector2(985,690), "look":Vector2(985,651),
		"action":"沿连廊走到北端", "note":"穿过最后一排廊柱，脚步声突然轻了。"},
	{"id":"flag", "title":"操场旗台", "px":Vector2(1353,215), "look":Vector2(1353,208),
		"action":"对准中间的旗杆取景", "note":"三面旗在同一阵风里展开了。"},
	{"id":"relay", "title":"田径场终点", "px":Vector2(1491,343), "look":Vector2(1491,381),
		"action":"开始计时折返跑", "note":"踩过白线，又跑了几步才停下来。"},
]
const REACH := 4.8
const GOAL_RADIUS := 2.1
const RETURN_TIME := 1.45
const HIT_WINDOW := 0.43

var stamps: Array[String] = []
var best_seconds := 0.0
var points: Array[Vector3] = []
var _look: Array[Vector3] = []
var _active := -1
var _elapsed := 0.0
var _returning := false
var _hits := 0
var _ring: MeshInstance3D
var _ball: MeshInstance3D


func setup(game) -> void:
	for stop: Dictionary in STOPS:
		points.append(_ground(game, stop.px))
		_look.append(_ground(game, stop.look))
	# 只在运动中显示一个目标。跟随原有任务节点在封面隐藏。
	var hoop := TorusMesh.new()
	hoop.outer_radius = GOAL_RADIUS
	hoop.inner_radius = GOAL_RADIUS - 0.15
	hoop.rings = 32
	hoop.ring_segments = 6
	_ring = _prop(game.missions, hoop, Color("48c6b1"))
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	ball.radial_segments = 12
	ball.rings = 6
	_ball = _prop(game.missions, ball, Color("ffaf24"))


func _prop(parent: Node, mesh: Mesh, tint: Color) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	prop.material_override = material
	prop.mesh = mesh
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop.hide()
	parent.add_child(prop)
	return prop


func _ground(game, px: Vector2) -> Vector3:
	var point: Vector3 = game._px_to_world(px.x, px.y)
	point.y = game._analytic_ground(point.x, point.z)
	return point


func restore(saved: Variant, best: Variant) -> void:
	_clear()
	stamps.clear()
	best_seconds = 0.0
	if saved is Array:
		for id in saved:
			if id is String and not stamps.has(id) and STOPS.any(func(stop): return stop.id == id):
				stamps.append(id)
	if stamps.has("relay") and (best is float or best is int) and is_finite(best) and best > 0:
		best_seconds = float(best)


func complete() -> bool:
	return stamps.size() == STOPS.size()


func _clear() -> void:
	_active = -1
	_elapsed = 0.0
	_returning = false
	_hits = 0
	_ring.hide()
	_ball.hide()


func choose(game, index: int) -> bool:
	if index < 0 or index >= points.size() or game.missions.mission_id != 0:
		return false
	var destination := points[index]
	if not game._safe_exit(destination):
		game.journal.status = "落点暂时无法通行，请从地图选择附近的路面"
		game._refresh_book()
		return false
	if not complete():
		_clear()
		game._mark_destination(destination)
		return true
	if game.vehicles.is_driving() or game.rig.app_mode != "walk":
		game.journal.status = "回到步行模式后可以快速回访"
		game._refresh_book()
		return false
	_clear()
	game.teaching.level = 0
	game.teaching.active_block = ""
	var facing := _look[index] - destination
	var yaw := atan2(-facing.x, -facing.z)
	game.rig.reset_pose(destination, yaw, -0.24)
	game.rig.on_ground = true
	game.companion_pos = destination + Vector3(1.4, 0, 1.6).rotated(Vector3.UP, yaw)
	game.companion_pos.y = game._analytic_ground(game.companion_pos.x, game.companion_pos.z)
	game._sync_indoor_ambient(true, 0.0, true, destination)
	var was_marked: bool = game.missions.custom_gps_active and destination.is_equal_approx(game.missions.custom_gps_target)
	if was_marked: game.missions.clear_marker()
	if not game.journal.save(game):
		game.hud.show_toast(game.journal.status)
	else:
		game.hud.show_toast("回访 · " + str(STOPS[index].title))
	return true


func _available(game) -> bool:
	return game.rig.app_mode == "walk" and not game.vehicles.is_driving() and game.missions.mission_id == 0


func _nearby(game) -> int:
	if not _available(game) or not game.rig.on_ground:
		return -1
	var pos: Vector3 = game.rig.player_pos
	for i in points.size():
		if absf(pos.y - points[i].y) < 1.0 and pos.distance_squared_to(points[i]) <= REACH * REACH:
			return i
	return -1


func tracking(game) -> String:
	var i := _active
	if i < 0 and game.missions.custom_gps_active:
		var target: Vector3 = game.missions.custom_gps_target
		for j in points.size():
			if points[j].distance_squared_to(target) < 0.01:
				i = j
				break
	if i < 0:
		return ""
	return "课后探索  %d / %d  ·  %s" % [stamps.size(), STOPS.size(), STOPS[i].title]


func _turn(game, point: Vector3) -> String:
	var offset: Vector3 = point - game.rig.player_pos
	var delta := wrapf(atan2(-offset.x, -offset.z) - game.rig.yaw, -PI, PI)
	if absf(delta) < deg_to_rad(26.0): return ""
	if absf(delta) > deg_to_rad(145.0): return "转身"
	return "向左转" if delta > 0 else "向右转"


func prompt(game) -> String:
	if _active < 0:
		var index := _nearby(game)
		if index < 0: return ""
		var stop: Dictionary = STOPS[index]
		var mark := "★ " if stamps.has(stop.id) else ""
		return "[E] %s%s · %s" % [mark, stop.title, stop.action]
	match STOPS[_active].id:
		"reading": return "[E] 翻到下一页 · 读完这封信"
		"rally":
			var cue := "现在回球！" if _elapsed >= RETURN_TIME - HIT_WINDOW else "等球靠近"
			return "[E] %s  ·  回击 %d / 3" % [cue, _hits]
		"flag":
			var turn := _turn(game, _look[_active])
			return "[E] 记下旗影" if turn.is_empty() else "[E] %s，对准旗杆后记录" % turn
	var turn := _turn(game, _ring.position)
	var direction := "向前" if turn.is_empty() else turn
	var metres: float = game.rig.player_pos.distance_to(_ring.position)
	var goal := "终点" if _returning else "绿圈"
	return "[E] 退出本轮  ·  %s到%s  %d 米  ·  %.1f 秒" % [direction, goal, ceili(metres), _elapsed]


func interact(game) -> void:
	if not _available(game) or not game.rig.on_ground or game.hud.quick_open or game.gta_menu.menu_open:
		return
	if _active < 0:
		_active = _nearby(game)
		if _active < 0: return
		match STOPS[_active].id:
			"reading": game.hud.show_toast("第一页 · 放学后，来老地方碰头吧。")
			"rally":
				_ball.show()
				_move_ball()
				game.hud.show_toast("乒乓练习 · 提示「现在回球」时按互动，接满三球")
			"flag": game.hud.show_toast("转动视角，让中间的旗杆落在画面中央，再按互动。")
			"gallery", "relay":
				_ring.position = _look[_active] + Vector3.UP * 0.14
				_ring.show()
				game.hud.show_toast("穿过连廊，走进绿圈" if STOPS[_active].id == "gallery" else "跑进绿圈，再折返回到白线")
		return
	match STOPS[_active].id:
		"reading": _finish(game)
		"flag":
			if _turn(game, _look[_active]).is_empty():
				_finish(game)
			else:
				game.hud.show_toast("朝中间的旗杆转动视角")
		"rally":
			if _elapsed < RETURN_TIME - HIT_WINDOW:
				game.hud.show_toast("早了一点，等球靠近再回击")
				return
			_hits += 1
			_elapsed = 0.0
			game.audio.play_sfx("ball_bounce", -5.0, 1.8)
			if _hits == 3: _finish(game)
			else: game.hud.show_toast("回球成功  %d / 3" % _hits)
		_:
			_clear()
			game.hud.show_toast("已结束本轮，回到起点可以重试")


func _move_ball() -> void:
	# 调整两段球程，让每次过网都在弧顶，落点分别位于两侧台面。
	var leg := _elapsed / RETURN_TIME * 2.0
	var progress := fmod(leg, 1.0)
	var z := lerpf(1.32, -1.32, progress)
	if leg >= 1.0: z = -z
	var height := 0.81 + 0.49 * absf(cos(progress * TAU))
	_ball.position = _look[_active] + Vector3(0, height, z)


func step(game, dt: float) -> void:
	if _active < 0: return
	var pos: Vector3 = game.rig.player_pos
	var limit := 19.0 if _ring.visible else REACH + 0.8
	if not _available(game):
		_clear()
		return
	if pos.distance_to(points[_active]) > limit:
		var title: String = STOPS[_active].title
		_clear()
		game.hud.show_toast("已离开%s，回来可以重试" % title)
		return
	_elapsed += dt
	if _ball.visible:
		if _elapsed >= RETURN_TIME:
			_elapsed = fmod(_elapsed, RETURN_TIME)
			game.hud.show_toast("再来一球 · 已接住 %d / 3" % _hits)
		_move_ball()
	elif _ring.visible and game.rig.on_ground and pos.distance_to(_ring.position) < GOAL_RADIUS:
		if STOPS[_active].id == "relay" and not _returning:
			_returning = true
			_ring.position = points[_active] + Vector3.UP * 0.14
			game.audio.play_sfx("discover_chime", -4.0, 1.2)
			game.hud.show_toast("折返！回到终点白线")
		else:
			_finish(game)


func _finish(game) -> void:
	var stop: Dictionary = STOPS[_active]
	var first := not stamps.has(stop.id)
	if first: stamps.append(stop.id)
	var message: String = stop.note
	var record: bool = stop.id == "relay" and (best_seconds <= 0 or _elapsed < best_seconds)
	if record: best_seconds = _elapsed
	if stop.id == "relay":
		message = "折返 %.2f 秒  ·  最佳 %.2f 秒" % [_elapsed, best_seconds]
	if first:
		message += "  ·  课后探索 %d / %d" % [stamps.size(), STOPS.size()]
		if complete(): message += "\n已解锁手帐快速回访"
	_clear()
	if (first or record) and not game.journal.save(game):
		message += "\n进度未保存，请在手帐重试"
	game.audio.play_sfx("discover_chime", -2.0, 1.1)
	game.hud.show_toast(message)
