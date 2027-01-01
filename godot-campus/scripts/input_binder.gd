extends Node
class_name InputBinder

## Dual-Platform Control Persistence & PC Keyboard Remapper (v6.0.0).
## Stores both `pc_keys` and `touch_layout` in `user://languang_controls_v6.json`.

signal bindings_changed

const CONTROLS_PATH := "user://languang_controls_v6.json"

const ACTION_ORDER := [
	{"id": "map", "label": "校园地图", "default": KEY_F2},
	{"id": "journal", "label": "任务手帐", "default": KEY_L},
	{"id": "move_fwd",    "label": "前进 / 油门",       "default": KEY_W},
	{"id": "move_back",   "label": "后退 / 刹车倒车",   "default": KEY_S},
	{"id": "move_left",   "label": "左移 / 左转",       "default": KEY_A},
	{"id": "move_right",  "label": "右移 / 右转",       "default": KEY_D},
	{"id": "jump_drift",  "label": "跳跃 / 车辆手刹漂移", "default": KEY_SPACE},
	{"id": "sprint_nitro","label": "冲刺 / 氮气加速",   "default": KEY_SHIFT},
	{"id": "interact",    "label": "主交互(上下车/买产业)", "default": KEY_E},
	{"id": "menu",        "label": "打开菜单",      "default": KEY_F1},
	{"id": "quick_wheel", "label": "呼出快捷轮盘",      "default": KEY_TAB},
	{"id": "outfit",      "label": "更换服装", "default": KEY_U},
	{"id": "companion",   "label": "召唤/解散同伴",     "default": KEY_N},
	{"id": "mission",     "label": "切换开放世界任务",  "default": KEY_J},
	{"id": "radio",       "label": "切换车载FM电台",    "default": KEY_F5},
	{"id": "horn",        "label": "车载鸣笛",          "default": KEY_Q},
	{"id": "camera_mode", "label": "切换视角 / 车载机位", "default": KEY_V},
	{"id": "lighting",    "label": "切换写实/夕阳/夜光影", "default": KEY_T},
	{"id": "vice_mode",   "label": "切换霓虹夜景", "default": KEY_G},
	{"id": "rain",        "label": "切换晴雨湿地面",    "default": KEY_R},
	{"id": "photo",       "label": "专业拍照模式",      "default": KEY_P},
	{"id": "aerial",      "label": "航拍对照",    "default": KEY_F},
	{"id": "perf_detail", "label": "展开FPS硬件监控",   "default": KEY_F3},
	{"id": "flip_car",    "label": "载具一键回正防卡死", "default": KEY_H},
	{"id": "time_attack", "label": "开启环校计时刷圈",  "default": KEY_M},
]

var key_map: Dictionary = {}
var touch_layout: Dictionary = {}
var driving_pedal_mode: bool = false


func _ready() -> void:
	reset_pc_defaults(false)
	load_all()


func reset_pc_defaults(should_save: bool = true) -> void:
	key_map.clear()
	for entry in ACTION_ORDER:
		var aid: String = str(entry["id"])
		key_map[aid] = int(entry["default"])
	if should_save:
		save_all()
		bindings_changed.emit()


func get_keycode(action_id: String) -> int:
	return int(key_map.get(action_id, KEY_NONE))


func is_action_pressed(action_id: String) -> bool:
	var kc: int = get_keycode(action_id)
	if kc == KEY_NONE:
		return false
	return Input.is_key_pressed(kc)


func match_event_action(event_keycode: int) -> String:
	for aid in key_map.keys():
		if event_keycode != KEY_NONE and int(key_map[aid]) == event_keycode:
			return str(aid)
	return ""


func rebind_key(action_id: String, new_keycode: int) -> String:
	if new_keycode == KEY_ESCAPE or new_keycode == KEY_NONE:
		return ""
	var prev_key: int = get_keycode(action_id)
	var swapped_with: String = ""
	for other_id in key_map.keys():
		if str(other_id) != action_id and int(key_map[other_id]) == new_keycode:
			key_map[other_id] = prev_key
			swapped_with = get_action_label(str(other_id))
			break
	key_map[action_id] = new_keycode
	save_all()
	bindings_changed.emit()
	return swapped_with


func get_action_label(action_id: String) -> String:
	for entry in ACTION_ORDER:
		if str(entry["id"]) == action_id:
			return str(entry["label"])
	return action_id


func get_key_name(keycode: int) -> String:
	if keycode == KEY_NONE:
		return "未绑定"
	return OS.get_keycode_string(keycode)


func set_touch_layout(layout_dict: Dictionary, p_pedal_mode: bool = false) -> void:
	touch_layout = layout_dict.duplicate(true)
	driving_pedal_mode = p_pedal_mode
	save_all()
	bindings_changed.emit()


func load_all() -> void:
	if not FileAccess.file_exists(CONTROLS_PATH):
		return
	var fa := FileAccess.open(CONTROLS_PATH, FileAccess.READ)
	if not fa:
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if not (parsed is Dictionary):
		return
	var root: Dictionary = parsed
	var pc_raw: Variant = root.get("pc_keys", {})
	if pc_raw is Dictionary:
		var pd: Dictionary = pc_raw
		for k in pd.keys():
			if key_map.has(str(k)): key_map[str(k)] = int(pd[k])
		# Never let a newly added default steal an existing player binding.
		for added in ["journal","map"]:
			if pd.has(added): continue
			for key in pd:
				if int(pd[key]) == get_keycode(added): key_map[added] = KEY_NONE
	var touch_raw: Variant = root.get("touch_layout", {})
	if touch_raw is Dictionary:
		touch_layout = (touch_raw as Dictionary).duplicate(true)
	driving_pedal_mode = bool(root.get("driving_pedal_mode", false))


func save_all() -> void:
	var payload := {
		"version": 600,
		"pc_keys": key_map,
		"touch_layout": touch_layout,
		"driving_pedal_mode": driving_pedal_mode,
	}
	var fa := FileAccess.open(CONTROLS_PATH, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(payload, "\t"))
