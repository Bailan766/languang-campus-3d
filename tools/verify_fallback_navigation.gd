extends SceneTree
## Public, data-only regression. No GLB, mesh, rig, door animation or visual checks.
## The full-asset verify_campus_navigation.gd remains a separate release gate.

var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures <= 20:
			print("[Fallback] FAIL ", reason)

func _at(px: Vector2) -> Vector3:
	var p: Vector3 = game._px_to_world(px.x, px.y)
	p.y = game._analytic_ground(p.x, p.z)
	return p

func _walk(delta: Vector2) -> void:
	var steps := maxi(1, ceili(delta.length() / 0.14))
	for _i in steps:
		game._resolve_horizontal(delta.x / steps, delta.y / steps)
		var p: Vector3 = game.rig.player_pos
		game.rig.player_pos.y = game._analytic_ground(p.x, p.z)

func _hall(hall: Dictionary) -> void:
	var label := str(hall.key) + str(hall.front)
	var inward: Vector2 = hall.inward
	var depth := float(hall.d) + 4.0 if hall.through else minf(11.0, float(hall.d) - 3.0)
	var start := _at(hall.front - inward * (hall.arc + 4.0))
	var goal := _at(hall.front + inward * depth)
	var delta: Vector2 = inward * (depth + hall.arc + 4.0) * game.m_per_px
	var lintel := _at(hall.front + inward * 0.5)
	_check(absf(game._ceiling_at(lintel.x, lintel.z) - hall.floor - 2.42) < 0.01, label + " lintel")
	game.rig.reset_pose(start, 0, 0)
	_walk(delta)
	_check(game.rig.player_pos.distance_to(goal) < 0.04, label + " entry")
	_walk(-delta)
	_check(game.rig.player_pos.distance_to(start) < 0.04, label + " return")
	for side in [-1, 1]:
		var right: Vector2 = hall.right * side
		var jamb := _at(hall.front + right * 6.0)
		_check(game._is_blocked(jamb.x, jamb.z, jamb.y), label + " wall")
		var inside := _at(hall.front + inward * 3.0)
		var ray := Vector3(right.x, 0, right.y)
		var limit: float = game._camera_clearance(inside + Vector3.UP * 1.5, ray, 14.0)
		_check(limit < hall.w * game.m_per_px + 0.12, label + " camera")
		game.rig.reset_pose(inside, 0, 0)
		game._resolve_horizontal(ray.x * 13.0, ray.z * 13.0)
		_check(game.rig.player_pos.distance_to(inside) < hall.w * game.m_per_px, label + " high-speed wall")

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
	_check(game.campus_root.name == &"CampusFallback", "expected procedural layout")
	_check(game.campus_root.get_child_count() > 1, "layout buildings")
	_check(game.player_hero.classic_avatar != null, "expected procedural avatar")
	_check(game.trees_data.size() == 698, "tree count")
	for tree: Array in game.trees_data:
		_check(game.commons.tree_hit(Vector2(tree[0], tree[1]), 0.36), "tree grid")
	_check(game.commons.halls.size() == 23, "hall count")
	for hall: Dictionary in game.commons.halls:
		_hall(hall)

	# Check classroom paths only. With no model there are no door leaves to operate.
	_check(game.teaching.rooms.size() == 108, "classroom count")
	for number in game.teaching.rooms:
		var room: Dictionary = game.teaching.rooms[number]
		game._visit_room(number)
		_check(game.rig.player_pos.distance_to(room.landing) < 0.04, "landing %d" % number)
		game._resolve_horizontal(0, -3.3 * room.side)
		_check((room.hinge.z - game.rig.player_pos.z) * room.side > 1.6, "entry %d" % number)
		game._resolve_horizontal(0, 3.3 * room.side)
		_check(game.rig.player_pos.distance_to(room.landing) < 0.04, "exit %d" % number)
	print("[Fallback] halls=", game.commons.halls.size(), " rooms=", game.teaching.rooms.size(), " trees=", game.trees_data.size(), " failures=", failures)
	quit(0 if failures == 0 else 1)
