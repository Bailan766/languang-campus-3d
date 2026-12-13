extends CanvasLayer
class_name GtaMenuOverlay

## GTA San Andreas Classic Pause / Interactive Map / Garage Spawner / Cheats / Snapdragon Graphics Menu (v5.0.0).
## Toggle via F1 / I key (PC) or "菜单" button (Mobile Touch HUD).

signal close_requested
signal gps_waypoint_set(world_pos: Vector3)
signal spawn_vehicle_requested(spec_idx: int)
signal select_hero_requested(hero_idx: int)
signal toggle_companion_requested
signal toggle_quality_requested(qual_idx: int)
signal toggle_lighting_requested(light_idx: int)
signal cheat_action_requested(cheat_id: String)
signal settings_changed(key: String, value: float)  # v5.0.3: ui_scale / volumes

var menu_open: bool = false
var panel: PanelContainer
var tab_bar: HBoxContainer
var content_vbox: VBoxContainer
var current_tab: int = 0

var blocks_data: Dictionary = {}
var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673

var map_ctrl: InteractiveCampusMap
var stats_lbl: Label
# v5.0.3 settings tab state (values mirrored from campus_main / GameSettings)
var settings_values: Dictionary = {
	"ui_scale": 1.0, "master_volume": 1.0, "music_volume": 1.0, "sfx_volume": 1.0,
}
var _setting_sliders: Dictionary = {}  # key -> HSlider (only while tab 5 built)
var _setting_labels: Dictionary = {}   # key -> value Label


class InteractiveCampusMap extends Control:
	signal clicked_world(wpos: Vector3)
	var rects: Array[Rect2] = []
	var origin_px := Vector2(781.5, 655.0)
	var m_per_px: float = 0.3208364643913673
	var player_pos := Vector3.ZERO
	var has_gps: bool = false
	var gps_pos := Vector3.ZERO
	var veh_pts: Array = []

	func setup_blocks(blocks: Dictionary, orig: Vector2, mpp: float) -> void:
		origin_px = orig
		m_per_px = mpp
		rects.clear()
		for k in blocks.keys():
			var b: Dictionary = blocks[k]
			if String(b.get("group", "")) == "X":
				continue
			var rc: Array = b["rect"]
			var x0 := (float(rc[0]) - origin_px.x) * m_per_px
			var x1 := (float(rc[1]) - origin_px.x) * m_per_px
			var z0 := (float(rc[2]) - origin_px.y) * m_per_px
			var z1 := (float(rc[3]) - origin_px.y) * m_per_px
			rects.append(Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var sc: float = minf(size.x / 520.0, size.y / 380.0)
			var ctr: Vector2 = size * 0.5
			var wp := Vector3((event.position.x - ctr.x) / sc, 0.0, (event.position.y - ctr.y) / sc)
			gps_pos = wp
			has_gps = true
			clicked_world.emit(wp)
			queue_redraw()

	func _draw() -> void:
		var sc: float = minf(size.x / 520.0, size.y / 380.0)
		var ctr: Vector2 = size * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.14, 0.94), true)
		for r in rects:
			draw_rect(Rect2(ctr + r.position * sc, r.size * sc), Color(0.55, 0.64, 0.72, 0.80), true)
		for vp in veh_pts:
			var p: Vector3 = vp["pos"]
			draw_circle(ctr + Vector2(p.x, p.z) * sc, 4.5, Color(0.24, 0.92, 0.98))
		if has_gps:
			var gp := ctr + Vector2(gps_pos.x, gps_pos.z) * sc
			draw_circle(gp, 7.0, Color(0.86, 0.32, 0.96, 0.88))
			draw_arc(gp, 11.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.25), 2.0)
		var pp := ctr + Vector2(player_pos.x, player_pos.z) * sc
		draw_circle(pp, 6.0, Color(0.25, 0.98, 0.55))


func setup_menu(p_blocks: Dictionary, p_orig: Vector2, p_mpp: float) -> void:
	layer = 30
	blocks_data = p_blocks
	origin_px = p_orig
	m_per_px = p_mpp

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 16

	panel = PanelContainer.new()
	panel.theme = th
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.12, 0.93)
	sb.border_color = Color(0.24, 0.78, 0.96, 0.78)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -280
	panel.offset_bottom = 280
	panel.visible = false
	add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	panel.add_child(root_v)

	# Title bar + close button
	var top_h := HBoxContainer.new()
	root_v.add_child(top_h)
	var title := Label.new()
	title.text = "蓝光中学 · 圣安地列斯控制中心 (GPS地图 / 刷车库 / 造型 / 骁龙画质)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.36))
	top_h.add_child(title)

	var btn_x := Button.new()
	btn_x.text = "✕ 返回校园"
	btn_x.pressed.connect(func() -> void: set_open(false))
	top_h.add_child(btn_x)

	# Tabs
	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	root_v.add_child(tab_bar)
	for i in range(6):
		var tnames := ["1. 全校地图GPS", "2. 载具刷车库(6台)", "3. 人物换装(4款)", "4. 作弊码与时间", "5. 骁龙/显卡调优", "6. 设置"]
		var tb := Button.new()
		tb.text = tnames[i]
		tb.add_theme_font_size_override("font_size", 15)
		var tab_i: int = i
		tb.pressed.connect(func() -> void: _switch_tab(tab_i))
		tab_bar.add_child(tb)

	stats_lbl = Label.new()
	stats_lbl.add_theme_color_override("font_color", Color(0.68, 0.92, 0.82))
	root_v.add_child(stats_lbl)

	content_vbox = VBoxContainer.new()
	content_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 10)
	root_v.add_child(content_vbox)

	_rebuild_tab()


func set_open(v: bool) -> void:
	menu_open = v
	if panel:
		panel.visible = v
	if not v:
		close_requested.emit()


func toggle_open() -> bool:
	set_open(not menu_open)
	return menu_open


func update_stats_text(rpg: GtaRpgSystem, p_pos: Vector3, veh_pts: Array) -> void:
	if not menu_open:
		return
	if stats_lbl and rpg:
		stats_lbl.text = "现金 ¥%06d | 威望 %d | 驾驶 %d%% | 投篮 %d%% | 校徽 %d/20 | 最高漂移 %d | 时间 %s" % [
			rpg.cash, rpg.respect, int(rpg.driving_skill), int(rpg.basketball_skill),
			rpg.collected_crests.size(), rpg.best_drift_pts, rpg.get_clock_str()
		]
	if map_ctrl:
		map_ctrl.player_pos = p_pos
		map_ctrl.veh_pts = veh_pts
		map_ctrl.queue_redraw()


func _switch_tab(idx: int) -> void:
	current_tab = idx
	_rebuild_tab()


func _rebuild_tab() -> void:
	for c in content_vbox.get_children():
		c.queue_free()
	map_ctrl = null

	if current_tab == 0:
		var tip := Label.new()
		tip.text = "点击地图任意位置设置紫色 GPS 导航点（绿色=当前位置 · 青蓝=校园载具）："
		content_vbox.add_child(tip)
		map_ctrl = InteractiveCampusMap.new()
		map_ctrl.setup_blocks(blocks_data, origin_px, m_per_px)
		map_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		map_ctrl.clicked_world.connect(func(wp: Vector3) -> void: gps_waypoint_set.emit(wp))
		content_vbox.add_child(map_ctrl)

	elif current_tab == 1:
		var lbl := Label.new()
		lbl.text = "一键空投召唤圣安地列斯校园载具到身前："
		content_vbox.add_child(lbl)
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 10)
		content_vbox.add_child(g)
		var vnames := ["跑车 · 蓝光SuperGT", "肌肉车 · 圣安地列斯Crimson", "校园巡逻观光车 (警灯)", "蓝光校园黄中巴校车", "薄荷白校园小电驴", "竞速公路自行车"]
		for vi in range(vnames.size()):
			var b := Button.new()
			b.text = "召唤: " + vnames[vi]
			b.custom_minimum_size = Vector2(360, 52)
			var idx: int = vi
			b.pressed.connect(func() -> void:
				spawn_vehicle_requested.emit(idx)
				set_open(false)
			)
			g.add_child(b)

	elif current_tab == 2:
		var hnames := ["1. 蓝光冬装校服少女 (照片同款眼镜/白金V领冬装)", "2. JK水手服喵宝少女 (双红杠水手领/36褶裙/八哥猫)", "3. 蓝光冬装运动男生 (短发高精雕塑)", "4. 经典积木校园漫游者"]
		for hi in range(hnames.size()):
			var b := Button.new()
			b.text = hnames[hi]
			b.custom_minimum_size = Vector2(540, 48)
			var idx: int = hi
			b.pressed.connect(func() -> void:
				select_hero_requested.emit(idx)
				set_open(false)
			)
			content_vbox.add_child(b)
		var bc := Button.new()
		bc.text = "切换校园AI同伴跟随 (N键)"
		bc.custom_minimum_size = Vector2(540, 48)
		bc.pressed.connect(func() -> void: toggle_companion_requested.emit())
		content_vbox.add_child(bc)

	elif current_tab == 3:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 10)
		content_vbox.add_child(g)
		var cheats := [
			["HESOYAM (+¥1000 & 满血)", "hesoyam"],
			["AEZAKMI (消除全部通缉警星)", "clear_wanted"],
			["SPEEDFREAK (无限氮气加速开关)", "inf_nitro"],
			["KANGAROO (超级跳跃开关)", "super_jump"],
			["24小时动态昼夜时间流动开关", "clock_flow"],
			["切换四时段光影 (T键)", "next_light"],
		]
		for ch in cheats:
			var b := Button.new()
			b.text = ch[0]
			b.custom_minimum_size = Vector2(380, 48)
			var cid: String = ch[1]
			b.pressed.connect(func() -> void:
				if cid == "next_light":
					toggle_lighting_requested.emit(-1)
				else:
					cheat_action_requested.emit(cid)
			)
			g.add_child(b)

	elif current_tab == 4:
		var lbl := Label.new()
		lbl.text = "针对高通骁龙 (Adreno Vulkan/GLES3) 与 GTX 980M 显卡的帧率画质档案："
		content_vbox.add_child(lbl)
		var quals := ["档位0: 智能稳60帧 (半分辨率SSAO + 自适应动态FSR缩放)", "档位1: 旗舰写真100%全开 (SSIL全局光 + 体积雾 + 高精度影)", "档位2: 骁龙/电竞极速模式 (关高耗SSAO + 满帧60-120FPS)"]
		for qi in range(quals.size()):
			var b := Button.new()
			b.text = quals[qi]
			b.custom_minimum_size = Vector2(620, 52)
			var qidx: int = qi
			b.pressed.connect(func() -> void:
				toggle_quality_requested.emit(qidx)
				set_open(false)
			)
			content_vbox.add_child(b)

	elif current_tab == 5:
		_build_settings_tab()


# v5.0.3: UI scale + volume sliders. Changes emit settings_changed live;
# campus_main applies and persists them (GameSettings / user://settings.cfg).
func _build_settings_tab() -> void:
	_setting_sliders.clear()
	_setting_labels.clear()
	var tip := Label.new()
	tip.text = "拖动滑杆实时生效并自动保存，下次启动自动恢复（音量拉到 0 = 静音）："
	content_vbox.add_child(tip)
	_add_setting_slider("ui_scale", "UI 大小（按钮/摇杆）", 0.7, 1.5, 0.05)
	_add_setting_slider("master_volume", "主音量", 0.0, 1.0, 0.01)
	_add_setting_slider("music_volume", "电台 / 音乐音量", 0.0, 1.0, 0.01)
	_add_setting_slider("sfx_volume", "音效音量（脚步/环境/提示）", 0.0, 1.0, 0.01)
	var btn_reset := Button.new()
	btn_reset.text = "恢复默认（UI 1.00x / 音量 100%）"
	btn_reset.custom_minimum_size = Vector2(420, 48)
	btn_reset.pressed.connect(func() -> void:
		for key in settings_values.keys():
			settings_values[key] = 1.0
			settings_changed.emit(key, 1.0)
		_refresh_setting_widgets()
	)
	content_vbox.add_child(btn_reset)


func _add_setting_slider(key: String, title: String, min_v: float, max_v: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(300, 44)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size = Vector2(320, 44)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_value_no_signal(float(settings_values.get(key, 1.0)))
	row.add_child(slider)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(80, 44)
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.text = _format_setting_value(key, float(settings_values.get(key, 1.0)))
	row.add_child(val_lbl)
	_setting_sliders[key] = slider
	_setting_labels[key] = val_lbl
	slider.value_changed.connect(func(v: float) -> void:
		settings_values[key] = v
		val_lbl.text = _format_setting_value(key, v)
		settings_changed.emit(key, v)
	)
	content_vbox.add_child(row)


func _format_setting_value(key: String, v: float) -> String:
	if key == "ui_scale":
		return "%.2fx" % v
	return "%d%%" % int(round(v * 100.0))


## Called by campus_main at startup with the persisted values.
func set_settings_values(values: Dictionary) -> void:
	for key in settings_values.keys():
		if values.has(key):
			settings_values[key] = float(values[key])
	_refresh_setting_widgets()


func _refresh_setting_widgets() -> void:
	for key in _setting_sliders.keys():
		var slider: HSlider = _setting_sliders[key]
		if is_instance_valid(slider):
			slider.set_value_no_signal(float(settings_values.get(key, 1.0)))
	for key in _setting_labels.keys():
		var lbl: Label = _setting_labels[key]
		if is_instance_valid(lbl):
			lbl.text = _format_setting_value(key, float(settings_values.get(key, 1.0)))
