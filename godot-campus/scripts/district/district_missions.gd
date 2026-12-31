extends RefCounted

const Data = preload("res://scripts/district/district_data.gd")
var completed: Array = [0, 0, 0]
var cash := 0
var reputation := 0
var active_chain := -1
var step_index := 0
var remaining := 0.0
var serious_collisions := 0
var used_vehicle := false
var last_message := "到南校门服务台领取第一份校园委托。"
var save_error := ""
var persistence_enabled := true
signal message(text: String)

func active_stage() -> Dictionary:
	if active_chain < 0:
		return {}
	return Data.CHAINS[active_chain]["stages"][int(completed[active_chain])]

func target_id() -> String:
	if active_chain < 0:
		for i in range(Data.CHAINS.size()):
			if int(completed[i]) < Data.CHAINS[i]["stages"].size() and reputation >= int(Data.CHAINS[i]["unlock"]):
				return Data.chain_start(i, completed)
		return "gate"
	return str(active_stage()["steps"][step_index])

func prompt(at_location: String, night: bool, on_foot: bool) -> String:
	if not on_foot:
		return "停车后按 F 下车办理交接"
	if active_chain >= 0:
		if at_location == target_id():
			if bool(active_stage().get("drive", false)) and step_index == 2 and not used_vehicle:
				return "需要实际驾驶配送车辆，再回来交货"
			return "E · " + str(active_stage()["verbs"][step_index])
		return "当前目标：" + str(Data.LOCATIONS[target_id()]["name"])
	for i in range(Data.CHAINS.size()):
		var start: String = Data.chain_start(i, completed)
		if start != at_location:
			continue
		var chain: Dictionary = Data.CHAINS[i]
		if reputation < int(chain["unlock"]):
			return "%s · 需要声望 %d" % [chain["name"], chain["unlock"]]
		var stage: Dictionary = chain["stages"][int(completed[i])]
		if bool(stage.get("night", false)) and not night:
			return "夜间委托 · 在服务台切换夜间后再来"
		return "E · 接取 " + str(stage["name"])
	return "暂无委托 · Tab 查看地图与解锁条件"

func interact(at_location: String, night: bool, on_foot: bool) -> void:
	if not on_foot:
		return
	if active_chain < 0:
		for i in range(Data.CHAINS.size()):
			if Data.chain_start(i, completed) != at_location:
				continue
			var chain: Dictionary = Data.CHAINS[i]
			if reputation < int(chain["unlock"]):
				return
			var stage: Dictionary = chain["stages"][int(completed[i])]
			if bool(stage.get("night", false)) and not night:
				return
			active_chain = i
			step_index = 0
			remaining = float(stage["limit"])
			serious_collisions = 0
			used_vehicle = false
			_notify("接取：%s。失败条件：%s" % [stage["name"], stage["fail"]])
			return
		return
	if at_location != target_id():
		return
	var stage: Dictionary = active_stage()
	if bool(stage.get("drive", false)) and step_index == 2 and not used_vehicle:
		_notify("货物需要使用停车场配送车辆运输。")
		return
	step_index += 1
	if step_index < stage["steps"].size():
		_notify("已确认。下一站：" + str(Data.LOCATIONS[target_id()]["name"]))
		return
	cash += int(stage["cash"])
	reputation += int(stage["rep"])
	completed[active_chain] = int(completed[active_chain]) + 1
	active_chain = -1
	step_index = 0
	_notify("完成 %s · +¥%d · 声望 +%d" % [stage["name"], stage["cash"], stage["rep"]])
	save_progress()

func tick(delta: float, is_driving: bool, vehicle_speed: float, night: bool) -> void:
	if active_chain < 0:
		return
	remaining -= delta
	if is_driving and absf(vehicle_speed) > 1.5 and step_index >= 2:
		used_vehicle = true
	if remaining <= 0:
		fail("超过交付时限")
	elif bool(active_stage().get("night", false)) and not night:
		fail("夜间调解需要在夜间完成")

func add_collision() -> void:
	if active_chain < 0:
		return
	serious_collisions += 1
	if bool(active_stage().get("drive", false)) and serious_collisions >= 3:
		fail("货物经受三次严重撞击")

func fail(reason: String) -> void:
	if active_chain < 0:
		return
	active_chain = -1
	step_index = 0
	_notify("委托失败：%s。回到接取地点可重试，不扣除已有奖励。" % reason)

func summary() -> String:
	if active_chain < 0:
		return "暂无进行中的委托\n下一站：" + str(Data.LOCATIONS[target_id()]["name"])
	var stage: Dictionary = active_stage()
	return "%s · %d/%d\n%s\n剩余 %d 秒 · 奖励 ¥%d / 声望 +%d" % [stage["name"], step_index + 1, stage["steps"].size(), stage["verbs"][step_index], ceili(remaining), stage["cash"], stage["rep"]]

func journal() -> String:
	var lines := PackedStringArray()
	for i in range(Data.CHAINS.size()):
		var chain: Dictionary = Data.CHAINS[i]
		lines.append("%s  %d/%d  · 解锁声望 %d" % [chain["name"], completed[i], chain["stages"].size(), chain["unlock"]])
		for stage in chain["stages"]:
			lines.append("  %s · %d秒 · ¥%d · %s" % [stage["name"], stage["limit"], stage["cash"], stage["fail"]])
	return "\n".join(lines)

func _notify(text: String) -> void:
	last_message = text
	message.emit(text)

func save_progress() -> void:
	if not persistence_enabled:
		return
	var file := FileAccess.open(Data.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		save_error = "存档写入失败，当前奖励仅保留在本次会话。"
		message.emit(save_error)
		return
	file.store_string(JSON.stringify({"version": 1, "completed": completed, "cash": cash, "reputation": reputation}))

func load_progress() -> void:
	if not FileAccess.file_exists(Data.SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(Data.SAVE_PATH))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 1:
		return
	var stages = parsed.get("completed", [])
	if not stages is Array or stages.size() != 3:
		return
	var expected_reputation := 0
	for i in range(3):
		completed[i] = clampi(int(stages[i]), 0, Data.CHAINS[i]["stages"].size())
		for j in range(int(completed[i])):
			expected_reputation += int(Data.CHAINS[i]["stages"][j]["rep"])
	cash = maxi(0, int(parsed.get("cash", 0)))
	reputation = expected_reputation
