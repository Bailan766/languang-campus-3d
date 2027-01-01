extends CanvasLayer
class_name GtaMenuOverlay

## 校园手帐。游戏持有进度；页内控件只订阅当前这一页的快照。
signal close_requested
signal gps_waypoint_set(world_pos: Vector3)
signal spawn_vehicle_requested(spec_idx: int)
signal repaint_vehicle_requested(paint_idx: int)
signal select_hero_requested(hero_idx: int)
signal toggle_companion_requested
signal toggle_quality_requested(qual_idx: int)
signal toggle_lighting_requested(light_idx: int)
signal toggle_vice_mode_requested
signal cheat_action_requested(cheat_id: String)
signal settings_changed(key: String, value: float)
signal open_touch_editor_requested
signal compat_mode_toggled(enabled: bool)
signal fps_cap_changed(cap_idx: int)
signal pedal_mode_toggled(enabled: bool)
signal journal_action(action: String, index: int)

const INK := Color("15283f")
const PAPER := Color("f8f6ef")
const MINT := Color("48c6b1")
const HONEY := Color("f7c469")
const TEAL := Color("116659")
const SLATE := Color("475c6d")
const LINE := Color("c7d3d1")
const PALE := Color("def2ec")
const PAGES := ["校园地图", "校园车库", "穿搭与同伴", "校园经营", "光影与玩法", "画面与性能", "操作与按键", "声音与触控", "任务手帐"]
const MISSIONS := [
	["自由漫游", "跟随地图上自己标记的目的地。"],
	["环校计时", "按顺序通过 8 个检查点，用时越短越好。"],
	["三分挑战", "在南侧篮球场投篮，看看 60 秒能进几球。"],
	["地标巡礼", "走近每一处校园地标，补齐你的地图。"],
	["漂移练习", "驾驶时拉手刹过弯，累计 800 分。"],
	["校园配送", "沿着路标将物资送到 4 个站点。"],
	["巡逻演习", "避开巡逻车，坚持 25 秒。"],
	["寻找校徽", "收集校园里藏着的 20 枚金色校徽。"],
	["放学路上", "从主楼出发，依次走过篮球场、林荫道和东南校门。"],
]
# 这些快捷键在主场景里优先于 InputBinder 处理。
const RESERVED_KEYS := [KEY_NONE, KEY_ESCAPE, KEY_I, KEY_F4, KEY_B, KEY_BACKSPACE, KEY_K,
	KEY_F6, KEY_F7, KEY_F8, KEY_C, KEY_Z, KEY_O, KEY_COMMA, KEY_PERIOD, KEY_F11, KEY_F12,
	KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_LEFT, KEY_RIGHT, KEY_CTRL, KEY_META, KEY_ALT]
const KEY_LABELS := {
	"menu": "打开手帐", "outfit": "切换穿搭", "vice_mode": "切换霓虹氛围", "aerial": "航拍对照",
	"mission": "切换任务", "interact": "交互 / 上下车", "flip_car": "扶正车辆", "quick_wheel": "快捷菜单",
	"photo": "拍照模式", "rain": "切换晴雨", "lighting": "切换光影", "perf_detail": "性能面板",
}

var menu_open := false
var panel: PanelContainer
var tab_bar: VBoxContainer
var content_vbox: VBoxContainer
var scroll: ScrollContainer
var current_tab := 0
var blocks_data: Dictionary = {}
var origin_px := Vector2(781.5, 655.0)
var m_per_px := 0.3208364643913673
var map_ctrl: InteractiveCampusMap
var stats_lbl: Label
var settings_values := {"motion_scale": 1.0, "ui_scale": 1.0, "master_volume": 1.0, "music_volume": 1.0, "sfx_volume": 1.0}
var binder_ref: InputBinder
var vice_ref: ViceCitySystem
var perf_ref: PerfMonitor
var pedal_mode_enabled := false
var rebinding_action_id := ""

var _shade: ColorRect
var _title: Label
var _discoveries: Label
var _progress: ProgressBar
var _footer: Label
var _back: Button
var _save: Button
var _home: Button
var _exit: Button
var _pending := ""
var _previous_focus: Control
var _journal: Dictionary = {}
var _rpg: GtaRpgSystem
var _player_pos := Vector3.ZERO
var _vehicles: Array = []
var _refreshers: Array[Callable] = []
var _key_buttons: Dictionary = {}
var _place_list: VBoxContainer
var _place_rows: Array[Dictionary] = []
var _setting_sliders: Dictionary = {}
var _setting_labels: Dictionary = {}


class InteractiveCampusMap extends Control:
	signal clicked_world(wpos: Vector3)
	signal picked_place(index: int)
	var rects: Array[Rect2] = []
	var player_pos := Vector3.ZERO
	var has_gps := false
	var gps_pos := Vector3.ZERO
	var veh_pts: Array = []
	var places: Array = []
	var boundary := PackedVector2Array()
	var _cursor := Vector2.ZERO
	var _press := Vector2.ZERO
	var _tracking := false
	var _keyboard := false
	var _extent := Vector2(270, 176)

	func setup_blocks(blocks: Dictionary, orig: Vector2, mpp: float) -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		clip_contents = true
		focus_exited.connect(func() -> void:
			_keyboard = false
			queue_redraw()
		)
		focus_entered.connect(queue_redraw)
		for b in blocks.values():
			if str(b.get("group", "")) == "X":
				continue
			var rc: Array = b["rect"]
			var start := (Vector2(float(rc[0]), float(rc[2])) - orig) * mpp
			var end := (Vector2(float(rc[1]), float(rc[3])) - orig) * mpp
			rects.append(Rect2(start, end - start).abs())

	func _scale_factor() -> float:
		return minf(size.x / _extent.x, size.y / _extent.y) * 0.5

	func _screen(pos: Vector3) -> Vector2:
		return size * 0.5 + Vector2(pos.x, pos.z) * _scale_factor()

	func update_bounds() -> void:
		_extent = Vector2(270, 176)
		for pos in [player_pos, gps_pos if has_gps else player_pos]:
			_extent.x = maxf(_extent.x, absf(pos.x) + 20)
			_extent.y = maxf(_extent.y, absf(pos.z) + 20)
		queue_redraw()

	func _pin(point: Vector2) -> void:
		for i in range(places.size()):
			if point.distance_to(_screen(places[i]["pos"])) <= 19.0:
				picked_place.emit(i)
				return
		var wp := (point - size * 0.5) / _scale_factor()
		wp = wp.clamp(-_extent, _extent)
		clicked_world.emit(Vector3(wp.x, 0.0, wp.y))

	func _gui_input(event: InputEvent) -> void:
		# Godot sends emulated mouse events for touch. Commit only a tap, not a drag.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			_keyboard = false
			if event.pressed:
				_tracking = true
				_press = event.position
			elif _tracking and not event.canceled and _press.distance_to(event.position) < 12.0:
				_tracking = false
				_pin(event.position)
				return
			queue_redraw()
		elif event is InputEventMouseMotion and _tracking and event.position.distance_to(_press) >= 12.0:
			_tracking = false
		elif event is InputEventKey and event.pressed:
			var move := Vector2.ZERO
			match event.keycode:
				KEY_LEFT: move.x = -1
				KEY_RIGHT: move.x = 1
				KEY_UP: move.y = -1
				KEY_DOWN: move.y = 1
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					if not event.echo and _keyboard:
						accept_event()
						_pin(_cursor)
						return
				_: return
			if not _keyboard:
				_cursor = _screen(gps_pos if has_gps else player_pos)
				_keyboard = true
			_cursor = (_cursor + move * (4 if event.shift_pressed else 16)).clamp(Vector2.ONE * 8, size - Vector2.ONE * 8)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var sc := _scale_factor()
		var center := size * 0.5
		var font := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color("e0ede7"))
		for x in range(-10, 11):
			var off := x * sc * 50.0
			draw_line(Vector2(center.x + off, 0), Vector2(center.x + off, size.y), Color("c7ded6"))
			draw_line(Vector2(0, center.y + off), Vector2(size.x, center.y + off), Color("c7ded6"))
		if boundary.size() > 2:
			var points := PackedVector2Array()
			for vertex in boundary:
				points.append(center + vertex * sc)
			points.append(points[0])
			draw_polyline(points, TEAL, 2, true)
		for r in rects:
			var box := Rect2(center + r.position * sc, r.size * sc)
			draw_rect(box, Color("b2c6c6"))
			draw_rect(box, Color("859fa1"), false, 1.0)
		for v in veh_pts:
			var at := _screen(v["pos"])
			draw_rect(Rect2(at - Vector2(6, 4), Vector2(12, 8)), INK)
		var pp := _screen(player_pos)
		var gp := _screen(gps_pos)
		if has_gps and pp.distance_to(gp) > 2:
			draw_dashed_line(pp, gp, TEAL, 3.0, 10.0)
		for i in range(places.size()):
			var pos := _screen(places[i]["pos"])
			var found := bool(places[i].get("found", false))
			draw_circle(pos, 17, TEAL if found else SLATE, true, -1.0, true)
			draw_circle(pos, 15, TEAL if found else PAPER, true, -1.0, true)
			draw_string(font, pos + Vector2(-17, 7), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 34, 19, PAPER if found else INK)
		if has_gps:
			draw_arc(gp, 22, 0, TAU, 40, INK, 7, true)
			draw_arc(gp, 22, 0, TAU, 40, HONEY, 4, true)
		# Moving the label, rather than the point, keeps the map accurate near landmarks.
		draw_circle(pp, 11, INK, true, -1.0, true)
		draw_circle(pp, 8, MINT, true, -1.0, true)
		var anchor := Vector2(clampf(pp.x - 21, 5, size.x - 47), pp.y - 46 if pp.y >= 50 else pp.y + 16)
		draw_rect(Rect2(anchor, Vector2(42, 28)), INK)
		draw_string(font, anchor + Vector2(0, 21), "我", HORIZONTAL_ALIGNMENT_CENTER, 42, 19, PAPER)
		draw_string(font, Vector2(20, 33), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
		draw_line(Vector2(30, 40), Vector2(30, 66), INK, 3)
		draw_polyline(PackedVector2Array([Vector2(22, 50), Vector2(30, 40), Vector2(38, 50)]), INK, 3, true)
		draw_line(Vector2(20, size.y - 18), Vector2(20 + 50 * sc, size.y - 18), INK, 3)
		draw_string(font, Vector2(20, size.y - 27), "50 米", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
		if has_focus():
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), TEAL, false, 4)
		if _keyboard:
			draw_line(_cursor - Vector2(14, 0), _cursor + Vector2(14, 0), INK, 3)
			draw_line(_cursor - Vector2(0, 14), _cursor + Vector2(0, 14), INK, 3)


func _box(fill: Color, radius: int, pad: int = 0, edge: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.border_color = edge
	sb.set_border_width_all(width)
	return sb


func _v(parent: Control, gap: int = 12) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _h(parent: Control, gap: int = 12) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	content_vbox.add_child(grid)
	return grid


func _card(parent: Control, fill: Color = Color.WHITE, pad: int = 18) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(fill, 14, pad))
	parent.add_child(card)
	return card


func _text(parent: Control, caption: String, px: int = 23, color: Color = INK, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, handler: Callable, height: int = 60, fill: Color = Color.WHITE) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = height
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_ALL
	if fill != Color.WHITE:
		button.add_theme_stylebox_override("normal", _box(fill, 11, 10))
	if parent is GridContainer:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func _rule(parent: Control, color: Color = LINE) -> void:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _scroll_area(parent: Control) -> ScrollContainer:
	var area := ScrollContainer.new()
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.follow_focus = true
	area.scroll_deadzone = 12
	area.get_v_scroll_bar().custom_minimum_size.x = 18
	parent.add_child(area)
	return area


func _theme() -> Theme:
	var th := Theme.new()
	th.default_font = preload("res://fonts/CampusUI.otf")
	th.default_font_size = 23
	th.set_stylebox("normal", "Button", _box(Color.WHITE, 11, 10, LINE, 2))
	th.set_stylebox("hover", "Button", _box(PALE, 11, 10, TEAL, 2))
	th.set_stylebox("pressed", "Button", _box(MINT, 11, 10, INK, 2))
	th.set_stylebox("disabled", "Button", _box(Color("e3e7e5"), 11, 10))
	th.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, 11, 0, TEAL, 4))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(state, "Button", INK)
	th.set_color("font_disabled_color", "Button", SLATE)
	th.set_stylebox("scroll", "VScrollBar", _box(Color("e2e8e5"), 8, 7))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(state, "VScrollBar", _box(SLATE if state == "grabber" else TEAL, 8, 7))
	th.set_stylebox("slider", "HSlider", _box(LINE, 6, 6))
	th.set_stylebox("grabber_area", "HSlider", _box(TEAL, 6, 6))
	th.set_stylebox("grabber_area_highlight", "HSlider", _box(INK, 6, 6))
	th.set_stylebox("focus", "HSlider", _box(Color.TRANSPARENT, 8, 0, TEAL, 3))
	return th


func setup_menu(p_blocks: Dictionary, p_orig: Vector2, p_mpp: float, p_binder: InputBinder = null, p_vice: ViceCitySystem = null, p_perf: PerfMonitor = null) -> void:
	layer = 30
	blocks_data = p_blocks
	origin_px = p_orig
	m_per_px = p_mpp
	binder_ref = p_binder
	vice_ref = p_vice
	perf_ref = p_perf
	_shade = ColorRect.new()
	_shade.color = Color("0c1e36bc")
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	add_child(_shade)
	panel = PanelContainer.new()
	panel.theme = _theme()
	var cover := _box(INK, 26)
	cover.shadow_color = Color("07182e66")
	cover.shadow_size = 28
	cover.shadow_offset = Vector2(0, 12)
	panel.add_theme_stylebox_override("panel", cover)
	_shade.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	# canvas_items + expand guarantees at least the 1920 × 1080 design canvas.
	panel.offset_left = -874
	panel.offset_right = 874
	panel.offset_top = -480
	panel.offset_bottom = 480
	var spread := _h(panel, 0)
	var spine := _card(spread, INK, 26)
	spine.custom_minimum_size.x = 314
	var left := _v(spine, 12)
	_text(left, "蓝光中学   /   拾光", 21, MINT)
	_text(left, "校园手帐", 40, PAPER)
	_rule(left, Color("41566d"))
	tab_bar = _v(left, 8)
	tab_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in range(PAGES.size()):
		var tab := _button(tab_bar, "  %02d     %s" % [i + 1, PAGES[i]], _switch_tab.bind(i), 66)
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_font_size_override("font_size", 25)
		tab.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, 11, 0, HONEY, 4))
	_discoveries = _text(left, "校园足迹", 22, PAPER)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 10
	_progress.show_percentage = false
	_progress.add_theme_stylebox_override("background", _box(Color("40566e"), 5))
	_progress.add_theme_stylebox_override("fill", _box(MINT, 5))
	left.add_child(_progress)
	var page := _card(spread, PAPER, 32)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := _v(page, 18)
	var head := _h(right)
	_title = _text(head, "", 36)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "  操作帮助  ", _switch_tab.bind(6))
	_back = _button(head, "  返回校园   Esc  ", set_open.bind(false), 60, MINT)
	_rule(right)
	scroll = _scroll_area(right)
	content_vbox = _v(scroll, 16)
	_rule(right)
	var foot := _h(right)
	_footer = _text(foot, "", 21, SLATE, true)
	_save = _button(foot, "  手动保存  ", _save_pressed, 58, HONEY)
	_home = _button(foot, "  回到广场  ", _confirm.bind("home"), 58)
	_exit = _button(foot, "  返回启动画面  ", _confirm.bind("title"), 58)


func toggle_open() -> bool:
	set_open(not menu_open)
	return menu_open


func set_open(open: bool) -> void:
	if open == menu_open:
		return
	menu_open = open
	if open:
		_previous_focus = get_viewport().gui_get_focus_owner()
		_shade.show()
		_switch_tab(current_tab)
	else:
		_shade.hide()
		_discard_page()
		if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
			_previous_focus.grab_focus()
		_previous_focus = null
		close_requested.emit()


func _discard_page() -> void:
	rebinding_action_id = ""
	_refreshers.clear()
	_key_buttons.clear()
	_setting_labels.clear()
	_setting_sliders.clear()
	_place_rows.clear()
	_place_list = null
	map_ctrl = null
	stats_lbl = null
	for child in content_vbox.get_children():
		content_vbox.remove_child(child)
		child.queue_free()


func _switch_tab(idx: int) -> void:
	var from_title := bool(_journal.get("from_title", false))
	if from_title and idx not in [5, 6, 7]:
		return
	current_tab = clampi(idx, 0, PAGES.size() - 1)
	if not menu_open:
		return
	_back.text = "  返回封面   Esc  " if from_title else "  返回校园   Esc  "
	_home.visible = not from_title
	_save.visible = not from_title
	_exit.visible = not from_title
	_discard_page()
	_reset_footer()
	_title.text = PAGES[current_tab]
	for i in range(tab_bar.get_child_count()):
		var tab := tab_bar.get_child(i) as Button
		var active := i == current_tab
		tab.visible = not from_title or i in [5, 6, 7]
		tab.add_theme_stylebox_override("normal", _box(MINT if active else INK, 11, 10))
		tab.add_theme_color_override("font_color", INK if active else PAPER)
		tab.add_theme_color_override("font_focus_color", INK if active else PAPER)
		if active:
			tab.grab_focus()
	scroll.scroll_vertical = 0
	match current_tab:
		0: _build_map()
		1: _build_garage()
		2: _build_outfits()
		3: _build_activities()
		4: _build_lighting()
		5: _build_performance()
		6: _build_controls()
		7: _build_settings()
		8: _build_missions()
	_refresh_page()


func set_journal(data: Dictionary) -> void:
	var previous := str(_journal.get("save_status", ""))
	_journal.merge(data, true)
	if menu_open:
		if previous != str(_journal.get("save_status", "")) and _pending.is_empty() and rebinding_action_id.is_empty():
			_reset_footer()
		_refresh_page()


func update_stats_text(rpg: GtaRpgSystem, p_pos: Vector3, veh_pts: Array) -> void:
	_rpg = rpg
	_player_pos = p_pos
	_vehicles = veh_pts
	if menu_open:
		_refresh_page()


func _refresh_page() -> void:
	var found := int(_journal.get("discoveries", 0))
	var total := int(_journal.get("total", 0))
	_discoveries.text = "校园足迹     %d / %d" % [found, total]
	_progress.max_value = maxi(1, total)
	_progress.value = found
	if map_ctrl:
		_refresh_map()
	for refresh in _refreshers:
		refresh.call()


func _reset_footer() -> void:
	_pending = ""
	_save.text = "  手动保存  "
	_home.text = "  回到广场  "
	_exit.text = "  返回启动画面  "
	if bool(_journal.get("from_title", false)):
		_save.hide()
		_footer.text = "设置    /    Tab 切换焦点，回车确认，Esc 返回封面。"
		return
	_footer.text = str(_journal.get("save_status", ""))
	if _footer.text.is_empty():
		_footer.text = "数字 1–9 翻页    /    Tab 切换焦点    /    回车确认"


func _save_pressed() -> void:
	if not rebinding_action_id.is_empty():
		_cancel_rebind()
	elif not _pending.is_empty():
		_reset_footer()
	else:
		journal_action.emit("save", -1)
		_reset_footer()


func _confirm(action: String) -> void:
	if not rebinding_action_id.is_empty():
		_cancel_rebind()
	if _pending == action:
		_reset_footer()
		journal_action.emit(action, -1)
		return
	_reset_footer()
	_pending = action
	_save.text = "  取消  "
	if action == "title":
		_footer.text = "要保存进度并返回启动画面吗？"
		_exit.text = "  确认离开  "
	else:
		_footer.text = "要离开当前位置，回到主楼广场吗？"
		_home.text = "  确认返回  "


func _build_map() -> void:
	var top := _h(content_vbox)
	var status := _text(top, "", 23, TEAL, true)
	var clear := _button(top, "  清除标记  ", _clear_navigation, 54)
	_button(top, "  查看任务  ", _switch_tab.bind(8), 54, HONEY)
	_refreshers.append(func() -> void:
		var gps := bool(_journal.get("gps", false))
		clear.disabled = not gps
		if int(_journal.get("mission", 0)) != 0:
			status.text = "任务中    /    点击地图或选择地标导航会结束本轮任务。"
		elif gps:
			var delta := map_ctrl.gps_pos - _player_pos
			status.text = "我的标记    直线距离 %d 米" % roundi(Vector2(delta.x, delta.z).length())
		else:
			status.text = "点击地图标记目的地，或在右侧选择地标。首次到访后可传送。"
	)
	var body := _h(content_vbox, 20)
	map_ctrl = InteractiveCampusMap.new()
	map_ctrl.setup_blocks(blocks_data, origin_px, m_per_px)
	map_ctrl.custom_minimum_size.y = 516
	map_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_ctrl.clicked_world.connect(_pin_map)
	map_ctrl.picked_place.connect(_place_action.bind("navigate"))
	body.add_child(map_ctrl)
	var directory := _v(body, 10)
	directory.custom_minimum_size.x = 500
	directory.size_flags_horizontal = Control.SIZE_FILL
	_text(directory, "地标索引     /     按编号查找", 22, TEAL)
	var area := _scroll_area(directory)
	_place_list = _v(area, 9)
	_text(content_vbox, "圆点是你    /    方块是车辆    /    黄圈是标记    /    地图聚焦后，方向键移动十字，回车标记", 20, SLATE, true)
	stats_lbl = _text(content_vbox, "", 22, INK, true)


func _refresh_map() -> void:
	map_ctrl.player_pos = _player_pos
	map_ctrl.veh_pts = _vehicles
	map_ctrl.has_gps = bool(_journal.get("gps", false))
	map_ctrl.gps_pos = _journal.get("waypoint", Vector3.ZERO)
	map_ctrl.places = _journal.get("places", [])
	map_ctrl.boundary = _journal.get("bounds", PackedVector2Array())
	map_ctrl.update_bounds()
	# Keep the list and its scroll position stable when a waypoint or save status changes.
	while _place_rows.size() < map_ctrl.places.size():
		var i := _place_rows.size()
		var row := _h(_place_list, 9)
		var label := _text(row, "", 21, INK, true)
		var nav := _button(row, "导航", _place_action.bind(i, "navigate"), 58)
		var travel := _button(row, "传送", _place_action.bind(i, "travel"), 58)
		nav.custom_minimum_size.x = 82
		travel.custom_minimum_size.x = 94
		_place_rows.append({"row": row, "label": label, "nav": nav, "travel": travel})
	for i in range(_place_rows.size()):
		var widgets := _place_rows[i]
		widgets.row.visible = i < map_ctrl.places.size()
		if not widgets.row.visible:
			continue
		var place: Dictionary = map_ctrl.places[i]
		var place_name := str(place["name"]).trim_prefix("%d." % (i + 1)).strip_edges()
		var pos: Vector3 = place["pos"]
		var found := bool(place.get("found", false))
		var d := map_ctrl.gps_pos - pos
		var marked := map_ctrl.has_gps and Vector2(d.x, d.z).length() < 1.0
		widgets.label.text = "%02d  %s" % [i + 1, place_name]
		widgets.label.add_theme_color_override("font_color", TEAL if marked else INK)
		widgets.nav.text = "已标" if marked else "导航"
		widgets.travel.disabled = not found
		widgets.travel.text = "传送" if found else "未到访"
	if _rpg:
		var jade := vice_ref.collected_jade.size() if vice_ref else 0
		var owned := vice_ref.get_owned_property_count() if vice_ref else 0
		stats_lbl.text = "余额 %d 元      声望 %d      校徽 %d / 20      绿玉 %d / 15      经营 %d / 4      最佳漂移 %d 分" % [
			_rpg.cash, _rpg.respect, _rpg.collected_crests.size(), jade, owned, _rpg.best_drift_pts]


func _pin_map(wp: Vector3) -> void:
	set_journal({"gps": true, "waypoint": wp})
	gps_waypoint_set.emit(wp)


func _clear_navigation() -> void:
	set_journal({"gps": false})
	journal_action.emit("clear_gps", -1)


func _place_action(index: int, action: String) -> void:
	var places: Array = _journal.get("places", [])
	if index < 0 or index >= places.size():
		return
	if action == "travel" and not bool(places[index].get("found", false)):
		return
	journal_action.emit(action, index)


func _build_missions() -> void:
	var overview := _h(_card(content_vbox, PALE))
	var summary := _text(overview, "", 24, TEAL, true)
	_button(overview, "  查看地图  ", _switch_tab.bind(0), 56)
	_refreshers.append(func() -> void:
		var active := int(_journal.get("mission", 0))
		var details := str(_journal.get("summary", ""))
		summary.text = details if active != 0 and not details.is_empty() else "自由漫游    /    选择一项任务，随时可以回到这里取消。"
	)
	if _journal.has("exploration"):
		_build_exploration(_journal.exploration)
	_text(content_vbox, "切换或取消任务会结束本轮挑战。已经到访的地标和收集的校徽会保留。", 22, SLATE, true)
	# Put the walking route first without changing IDs used by the game or saves.
	for id in [8, 1, 2, 3, 4, 5, 6, 7]:
		_add_mission(id)


func _build_exploration(exploration) -> void:
	var stack := _v(_card(content_vbox), 12)
	var head := _h(stack, 20)
	_text(head, "课后探索   %d / %d" % [exploration.stamps.size(), exploration.STOPS.size()], 26, TEAL)
	var busy := int(_journal.get("mission", 0)) != 0
	var unlocked: bool = exploration.complete()
	var hint := "任选一站导航，步行到达后互动。集齐五枚星章，解锁快速回访。"
	if unlocked: hint = "星章已集齐，步行时可快速回访，随时挑战新纪录。"
	if busy: hint = "请先完成或取消当前任务，再开始课后探索。"
	_text(head, hint, 21, SLATE, true)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 10)
	stack.add_child(row)
	for i in exploration.STOPS.size():
		var stop: Dictionary = exploration.STOPS[i]
		var found: bool = exploration.stamps.has(stop.id)
		var point: Vector3 = exploration.points[i]
		var distance := roundi(_player_pos.distance_to(point))
		var title := ("★ " if found else "☆ ") + str(stop.title)
		var action := "快速回访" if unlocked else "导航   %d 米" % distance
		var fill := PALE if found else PAPER
		var choose := journal_action.emit.bind("explore", i)
		var button := _button(row, title + "\n" + action, choose, 90, HONEY if unlocked else fill)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.x = 230
		button.tooltip_text = stop.note if found else stop.action
		button.disabled = busy
	if exploration.best_seconds > 0:
		_text(stack, "折返跑个人最佳   %.2f 秒" % exploration.best_seconds, 21, TEAL)


func _add_mission(index: int) -> void:
	var entry: Array = MISSIONS[index]
	var row := _h(_card(content_vbox, Color.WHITE, 12), 18)
	var number := _text(row, "  %02d" % index, 22, TEAL)
	var name_label := _text(row, str(entry[0]), 25)
	name_label.custom_minimum_size.x = 160
	var desc := _text(row, str(entry[1]), 22, SLATE, true)
	var start := _button(row, "", _select_mission.bind(index), 56)
	start.custom_minimum_size.x = 172
	_refreshers.append(func() -> void:
		var active := int(_journal.get("mission", 0)) == index
		number.text = "进行中" if active else "  %02d" % index
		start.text = "取消任务" if active else "开始任务"
		start.add_theme_stylebox_override("normal", _box(HONEY if active else PALE, 11, 10))
		if index == 8 and not active and bool(_journal.get("walk_done", false)):
			start.text = "再走一次"
			desc.text = "已走完    /    篮球场、林荫道、东南校门。"
		elif index == 8:
			desc.text = str(entry[1])
		elif index == 3:
			desc.text = "已到访 %d / %d 处，沿路标寻找剩下的地标。" % [int(_journal.get("discoveries", 0)), int(_journal.get("total", 0))]
		elif index == 7 and _rpg:
			desc.text = "已收集 %d / 20 枚，集齐后解锁无限氮气。" % _rpg.collected_crests.size()
	)


func _select_mission(index: int) -> void:
	var active := int(_journal.get("mission", 0))
	journal_action.emit("mission", 0 if index == active else index)


func _build_garage() -> void:
	_text(content_vbox, "选一辆车停到身边", 28)
	_text(content_vbox, "靠近车辆后交互即可上车。下方速度为车辆设定的最高时速。", 22, SLATE, true)
	var names := ["蓝光跑车", "复古跑车", "校园观光车", "校园中巴", "薄荷白电动车", "公路自行车", "流线跑车", "经典跑车"]
	var grid := _grid(2)
	for i in range(VehicleSystem.VEHICLE_SPECS.size()):
		var spec: Dictionary = VehicleSystem.VEHICLE_SPECS[i]
		var model := str(names[i]) if i < names.size() else str(spec["name"])
		var caption := "%02d    %s      /      %d 公里每小时" % [i + 1, model, roundi(float(spec["max_spd"]) * 3.6)]
		_button(grid, caption, _apply_choice.bind("vehicle", i), 74)
	_rule(content_vbox)
	_text(content_vbox, "车身配色", 28)
	_text(content_vbox, "上车后可以给当前车辆改色，步行时将为车队的第一辆车改色。", 22, SLATE, true)
	var paints := _grid(4)
	var colors := ["蔷薇粉", "湖水青", "枫叶红", "紫罗兰", "香槟金", "日落橙", "宝石蓝", "珍珠白"]
	for i in range(ViceCitySystem.VICE_PAINTS.size()):
		var paint: Dictionary = ViceCitySystem.VICE_PAINTS[i]
		var paint_name := str(colors[i]) if i < colors.size() else str(paint["name"])
		var button := _button(paints, paint_name, _repaint.bind(i, paint_name), 64)
		var swatch := Panel.new()
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_theme_stylebox_override("panel", _box(paint["col"], 16, 0, SLATE, 1))
		swatch.position = Vector2(20, 16)
		swatch.size = Vector2(32, 32)
		button.add_child(swatch)


func _repaint(index: int, paint_name: String) -> void:
	repaint_vehicle_requested.emit(index)
	_reset_footer()
	_footer.text = "选择的车身配色：" + paint_name


func _build_outfits() -> void:
	_text(content_vbox, "今天穿什么？", 28)
	_text(content_vbox, "选择穿搭后回到校园，同时解除当前警报。", 22, SLATE, true)
	var outfits := ["冬季校服 · 女款", "水手领制服", "冬季运动服 · 男款", "夏日印花衬衫", "校园便装"]
	var grid := _grid(2)
	for i in range(CharacterVisual.HERO_NAMES.size()):
		var caption := str(outfits[i]) if i < outfits.size() else str(CharacterVisual.HERO_NAMES[i])
		_selection(grid, caption, "hero", i)
	_rule(content_vbox)
	_text(content_vbox, "结伴漫游", 28)
	_text(content_vbox, "叫上同伴一起走走。开车时，同伴会和你一起上车。", 22, SLATE, true)
	var companion := _button(content_vbox, "", _apply_choice.bind("companion", -1), 72, PALE)
	_refreshers.append(func() -> void:
		companion.text = "同伴在身边    /    独自漫游" if bool(_journal.get("companion", false)) else "邀请同伴同行"
	)


func _selection(parent: Control, caption: String, key: String, index: int) -> void:
	var button := _button(parent, caption, _apply_choice.bind(key, index), 72)
	_refreshers.append(func() -> void:
		var selected := int(_journal.get(key, -1))
		if key == "fps" and perf_ref:
			selected = perf_ref.fps_cap_mode
		button.text = "当前    /    " + caption if index == selected else caption
		button.add_theme_stylebox_override("normal", _box(MINT if index == selected else Color.WHITE, 11, 10, LINE, 2))
	)


func _apply_choice(key: String, index: int) -> void:
	match key:
		"vehicle": spawn_vehicle_requested.emit(index)
		"hero": select_hero_requested.emit(index)
		"companion": toggle_companion_requested.emit()
		"lighting": toggle_lighting_requested.emit(index)
		"quality": toggle_quality_requested.emit(index)
		"atmosphere": toggle_vice_mode_requested.emit()
		"fps":
			fps_cap_changed.emit(index)
			_refresh_page()
			return
	set_open(false)


func _build_activities() -> void:
	_text(content_vbox, "经营记录", 28)
	_text(content_vbox, "到门口的标记处交互即可购入。经营后按分钟产生收益，记得回来领取。", 22, SLATE, true)
	if vice_ref:
		for property in vice_ref.properties:
			var row := _h(_card(content_vbox, Color.WHITE, 16))
			_text(row, str(property["name"]), 24, INK, true)
			_text(row, "每分钟 %d 元      " % int(property["income"]), 22, SLATE)
			var owned := bool(property["owned"])
			var details := "待领取 %d 元" % int(property["stored_cash"]) if owned else "购入价 %d 元" % int(property["price"])
			var amount := _text(row, details, 23, TEAL if owned else INK)
			amount.custom_minimum_size.x = 235
	_rule(content_vbox)
	_text(content_vbox, "课余去处", 28)
	_text(content_vbox, "校门旁的车库可以修车、改色并解除警报。路上还藏着 6 座飞跃台、15 尊绿玉雕像。到 4 座电话亭旁交互，可以接到限时跑腿任务。", 23, SLATE, true)
	var neon := vice_ref != null and vice_ref.vice_mode_enabled
	_button(content_vbox, "关闭霓虹氛围，恢复日常校园" if neon else "开启霓虹氛围", _apply_choice.bind("atmosphere", -1), 64, PALE)


func _build_lighting() -> void:
	_text(content_vbox, "校园光影", 28)
	var lights := ["晴空", "阴天", "金色落日", "晚自习", "霓虹夕阳", "霓虹夜色"]
	var grid := _grid(3)
	for i in range(lights.size()):
		_selection(grid, lights[i], "lighting", i)
	_rule(content_vbox)
	_text(content_vbox, "自由玩法", 28)
	_text(content_vbox, "这些选项会直接影响当前游戏。带有开关的选项可以再次点击关闭。", 22, SLATE, true)
	var actions := _grid(2)
	for item in [["补满体力和生命，获得 1000 元", "hesoyam"], ["补满生命、体力和护甲", "aspirine"],
		["解除警报", "leavemealone"], ["叫来一辆跑车", "panzer"], ["无限氮气", "inf_nitro"],
		["跳跃增强", "super_jump"], ["切换漂移倍率    1 / 1.65 倍", "seaways"],
		["时间加速    1.28 倍", "onspeed"], ["燃放烟花", "bigbang"], ["昼夜流转", "clock_flow"]]:
		_add_play_option(actions, item[0], item[1])


func _add_play_option(parent: Control, caption: String, id: String) -> void:
	var button := _button(parent, caption, func() -> void:
		cheat_action_requested.emit(id)
		_reset_footer()
		_footer.text = "已选择：" + caption
		_refresh_page()
	)
	_refreshers.append(func() -> void:
		var enabled := false
		match id:
			"inf_nitro": enabled = _rpg != null and _rpg.inf_nitro_cheat
			"super_jump": enabled = _rpg != null and _rpg.super_jump_cheat
			"clock_flow": enabled = _rpg != null and _rpg.clock_flowing
			"onspeed": enabled = Engine.time_scale > 1.1
			_: return
		button.text = caption + ("    /    已开启" if enabled else "    /    已关闭")
	)


func _build_performance() -> void:
	if perf_ref:
		_text(_card(content_vbox, PALE), "设备    /    %s    %s" % [perf_ref.soc_label, perf_ref.adapter_raw], 22, TEAL, true)
	_text(content_vbox, "画面预设", 28)
	var presets := ["均衡    /    兼顾清晰度和流畅度", "精细    /    优先保留画面细节", "流畅    /    减轻渲染负担"]
	for i in range(presets.size()):
		_selection(content_vbox, presets[i], "quality", i)
	_text(content_vbox, "帧率上限", 28)
	var caps := _grid(3)
	var choices := ["30 帧 / 秒", "60 帧 / 秒", "120 帧 / 秒"]
	for i in range(choices.size()):
		_selection(caps, choices[i], "fps", i)
	_text(content_vbox, "实际帧率取决于设备和场景。如遇卡顿或发热，可以降低上限或开启兼容模式。", 22, SLATE, true)
	_toggle(content_vbox, "兼容模式    /    简化渲染", perf_ref != null and perf_ref.compat_fast_mode, _set_compat)


func _toggle(parent: Control, caption: String, enabled: bool, handler: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = 64
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.toggle_mode = true
	button.set_pressed_no_signal(enabled)
	button.text = caption + ("    /    已开启" if enabled else "    /    已关闭")
	button.toggled.connect(func(on: bool) -> void:
		button.text = caption + ("    /    已开启" if on else "    /    已关闭")
		handler.call(on)
	)
	parent.add_child(button)


func _set_compat(enabled: bool) -> void:
	compat_mode_toggled.emit(enabled)


func _build_controls() -> void:
	var help := _v(_card(content_vbox, PALE), 6)
	_text(help, "操作帮助", 27, TEAL)
	_text(help, "移动鼠标转动视角，按住 Alt 可以点击界面。走近车辆、商铺或篮球后按交互键。触屏用左侧摇杆移动，在右侧滑动转向。", 22, INK, true)
	_text(help, "手帐内按 1–9 翻页，Tab 或 Shift + Tab 切换焦点，回车确认，Esc 返回。滚轮或上下滑动查看长页。", 22, INK, true)
	_button(content_vbox, "编辑触屏布局    /    位置、大小、透明度与预设", _open_layout, 64, MINT)
	if binder_ref == null:
		return
	var row := _h(content_vbox)
	_text(row, "键盘按键", 27, INK, true)
	_button(row, "  恢复默认按键  ", _reset_keys, 54)
	_text(content_vbox, "选择按键后按下新键。遇到占用时再次按相同键交换，按 Esc 或再次点击该项取消。", 21, SLATE, true)
	var grid := _grid(2)
	for entry in InputBinder.ACTION_ORDER:
		var id := str(entry["id"])
		var pair := _h(grid)
		pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text(pair, _key_label(id), 22, INK, true)
		var key := _button(pair, "", _begin_rebind.bind(id), 56)
		key.custom_minimum_size.x = 210
		_key_buttons[id] = key
	_refresh_keys()


func _open_layout() -> void:
	set_open(false)
	open_touch_editor_requested.emit()


func _key_label(id: String) -> String:
	return str(KEY_LABELS.get(id, binder_ref.get_action_label(id)))


func _refresh_keys() -> void:
	for id in _key_buttons:
		var key: Button = _key_buttons[id]
		key.text = "请按新键" if id == rebinding_action_id else binder_ref.get_key_name(binder_ref.get_keycode(id))


func _reset_keys() -> void:
	_cancel_rebind()
	binder_ref.reset_pc_defaults(true)
	_refresh_keys()
	_footer.text = "已恢复默认按键。"


func _begin_rebind(id: String) -> void:
	var stop := rebinding_action_id == id
	_cancel_rebind()
	if stop:
		return
	rebinding_action_id = id
	_save.show()
	_save.text = "  取消改键  "
	_footer.text = "为「%s」按下一个新键，Esc 取消。" % _key_label(id)
	_refresh_keys()


func _cancel_rebind() -> void:
	rebinding_action_id = ""
	_reset_footer()
	_refresh_keys()


func _capture_key(code: int) -> void:
	if code == KEY_ESCAPE:
		_cancel_rebind()
		return
	var id := rebinding_action_id
	var action := _key_label(id)
	var key_name := binder_ref.get_key_name(code)
	var other := binder_ref.match_event_action(code)
	var shortcuts := ["menu", "map", "journal"]
	var ui_keys := [KEY_TAB, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_UP, KEY_DOWN, KEY_SHIFT,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	var old_key := binder_ref.get_keycode(id)
	var blocked := code in RESERVED_KEYS or (id in shortcuts and code in ui_keys)
	blocked = blocked or (other in shortcuts and old_key in ui_keys)
	if blocked:
		_pending = ""
		_footer.text = "该键用于固定操作或菜单导航，请换一个键。Esc 取消。"
		return
	if other != "" and other != id and _pending != str(code):
		_pending = str(code)
		_footer.text = "%s 已用于「%s」，再按一次交换，Esc 取消。" % [key_name, _key_label(other)]
		return
	binder_ref.rebind_key(id, code)
	_cancel_rebind()
	_footer.text = "%s    /    %s" % [action, key_name]
	if other != "" and other != id:
		_footer.text += "      %s    /    %s" % [_key_label(other), binder_ref.get_key_name(old_key)]


func _collect_focus(root: Node, items: Array[Control]) -> void:
	for child in root.get_children():
		if not child is Control or not child.visible:
			continue
		if child is BaseButton and child.disabled:
			continue
		if child.focus_mode == Control.FOCUS_ALL and not child is ScrollBar:
			items.append(child)
		_collect_focus(child, items)


func _cycle_focus(backwards: bool) -> void:
	var items: Array[Control] = []
	_collect_focus(panel, items)
	if not items.is_empty():
		var idx := items.find(get_viewport().gui_get_focus_owner())
		items[posmod(idx + (-1 if backwards else 1), items.size())].grab_focus()


func _input(event: InputEvent) -> void:
	if menu_open and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		if not rebinding_action_id.is_empty(): _cancel_rebind()
		elif not _pending.is_empty(): _reset_footer()
		else: set_open(false)
		get_viewport().set_input_as_handled()
		return
	if not menu_open or not event is InputEventKey:
		return
	if not rebinding_action_id.is_empty():
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_capture_key(event.keycode)
		return
	if not event.pressed or event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return
	var code: int = event.keycode
	var action := binder_ref.match_event_action(code) if binder_ref else ""
	if code == KEY_ESCAPE and not _pending.is_empty():
		_reset_footer()
	elif code == KEY_ESCAPE or code == KEY_I or action == "menu" or (code == KEY_F1 and not binder_ref):
		set_open(false)
	elif code == KEY_TAB:
		_cycle_focus(event.shift_pressed)
	elif code >= KEY_1 and code <= KEY_9:
		_switch_tab(code - KEY_1)
	elif action == "map" or action == "journal":
		var idx := 0 if action == "map" else 8
		if current_tab == idx:
			set_open(false)
		else:
			_switch_tab(idx)
	elif code == KEY_PAGEUP or code == KEY_PAGEDOWN:
		scroll.scroll_vertical += -480 if code == KEY_PAGEUP else 480
	else:
		return
	get_viewport().set_input_as_handled()


func _build_settings() -> void:
	_text(content_vbox, "镜头与触控", 28)
	_add_setting_slider("motion_scale", "镜头动感", 0.0, 1.0, 0.05)
	_text(content_vbox,"调到 0% 可关闭步行起伏、落地震动和冲刺视角变化。",21,SLATE,true)
	_toggle(content_vbox, "双踏板    /    左侧转向，右侧油门和刹车", pedal_mode_enabled, _set_pedals)
	_add_setting_slider("ui_scale", "摇杆与按键大小", 0.7, 1.5, 0.05)
	_rule(content_vbox)
	_text(content_vbox, "声音", 28)
	_add_setting_slider("master_volume", "主音量", 0.0, 1.0, 0.01)
	_add_setting_slider("music_volume", "车载电台", 0.0, 1.0, 0.01)
	_add_setting_slider("sfx_volume", "环境、引擎与提示音", 0.0, 1.0, 0.01)
	_text(content_vbox, "调整后立即生效。恢复默认会将按键大小调回 1 倍，所有音量调回 100%。", 22, SLATE, true)
	_button(content_vbox, "恢复镜头、按键大小与音量", _reset_settings)


func _set_pedals(on: bool) -> void:
	pedal_mode_enabled = on
	pedal_mode_toggled.emit(on)


func _reset_settings() -> void:
	for key in settings_values.keys():
		settings_values[key] = 1.0
		settings_changed.emit(key, 1.0)
	_refresh_setting_widgets()
	_reset_footer()
	_footer.text = "已恢复默认镜头、按键大小和音量。"


func _add_setting_slider(key: String, title: String, min_v: float, max_v: float, step: float) -> void:
	var row := _h(_card(content_vbox, Color.WHITE, 12), 18)
	_text(row, title).custom_minimum_size.x = 280
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.scrollable = false
	slider.custom_minimum_size = Vector2(320, 56)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.set_value_no_signal(float(settings_values.get(key, 1.0)))
	row.add_child(slider)
	var val_lbl := _text(row, _format_setting_value(key, slider.value), 24, TEAL)
	val_lbl.custom_minimum_size.x = 100
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_setting_sliders[key] = slider
	_setting_labels[key] = val_lbl
	slider.value_changed.connect(func(v: float) -> void:
		settings_values[key] = v
		val_lbl.text = _format_setting_value(key, v)
		settings_changed.emit(key, v)
	)


func _format_setting_value(key: String, v: float) -> String:
	if key == "ui_scale":
		return "%.2f 倍" % v
	return "%d%%" % roundi(v * 100.0)


func set_settings_values(values: Dictionary) -> void:
	for key in settings_values.keys():
		if values.has(key):
			settings_values[key] = float(values[key])
	_refresh_setting_widgets()


func _refresh_setting_widgets() -> void:
	for key in _setting_sliders.keys():
		var slider: HSlider = _setting_sliders[key]
		var label: Label = _setting_labels[key]
		slider.set_value_no_signal(float(settings_values[key]))
		label.text = _format_setting_value(key, slider.value)
