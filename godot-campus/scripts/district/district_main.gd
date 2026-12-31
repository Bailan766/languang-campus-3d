extends Node3D

const Data = preload("res://scripts/district/district_data.gd")
const World = preload("res://scripts/district/district_world.gd")
const Actor = preload("res://scripts/district/district_actor.gd")
const Missions = preload("res://scripts/district/district_missions.gd")
const DistrictMap = preload("res://scripts/district/district_map.gd")
const Capture = preload("res://scripts/district/district_capture.gd")
const Preview = preload("res://scripts/district/district_preview.gd")
var district: World
var player: Actor
var vehicles: Array[Actor] = []
var occupied: Actor
var camera: Camera3D
var missions = Missions.new()
var small_map: DistrictMap
var large_map: DistrictMap
var hud: CanvasLayer
var status_label: Label
var task_label: Label
var hint_label: Label
var toast_label: Label
var menu_text: Label
var map_panel: Panel
var pause_panel: Panel
var yaw := 0.0
var pitch := -0.12
var first_person := false
var paused := false
var map_open := false
var attention := 0.0
var out_of_sight := 0.0
var chase_time := 0.0
var toast_time := 0.0
var refresh_timer := 0.0
var route_timer := 0.0
var near_location := ""
var camera_initialized := false
var capture = Capture.new()
var preview_mode := false
var preview = Preview.new()

func _ready() -> void:
	preview_mode = OS.get_cmdline_user_args().has("--district-preview")
	_setup_input()
	district = World.new()
	add_child(district)
	player = Actor.new()
	player.setup(false)
	player.position = Data.SPAWN
	add_child(player)
	for i in range(2):
		var vehicle = Actor.new()
		vehicle.setup(true, Color("6c7c81") if i == 0 else Color("796d5e"))
		vehicle.position = Vector3(217 + i * 10, 0.1, 140)
		vehicle.player_controlled = false
		vehicle.hard_collision.connect(_on_collision)
		add_child(vehicle)
		vehicles.append(vehicle)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = rad_to_deg(2 * atan(12.0 / 35.0))
	camera.near = 0.12
	camera.far = 1200
	add_child(camera)
	if preview_mode or OS.get_cmdline_user_args().has("--district-self-test"):
		missions.persistence_enabled = false
	else:
		missions.load_progress()
	get_viewport().scaling_3d_scale = 1.0
	district.dispute_resolved = int(missions.completed[2]) >= 2
	missions.message.connect(_toast)
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_toast("功能原型 / 美术未验收。到校门服务台按 E 接取委托；Tab 查看地图。")
	if preview_mode:
		paused = true
		district.set_time(1)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		toast_label.hide()
		call_deferred("_run_preview")
	elif OS.get_cmdline_user_args().has("--district-self-test"):
		call_deferred("_run_self_test")

func _run_preview() -> void:
	var metadata := {"district": Data.DISTRICT_NAME, "shadow_distance": district.sun.directional_shadow_max_distance, "ambient_energy": district.environment.ambient_light_energy, "tonemap_mode": district.environment.tonemap_mode, "ssao_enabled": district.environment.ssao_enabled}
	await preview.run(self, camera, status_label, task_label, hint_label, metadata)

func _setup_input() -> void:
	var keys := {"district_forward": KEY_W, "district_back": KEY_S, "district_left": KEY_A, "district_right": KEY_D}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventKey.new()
			event.physical_keycode = keys[action]
			InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if preview_mode:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not paused and not map_open:
		yaw -= event.relative.x * 0.0022
		pitch = clampf(pitch - event.relative.y * 0.0022, -0.75, 0.55)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if map_open:
			_toggle_map()
		else:
			paused = not paused
			pause_panel.visible = paused
			_update_mouse()
		return
	if event.physical_keycode == KEY_TAB and not paused:
		_toggle_map()
		return
	if paused or map_open:
		return
	match event.physical_keycode:
		KEY_E:
			if not near_location.is_empty():
				missions.interact(near_location, district.time_index == 3, occupied == null)
				district.dispute_resolved = int(missions.completed[2]) >= 2
		KEY_F:
			_toggle_vehicle()
		KEY_V:
			first_person = not first_person
			camera_initialized = false
		KEY_F9:
			_toast(capture.begin())
		KEY_F12:
			_capture_screenshot()
		KEY_T:
			if occupied == null and player.global_position.distance_to(Data.location("gate")) < 8:
				if missions.active_chain >= 0:
					_toast("进行委托时不能更换时段，请先完成或取消委托。")
				else:
					district.set_time(district.time_index + 1)
					_toast("光照时段：" + district.TIMES[district.time_index])

func _process(_delta: float) -> void:
	if capture.tick():
		_toast(capture.finish(_evidence_metadata()))

func _evidence_metadata() -> Dictionary:
	return {"district": Data.DISTRICT_NAME, "lighting": district.TIMES[district.time_index], "position": str(_position()), "internal_resolution_scale": get_viewport().scaling_3d_scale, "antialiasing_taa": get_viewport().use_taa, "paused": paused, "map_open": map_open, "note": "固定设置，人工实机路线；不代表写实美术已验收"}

func _capture_screenshot() -> void:
	await RenderingServer.frame_post_draw
	_toast(capture.save_screenshot(get_viewport(), camera, _evidence_metadata()))

func _physics_process(delta: float) -> void:
	if paused or map_open:
		return
	if occupied == null:
		player.step_player(delta, yaw, true)
	else:
		player.position = occupied.position
		player.velocity = Vector3.ZERO
	for vehicle in vehicles:
		vehicle.step_vehicle(delta, occupied == vehicle, true)
	missions.tick(delta, occupied != null, occupied.speed if occupied else 0.0, district.time_index == 3)
	district.tick_npcs(delta, _position())
	_tick_attention(delta)
	_update_camera(delta)
	toast_time = maxf(0, toast_time - delta)
	toast_label.visible = toast_time > 0
	refresh_timer -= delta
	if refresh_timer <= 0:
		refresh_timer = 0.15
		_update_hud()
	route_timer -= delta
	if route_timer <= 0:
		route_timer = 0.7
		_update_route()

func _position() -> Vector3:
	return occupied.global_position if occupied else player.global_position

func _update_camera(delta: float) -> void:
	var actor: Actor = occupied if occupied else player
	var pivot := actor.global_position + Vector3(0, 1.55, 0)
	player.visual.visible = occupied == null and not first_person
	if first_person:
		camera.global_position = pivot + Vector3(0, 0.15 if occupied == null else 0.35, 0)
		camera.rotation = Vector3(pitch, yaw, 0)
		return
	var distance := 7.2 if occupied else 5.5
	var direction := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	var desired := pivot + direction * distance
	var query := PhysicsRayQueryParameters3D.create(pivot, desired)
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		desired = hit["position"] + hit["normal"] * 0.25
	desired.y = maxf(0.35, desired.y)
	if not camera_initialized:
		camera.global_position = desired
		camera_initialized = true
	else:
		camera.global_position = camera.global_position.lerp(desired, 1 - exp(-delta * 14))
	camera.look_at(pivot)

func _toggle_vehicle() -> void:
	if occupied:
		if absf(occupied.speed) > 0.8:
			_toast("先停稳车辆，再按 F 下车。")
			return
		var exit_pos := Vector3.ZERO
		var found := false
		for direction in [occupied.global_basis.x, -occupied.global_basis.x, occupied.global_basis.z]:
			var candidate: Vector3 = occupied.position + direction * 2.8
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = (player.get_child(0) as CollisionShape3D).shape
			query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3(0, 0.95, 0))
			query.collision_mask = 1 | 2
			if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				exit_pos = candidate
				found = true
				break
		if not found:
			_toast("车门附近被挡住，请挪车后再下车。")
			return
		player.position = exit_pos
		player.collision_layer = 4
		player.collision_mask = 1 | 2
		occupied = null
		camera_initialized = false
		return
	for vehicle in vehicles:
		if player.position.distance_to(vehicle.position) < 4:
			occupied = vehicle
			player.collision_layer = 0
			player.collision_mask = 0
			yaw = vehicle.rotation.y
			camera_initialized = false
			_toast("W 加速 / S 制动或倒车 / A D 转向 / 空格急刹 / 停稳 F 下车")
			return
	_toast("靠近停车场配送车辆，再按 F 上车。")

func _on_collision(_impact: float) -> void:
	if occupied == null:
		return
	attention = minf(100, attention + 30)
	missions.add_collision()
	_toast("严重碰撞 · 警务关注增加。减速并避让行人。")

func _tick_attention(delta: float) -> void:
	var pos := _position()
	if occupied and absf(occupied.speed) > 7 and pos.distance_to(Data.location("dispute")) < 11:
		attention = minf(100, attention + delta * 18)
		if missions.active_chain == 2:
			missions.fail("驾车冲入纠纷区域")
	if attention <= 0:
		out_of_sight = 0
		chase_time = 0
		return
	var police: Node3D = district.npcs[4]["node"]
	var police_pos: Vector3 = police.global_position
	var visible_to_police := false
	if pos.distance_to(police_pos) < 48:
		var query := PhysicsRayQueryParameters3D.create(police_pos + Vector3.UP * 1.4, pos + Vector3.UP * 1.3)
		query.collision_mask = 1
		visible_to_police = get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	if visible_to_police:
		out_of_sight = 0
		var offset := pos - police_pos
		offset.y = 0
		if offset.length() > 2:
			police.global_position += offset.normalized() * delta * 3.4
			police.rotation.y = atan2(-offset.x, -offset.z)
		chase_time = chase_time + delta if offset.length() < 2.8 else 0.0
		if chase_time > 3:
			missions.fail("被巡逻员带回服务台")
			missions.cash = maxi(0, missions.cash - 20)
			missions.save_progress()
			if occupied:
				occupied.speed = 0
				occupied = null
			player.position = Data.SPAWN
			player.collision_layer = 4
			player.collision_mask = 1 | 2
			attention = 0
			_toast("已被带回服务台，缴纳 ¥20 修复费用（余额不足则扣至零）。")
	else:
		out_of_sight += delta
		if out_of_sight >= 5:
			attention = maxf(0, attention - delta * 12)
		chase_time = 0

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 21
	if ResourceLoader.exists("res://fonts/district_cjk.otf"):
		theme.default_font = load("res://fonts/district_cjk.otf")
	root.theme = theme
	status_label = _label(root, Vector2(28, 22), Vector2(1050, 60), 23)
	task_label = _label(root, Vector2(28, 106), Vector2(620, 120), 23)
	hint_label = _label(root, Vector2(28, 870), Vector2(1350, 125), 22)
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_label.position.y = -145
	toast_label = _label(root, Vector2(28, 265), Vector2(1100, 100), 22)
	toast_label.modulate = Color("f0d291")
	var disclaimer := _label(root, Vector2(-480, 20), Vector2(450, 75), 17)
	disclaimer.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	disclaimer.position = Vector2(-480, 20)
	disclaimer.text = "原创虚构街区 · 功能验证版\n角色 / 车辆 / 环境美术未验收\n60fps 为目标，尚未测量"
	small_map = DistrictMap.new()
	small_map.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	small_map.position = Vector2(-305, -305)
	small_map.size = Vector2(275, 275)
	small_map.clip_contents = true
	root.add_child(small_map)
	map_panel = _panel(root, Vector2(240, 110), Vector2(1380, 830))
	map_panel.visible = false
	var map_title := _label(map_panel, Vector2(24, 18), Vector2(1200, 50), 27)
	map_title.text = "澄川大学 · 南街 / 1000m × 1000m · Tab 返回"
	large_map = DistrictMap.new()
	large_map.position = Vector2(28, 85)
	large_map.size = Vector2(650, 650)
	large_map.expanded = true
	large_map.clip_contents = true
	map_panel.add_child(large_map)
	menu_text = _label(map_panel, Vector2(710, 85), Vector2(630, 650), 20)
	menu_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_panel = _panel(root, Vector2(520, 220), Vector2(850, 560))
	pause_panel.visible = false
	var pause_text := _label(pause_panel, Vector2(32, 24), Vector2(780, 330), 24)
	pause_text.text = "已暂停\n\nWASD 移动 / 鼠标视角 / Shift 奔跑\nE 交互 / F 上下车 / V 切换视角\nTab 地图与任务 / Esc 暂停\n校门服务台 T 切换光照（无进行中委托时）\nF9 预热后采集60秒原始帧时间 / F12 实机截图\n\n完成任务后自动保存金钱、声望与解锁进度。"
	var resume := Button.new()
	resume.text = "继续游戏"
	resume.position = Vector2(35, 370)
	resume.size = Vector2(220, 55)
	resume.pressed.connect(func():
		paused = false
		pause_panel.hide()
		_update_mouse())
	pause_panel.add_child(resume)
	var cancel := Button.new()
	cancel.text = "放弃当前委托"
	cancel.position = Vector2(285, 370)
	cancel.size = Vector2(245, 55)
	cancel.pressed.connect(func(): missions.fail("主动取消"))
	pause_panel.add_child(cancel)
	var original := Button.new()
	var original_available := ResourceLoader.exists("res://scenes/main.tscn")
	original.text = "返回原校园模式" if original_available else "退出测试版"
	original.position = Vector2(35, 450)
	original.size = Vector2(300, 55)
	original.pressed.connect(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if original_available:
			get_tree().change_scene_to_file("res://scenes/main.tscn")
		else:
			get_tree().quit())
	pause_panel.add_child(original)

func _label(parent: Control, pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("e8e7df"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _panel(parent: Control, pos: Vector2, dimensions: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = dimensions
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.075, 0.97)
	style.border_color = Color("7d8989")
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _update_hud() -> void:
	near_location = ""
	var nearest := 4.5
	for key in Data.LOCATIONS:
		var distance := _position().distance_to(Data.location(key))
		if distance < nearest:
			nearest = distance
			near_location = key
	status_label.text = "%s  ·  %s\n¥%d  声望 %d  ·  关注 %d/100  ·  %s" % [Data.DISTRICT_NAME, district.TIMES[district.time_index], missions.cash, missions.reputation, ceili(attention), "%d km/h" % roundi(absf(occupied.speed) * 3.6) if occupied else "体力 %d%%" % roundi(player.stamina)]
	task_label.text = missions.summary()
	var target_name: String = Data.LOCATIONS[missions.target_id()]["name"]
	var distance := roundi(_position().distance_to(Data.location(missions.target_id())))
	hint_label.text = "%s · %dm\n%s\nWASD 移动  Shift 跑  E 交互  F 上下车  Tab 地图  V 视角  Esc 暂停" % [target_name, distance, missions.prompt(near_location, district.time_index == 3, occupied == null) if not near_location.is_empty() else "跟随小地图黄色路线前往目标；校门服务台可切换时段"]
	if attention > 0:
		hint_label.text += "\n避开巡逻视线 5 秒后关注逐渐下降；建筑遮挡可以躲藏。"

func _update_route() -> void:
	var route: Array[Vector3] = DistrictMap.find_route(_position(), Data.location(missions.target_id()))
	var parked: Array[Vector3] = []
	for vehicle in vehicles:
		parked.append(vehicle.global_position)
	for map in [small_map, large_map]:
		map.player_position = _position()
		map.target_position = Data.location(missions.target_id())
		map.vehicle_positions = parked
		map.route = route
		map.queue_redraw()

func _toggle_map() -> void:
	map_open = not map_open
	map_panel.visible = map_open
	if map_open:
		menu_text.text = missions.journal() + "\n\n白点：当前位置  黄线：步行/道路参考路线\n蓝点：可驾驶配送车辆\n夜间委托需先在校门服务台按 T 切到夜间。\n\n街区外沿有实体施工边界；远景为功能体块。\n当前版本不代表写实美术最终效果。"
		_update_route()
	_update_mouse()

func _update_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused or map_open else Input.MOUSE_MODE_CAPTURED

func _toast(text: String) -> void:
	if toast_label:
		toast_label.text = text
		toast_time = 8.0
	print("[District] " + text)

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _test_check(condition: bool, description: String) -> bool:
	if not condition:
		push_error("[District] SELF TEST FAIL: " + description)
		get_tree().quit(1)
		return false
	return true

func _run_self_test() -> void:
	# Explicit checks also run in release exports, where assert is disabled.
	paused = true
	var test = Missions.new()
	test.persistence_enabled = false
	test.interact("shop", true, true)
	if not _test_check(test.active_chain == -1, "reputation gate"):
		return
	for chain_index in range(Data.CHAINS.size()):
		for stage in Data.CHAINS[chain_index]["stages"]:
			var first: String = stage["steps"][0]
			if chain_index == 2:
				test.interact(first, false, true)
				if not _test_check(test.active_chain == -1, "night-only start"):
					return
			test.interact(first, true, true)
			if not _test_check(test.active_chain == chain_index, "chain start"):
				return
			test.tick(float(stage["limit"]) + 1, false, 0, true)
			if not _test_check(test.active_chain == -1, "timeout failure"):
				return
			test.interact(first, true, true)
			if bool(stage.get("drive", false)):
				for impact in range(3):
					test.add_collision()
				if not _test_check(test.active_chain == -1, "cargo collision failure"):
					return
				test.interact(first, true, true)
			if chain_index == 2:
				test.tick(0.1, false, 0, false)
				if not _test_check(test.active_chain == -1, "night stage failure"):
					return
				test.interact(first, true, true)
			for stop in stage["steps"]:
				if bool(stage.get("drive", false)) and test.step_index >= 2:
					test.interact(stop, true, true)
					if not _test_check(test.active_chain == chain_index, "requires actual driving tick"):
						return
					test.tick(1.0, true, 4.0, true)
				test.interact(stop, true, true)
			if not _test_check(test.active_chain == -1, "completion after retry"):
				return
			var reward_before: int = test.cash
			test.interact(str(stage["steps"][-1]), true, true)
			if not _test_check(test.cash == reward_before, "reward cannot duplicate"):
				return
			# Returning to an overlapping start can start the next stage; cancel without reward.
			test.fail("self-test reset")
	if not _test_check(test.reputation == 7 and test.cash == 500, "six stage reward totals"):
		return
	if not _test_check(DistrictMap.find_route(Data.SPAWN, Data.location("classroom")).size() >= 3, "route graph"):
		return
	await get_tree().physics_frame
	player.position = vehicles[0].position + Vector3(2.9, 0.1, 0)
	_toggle_vehicle()
	if not _test_check(occupied == vehicles[0] and player.collision_layer == 0, "vehicle entry"):
		return
	occupied.speed = 3
	_toggle_vehicle()
	if not _test_check(occupied != null, "moving exit rejected"):
		return
	occupied.speed = 0
	_toggle_vehicle()
	if not _test_check(occupied == null and player.collision_layer == 4, "safe vehicle exit"):
		return
	attention = 60
	player.position = Vector3(-200, 0.1, -200)
	for tick in range(120):
		_tick_attention(0.1)
	if not _test_check(attention == 0, "attention clears after leaving sight"):
		return
	# Traverse the real front doorway then internal opening using physics, without teleporting through walls.
	player.position = Vector3(-85, 0.1, 26)
	for frame in range(90):
		await get_tree().physics_frame
		player.velocity = Vector3(0, -1, -5)
		player.move_and_slide()
	if not _test_check(player.position.z < 20, "front classroom doorway passable"):
		return
	player.position = Vector3(-85, 0.1, 16)
	for frame in range(100):
		await get_tree().physics_frame
		player.velocity = Vector3(-5, -1, 0)
		player.move_and_slide()
	if not _test_check(player.position.x < -92, "internal classroom doorway passable"):
		return
	print("[District] SELF TEST PASS: six stages, failures/retry, rewards/unlocks, driving gate, entry/exit, attention, real doorway physics")
	get_tree().quit(0)
