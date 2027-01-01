extends CanvasLayer
class_name RadarHud

## Veloce × Vice City Clean 4-Zone AAA HUD (v6.0.0):
##   - Top-Left: Circular GTA Minimap Radar (never blocks right-thumb look!) + Always-On Live FPS & SoC Chip Pill
##   - Top-Right: Borderless Vice City Neon Status ($ Cash, Clock, Stars, thin HP & Armor/Nitro bars) + 2 Glass Pills (☰ 菜单 / ⚡ 快捷轮盘)
##   - Bottom-Center: Sleek [交互] Prompt + Auto-Fade Station/Toast Banners; PC shortcut bar hidden on mobile!

signal spawn_selected(idx: int)
signal menu_requested
signal quick_action_triggered(action_id: String)

var ui_theme: Theme
var crosshair: ColorRect
var bot_bar: PanelContainer
var sub_label: Label
var aerial_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_panel: PanelContainer
var toast_label: Label
var toast_timer: float = 0.0
var spawn_opt: OptionButton

var radar: RadarMapControl
var fps_pill: Button
var fps_dot: ColorRect
var fps_pill_lbl: Label
var perf_panel: PanelContainer
var perf_fps_lbl: Label
var perf_gpu_lbl: Label
var perf_gpu_bar: ProgressBar
var perf_cpu_lbl: Label
var perf_cpu_bar: ProgressBar
var perf_mem_lbl: Label
var perf_sparkline: FpsSparkline
var perf_visible: bool = false
var radar_accum: float = 0.0

var vc_box: VBoxContainer
var gta_cash_lbl: Label
var gta_stars_lbl: Label
var gta_hp_bar: ProgressBar
var gta_st_bar: ProgressBar
var btn_menu_pill: Button
var btn_quick_pill: Button

var quick_drawer: PanelContainer
var quick_open: bool = false
var walk_mode := false
var activity_controls := false
var walk_button: Button
var stop_text := "校园漫游"
var stop_season := "盛夏"
var mobile_ui := false

var _safe_left: float = 14.0
var _safe_right: float = 14.0
var _safe_top: float = 12.0


class FpsSparkline extends Control:
	var vals: PackedFloat32Array = PackedFloat32Array()

	func set_vals(arr: PackedFloat32Array) -> void:
		vals = arr
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.11, 0.65), true)
		var n: int = vals.size()
		if n < 2:
			return
		var pts := PackedVector2Array()
		for i in range(n):
			var x: float = float(i) / float(n - 1) * size.x
			var norm_y: float = clampf(vals[i] / 75.0, 0.05, 1.0)
			var y: float = size.y * (1.0 - norm_y)
			pts.append(Vector2(x, y))
		draw_polyline(pts, Color(0.24, 0.94, 0.66, 0.95), 2.0, true)


func setup(spawns: Array, blocks: Dictionary, origin_px: Vector2, m_per_px: float) -> void:
	var is_mob: bool = OS.has_feature("android") or OS.get_name() == "Android"
	var safe_rect := DisplayServer.get_display_safe_area()
	var win_sz := Vector2(DisplayServer.window_get_size())
	if win_sz.x > 0.0 and safe_rect.size.x > 0:
		_safe_left = clampf(float(safe_rect.position.x) * 0.45, 14.0, 48.0)
		_safe_right = clampf(maxf(0.0, win_sz.x - float(safe_rect.end.x)) * 0.45, 14.0, 48.0)
		_safe_top = clampf(float(safe_rect.position.y) * 0.35, 12.0, 36.0)

	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "SimHei"])
	ui_theme = Theme.new()
	ui_theme.default_font = cjk_font
	ui_theme.default_font_size = 14

	var glass_sb := StyleBoxFlat.new()
	glass_sb.bg_color = Color(0.05, 0.11, 0.20, 0.74)
	glass_sb.border_color = Color(0.42, 0.84, 1.0, 0.45)
	glass_sb.set_border_width_all(1)
	glass_sb.set_corner_radius_all(14)
	glass_sb.set_content_margin_all(10)

	mobile_ui = is_mob
	walk_button = Button.new()
	walk_button.focus_mode = Control.FOCUS_NONE
	walk_button.theme = ui_theme
	walk_button.position = Vector2(_safe_left + 6, _safe_top + 6)
	walk_button.custom_minimum_size = Vector2(0, 46)
	walk_button.add_theme_font_size_override("font_size", 16)
	walk_button.add_theme_color_override("font_color", Color(0.95, 0.97, 0.99, 0.96))
	for state in ["normal", "hover", "pressed"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.05, 0.08, 0.13, 0.56) if state == "normal" else Color(0.09, 0.14, 0.22, 0.72)
		panel.set_corner_radius_all(14)
		panel.set_border_width_all(1)
		panel.border_color = Color(0.76, 0.86, 0.96, 0.22) if state == "normal" else Color(0.84, 0.92, 1.0, 0.38)
		panel.content_margin_left = 20
		panel.content_margin_right = 20
		panel.content_margin_top = 8
		panel.content_margin_bottom = 8
		walk_button.add_theme_stylebox_override(state, panel)
	walk_button.pressed.connect(func() -> void: quick_action_triggered.emit("tour"))
	add_child(walk_button)
	refresh_season(false)

	# Center subtle 1P reticle
	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.68)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-2, -2)
	add_child(crosshair)

	# Keep spawn_opt internally linked for menu/teleport sync without cluttering main screen
	spawn_opt = OptionButton.new()
	spawn_opt.visible = false
	for s in spawns:
		spawn_opt.add_item(str(s["name"]))
	spawn_opt.item_selected.connect(func(idx: int): spawn_selected.emit(idx))
	add_child(spawn_opt)

	# ZONE 1 (Top-Left): Circular GTA Radar Minimap + Always-On Live FPS Chip Pill
	var rad_sz: float = 166.0 if is_mob else 174.0
	radar = RadarMapControl.new()
	radar.theme = ui_theme
	radar.setup(blocks, origin_px, m_per_px)
	radar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	radar.offset_left = _safe_left
	radar.offset_top = _safe_top
	radar.offset_right = _safe_left + rad_sz
	radar.offset_bottom = _safe_top + rad_sz
	add_child(radar)

	# Always-On Live FPS & SoC Chip Pill next to Radar (tap or F3 opens detailed card)
	fps_pill = Button.new()
	fps_pill.focus_mode = Control.FOCUS_NONE
	fps_pill.theme = ui_theme
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.05, 0.08, 0.13, 0.58)
	pill_sb.border_color = Color(0.74, 0.85, 0.96, 0.20)
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(18)
	pill_sb.content_margin_left = 14
	pill_sb.content_margin_right = 14
	pill_sb.content_margin_top = 5
	pill_sb.content_margin_bottom = 5
	fps_pill.add_theme_stylebox_override("normal", pill_sb)
	fps_pill.add_theme_stylebox_override("hover", pill_sb)
	fps_pill.add_theme_stylebox_override("pressed", pill_sb)
	fps_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fps_pill.offset_left = _safe_left + rad_sz + 12.0
	fps_pill.offset_top = _safe_top + 4.0
	fps_pill.offset_right = _safe_left + rad_sz + 240.0
	fps_pill.offset_bottom = _safe_top + 40.0
	fps_pill.pressed.connect(func() -> void: toggle_perf_panel())
	add_child(fps_pill)

	var fps_row := HBoxContainer.new()
	fps_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	fps_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_row.add_theme_constant_override("separation", 8)
	fps_row.alignment = BoxContainer.ALIGNMENT_CENTER
	fps_pill.add_child(fps_row)

	fps_dot = ColorRect.new()
	fps_dot.custom_minimum_size = Vector2(9, 9)
	fps_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fps_dot.color = Color(0.24, 0.96, 0.58)
	fps_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_row.add_child(fps_dot)

	fps_pill_lbl = Label.new()
	fps_pill_lbl.text = "60 FPS · 16ms · 侦测中"
	fps_pill_lbl.add_theme_font_size_override("font_size", 14)
	fps_pill_lbl.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0))
	fps_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_row.add_child(fps_pill_lbl)

	# Expandable Hardware Telemetry Drawer below FPS Pill
	perf_panel = PanelContainer.new()
	perf_panel.theme = ui_theme
	perf_panel.add_theme_stylebox_override("panel", glass_sb)
	perf_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	perf_panel.offset_left = _safe_left + rad_sz + 12.0
	perf_panel.offset_top = _safe_top + 46.0
	perf_panel.offset_right = _safe_left + rad_sz + 258.0
	perf_panel.offset_bottom = _safe_top + 226.0
	perf_visible = false
	perf_panel.visible = false
	add_child(perf_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	perf_panel.add_child(pv)

	perf_fps_lbl = Label.new()
	perf_fps_lbl.add_theme_font_size_override("font_size", 13)
	pv.add_child(perf_fps_lbl)

	perf_sparkline = FpsSparkline.new()
	perf_sparkline.custom_minimum_size = Vector2(0, 32)
	pv.add_child(perf_sparkline)

	perf_gpu_lbl = Label.new()
	perf_gpu_lbl.add_theme_font_size_override("font_size", 12)
	pv.add_child(perf_gpu_lbl)
	perf_gpu_bar = _make_load_bar()
	pv.add_child(perf_gpu_bar)

	perf_cpu_lbl = Label.new()
	perf_cpu_lbl.add_theme_font_size_override("font_size", 12)
	pv.add_child(perf_cpu_lbl)
	perf_cpu_bar = _make_load_bar()
	pv.add_child(perf_cpu_bar)

	perf_mem_lbl = Label.new()
	perf_mem_lbl.add_theme_font_size_override("font_size", 11)
	perf_mem_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))
	pv.add_child(perf_mem_lbl)

	# ZONE 2 (Top-Right): Borderless Vice City Neon Status + 2 Clean Glass Pills (☰ 控制中心 / ⚡ 快捷轮盘)
	vc_box = VBoxContainer.new()
	vc_box.theme = ui_theme
	vc_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	vc_box.offset_right = -_safe_right
	vc_box.offset_left = -290.0 - _safe_right
	vc_box.offset_top = _safe_top
	vc_box.offset_bottom = _safe_top + 132.0
	vc_box.add_theme_constant_override("separation", 4)
	add_child(vc_box)

	var top_st := HBoxContainer.new()
	top_st.alignment = BoxContainer.ALIGNMENT_END
	top_st.add_theme_constant_override("separation", 10)
	vc_box.add_child(top_st)

	gta_stars_lbl = Label.new()
	gta_stars_lbl.text = "☆☆☆☆☆"
	gta_stars_lbl.add_theme_font_size_override("font_size", 15)
	gta_stars_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	gta_stars_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	gta_stars_lbl.add_theme_constant_override("shadow_offset_x", 1)
	gta_stars_lbl.add_theme_constant_override("shadow_offset_y", 2)
	top_st.add_child(gta_stars_lbl)

	gta_cash_lbl = Label.new()
	gta_cash_lbl.text = "$000500  10:30"
	gta_cash_lbl.add_theme_font_size_override("font_size", 20)
	gta_cash_lbl.add_theme_color_override("font_color", Color(0.24, 0.96, 0.68))
	gta_cash_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	gta_cash_lbl.add_theme_constant_override("shadow_offset_x", 2)
	gta_cash_lbl.add_theme_constant_override("shadow_offset_y", 2)
	top_st.add_child(gta_cash_lbl)

	gta_hp_bar = _make_load_bar()
	var hpf := gta_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if hpf:
		hpf.bg_color = Color(0.96, 0.26, 0.42)
	vc_box.add_child(gta_hp_bar)

	gta_st_bar = _make_load_bar()
	var stf := gta_st_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if stf:
		stf.bg_color = Color(0.18, 0.88, 0.98)
	vc_box.add_child(gta_st_bar)

	var pill_row := HBoxContainer.new()
	pill_row.alignment = BoxContainer.ALIGNMENT_END
	pill_row.add_theme_constant_override("separation", 8)
	vc_box.add_child(pill_row)

	btn_menu_pill = _make_glass_pill("菜单", Color(0.05, 0.08, 0.13, 0.58))
	btn_menu_pill.pressed.connect(func() -> void: menu_requested.emit())
	pill_row.add_child(btn_menu_pill)

	btn_quick_pill = _make_glass_pill("快捷操作", Color(0.05, 0.08, 0.13, 0.58))
	btn_quick_pill.pressed.connect(func() -> void: toggle_quick_drawer())
	pill_row.add_child(btn_quick_pill)

	# Quick Radial Grid Drawer (hidden until ⚡ tapped or TAB pressed)
	_build_quick_drawer(glass_sb)

	# Bottom PC shortcut hint bar (STRICTLY HIDDEN on Android mobile to free viewport!)
	bot_bar = PanelContainer.new()
	bot_bar.theme = ui_theme
	bot_bar.visible = not is_mob
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_left = 14
	bot_bar.offset_right = -14
	bot_bar.offset_bottom = -10
	bot_bar.offset_top = -44
	bot_bar.add_theme_stylebox_override("panel", glass_sb)
	add_child(bot_bar)

	var bv := HBoxContainer.new()
	bot_bar.add_child(bv)
	sub_label = Label.new()
	sub_label.text = "WASD 走/驾 · 刹车+油门 烧胎弹射 · Space 漂移/跳 · Shift 氮气 · TAB 快捷轮盘 · F1 控制中心 · G 罪城1986 · F3 监控 · F4 触控预览"
	sub_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_label.add_theme_font_size_override("font_size", 12)
	bv.add_child(sub_label)

	aerial_label = Label.new()
	aerial_label.visible = false
	bv.add_child(aerial_label)

	# Contextual [交互] prompt centered cleanly
	prompt_panel = PanelContainer.new()
	prompt_panel.theme = ui_theme
	prompt_panel.visible = false
	var psb := glass_sb.duplicate()
	psb.bg_color = Color(0.06, 0.18, 0.28, 0.86)
	prompt_panel.add_theme_stylebox_override("panel", psb)
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -210
	prompt_panel.offset_right = 210
	prompt_panel.offset_bottom = -112 if is_mob else -58
	prompt_panel.offset_top = -152 if is_mob else -96
	add_child(prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_label)

	# Sleek top-center auto-fade Toast / Station Notification
	toast_panel = PanelContainer.new()
	toast_panel.theme = ui_theme
	toast_panel.visible = false
	var tsb := glass_sb.duplicate()
	tsb.bg_color = Color(0.05, 0.08, 0.13, 0.72)
	tsb.border_color = Color(0.95, 0.80, 0.44, 0.38)
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(14)
	tsb.content_margin_left = 18
	tsb.content_margin_right = 18
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	toast_panel.add_theme_stylebox_override("panel", tsb)
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -230
	toast_panel.offset_right = 230
	toast_panel.offset_top = 18
	toast_panel.offset_bottom = 60
	add_child(toast_panel)

	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 15)
	toast_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72, 0.96))
	toast_panel.add_child(toast_label)


func _build_quick_drawer(glass_sb: StyleBoxFlat) -> void:
	quick_drawer = PanelContainer.new()
	quick_drawer.theme = ui_theme
	quick_drawer.visible = false
	var qsb := glass_sb.duplicate()
	qsb.bg_color = Color(0.04, 0.08, 0.14, 0.92)
	qsb.border_color = Color("e9bc73bb")
	qsb.set_border_width_all(2)
	qsb.set_corner_radius_all(18)
	qsb.set_content_margin_all(16)
	quick_drawer.add_theme_stylebox_override("panel", qsb)
	quick_drawer.set_anchors_preset(Control.PRESET_CENTER)
	quick_drawer.offset_left = -280
	quick_drawer.offset_right = 280
	quick_drawer.offset_top = -205
	quick_drawer.offset_bottom = 205
	add_child(quick_drawer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	quick_drawer.add_child(vb)

	var hdr := Label.new()
	hdr.text = "蓝光中学    /    快捷操作"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color("f9edd0"))
	vb.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)

	var items := [
		["tour",        "漫游 · 下一站"],
		["season",      "盛夏 / 金秋"],
		["walk_hud",    "简洁 / 完整界面"],
		["outfit",      "主角换装(含汤米)"],
		["companion",   "召唤/解散同伴"],
		["mission",     "切换开放任务"],
		["radio",       "切换FM电台"],
		["camera_mode", "切换视角/机位"],
		["lighting",    "切换写实/夕阳/夜"],
		["vice_mode",   "罪恶都市1986霓虹"],
		["rain",        "晴雨积水开关"],
		["time_attack", "环校计时刷圈"],
		["photo",       "专业拍照模式"],
		["aerial",      "5143帧航拍卷帘"],
		["edit_layout", "拖拽自定义键位"],
		["tp_classroom", "教室索引 · 换楼层"],
		["tp_lobby",    "直达主楼光追大厅"],
		["flip_car",    "车辆回正防卡死"],
	]
	for it in items:
		var aid: String = str(it[0])
		var b := Button.new()
		b.text = str(it[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(166, 52)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.10, 0.19, 0.30, 0.90)
		bs.border_color = Color(0.32, 0.84, 1.0, 0.45)
		bs.set_border_width_all(1)
		bs.set_corner_radius_all(12)
		b.add_theme_stylebox_override("normal", bs)
		b.pressed.connect(func() -> void:
			toggle_quick_drawer(false)
			quick_action_triggered.emit(aid)
		)
		grid.add_child(b)


func refresh_season(autumn: bool) -> void:
	stop_season = "金秋" if autumn else "盛夏"
	var hint := "下一站 ›" if mobile_ui else "F6 下一站  ·  F8 教室"
	walk_button.text = "%s    /    %s      %s" % [stop_season, stop_text, hint]


func show_stop(index: int, title: String, autumn: bool) -> void:
	stop_text = "%02d  %s" % [index, title]
	refresh_season(autumn)


func set_walk_mode(enabled: bool) -> void:
	walk_mode = enabled
	var compact := walk_mode and not activity_controls
	walk_button.visible = compact
	radar.visible = not compact
	fps_pill.visible = not compact
	vc_box.get_child(0).visible = not compact
	gta_hp_bar.visible = not compact
	gta_st_bar.visible = not compact
	bot_bar.visible = not compact and not mobile_ui


func set_activity_controls(active: bool) -> void:
	if active != activity_controls:
		activity_controls = active
		set_walk_mode(walk_mode)


func toggle_quick_drawer(force_state: int = -1) -> bool:
	if force_state == 0:
		quick_open = false
	elif force_state == 1:
		quick_open = true
	else:
		quick_open = not quick_open
	if quick_drawer:
		quick_drawer.visible = quick_open
	return quick_open


func _make_glass_pill(txt: String, bg: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(124, 42)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(0.76, 0.86, 0.96, 0.22)
	st.set_border_width_all(1)
	st.set_corner_radius_all(18)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	var st_hi := st.duplicate() as StyleBoxFlat
	st_hi.bg_color = Color(bg.r + 0.05, bg.g + 0.07, bg.b + 0.10, minf(0.82, bg.a + 0.16))
	st_hi.border_color = Color(0.82, 0.90, 1.0, 0.36)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st_hi)
	b.add_theme_stylebox_override("pressed", st_hi)
	b.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0, 0.95))
	b.add_theme_font_size_override("font_size", 14)
	return b


func _make_load_bar() -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 5)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.12, 0.18, 0.62)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.24, 0.85, 0.56)
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


func toggle_perf_panel() -> bool:
	perf_visible = not perf_visible
	if perf_panel:
		perf_panel.visible = perf_visible
	return perf_visible


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_panel.visible = true
	toast_timer = 3.0


func get_layout_descriptors(vp_sz: Vector2) -> Array:
	return [
		{"id": "radar", "label": "雷达小地图", "default_pos": radar.position + radar.size * 0.5, "default_size": radar.size},
		{"id": "fps_pill", "label": "实时FPS胶囊", "default_pos": fps_pill.position + fps_pill.size * 0.5, "default_size": fps_pill.size},
	]


func apply_custom_layout(layout: Dictionary, vp_sz: Vector2) -> void:
	if layout.has("radar"):
		var e: Dictionary = layout["radar"]
		var sc: float = clampf(float(e.get("scale", 1.0)), 0.70, 1.50)
		var base_sz: float = 166.0 if (OS.has_feature("android") or OS.get_name() == "Android") else 174.0
		var sz := Vector2(base_sz, base_sz) * sc
		var c := Vector2(float(e.get("nx", 0.08)) * vp_sz.x, float(e.get("ny", 0.12)) * vp_sz.y)
		radar.set_anchors_preset(Control.PRESET_TOP_LEFT)
		radar.offset_left = clampf(c.x - sz.x * 0.5, 8.0, vp_sz.x - sz.x - 8.0)
		radar.offset_top = clampf(c.y - sz.y * 0.5, 8.0, vp_sz.y - sz.y - 8.0)
		radar.offset_right = radar.offset_left + sz.x
		radar.offset_bottom = radar.offset_top + sz.y
		radar.modulate.a = clampf(float(e.get("alpha", 0.95)), 0.25, 1.0)
	if layout.has("fps_pill"):
		var e2: Dictionary = layout["fps_pill"]
		var sc2: float = clampf(float(e2.get("scale", 1.0)), 0.70, 1.60)
		var sz2 := Vector2(228.0, 36.0) * sc2
		var c2 := Vector2(float(e2.get("nx", 0.22)) * vp_sz.x, float(e2.get("ny", 0.05)) * vp_sz.y)
		fps_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
		fps_pill.offset_left = clampf(c2.x - sz2.x * 0.5, 8.0, vp_sz.x - sz2.x - 8.0)
		fps_pill.offset_top = clampf(c2.y - sz2.y * 0.5, 8.0, vp_sz.y - sz2.y - 8.0)
		fps_pill.offset_right = fps_pill.offset_left + sz2.x
		fps_pill.offset_bottom = fps_pill.offset_top + sz2.y
		fps_pill.modulate.a = clampf(float(e2.get("alpha", 0.95)), 0.25, 1.0)


func update_hud(dt: float, _telemetry: String, prompt_text: String, player_pos: Vector3, yaw: float,
		landmarks: Array, discovered_cnt: int, show_crosshair: bool, perf: Dictionary = {},
		veh_pts: Array = [], has_m_target: bool = false, m_target: Vector3 = Vector3.ZERO, extra_markers: Array = []) -> void:
	crosshair.visible = show_crosshair and not walk_button.visible

	if prompt_text.is_empty():
		prompt_panel.visible = false
	else:
		prompt_panel.visible = true
		prompt_label.text = prompt_text

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0:
			toast_panel.visible = false

	radar_accum += dt
	if radar.visible and radar_accum >= 0.066:
		radar_accum = 0.0
		radar.update_state(player_pos, yaw, landmarks, discovered_cnt, veh_pts, has_m_target, m_target, extra_markers)

	if not perf.is_empty():
		var f_val: int = int(perf.get("fps", 60))
		var g_ms: float = float(perf.get("gpu_ms", 0.0))
		var c_ms: float = float(perf.get("cpu_ms", 0.0))
		var ms_show: float = maxf(g_ms, c_ms)
		if ms_show < 0.2:
			ms_show = 1000.0 / float(maxi(1, f_val))
		var soc_s: String = str(perf.get("soc", "GPU"))
		fps_pill_lbl.text = "%d FPS · %.0fms · %s" % [f_val, ms_show, soc_s]
		var dot_c := Color(0.24, 0.96, 0.58) if f_val >= 55 else (Color(1.0, 0.80, 0.24) if f_val >= 40 else Color(1.0, 0.34, 0.38))
		fps_dot.color = dot_c

		if perf_visible:
			var f1_val: int = int(perf.get("fps_1pct", 60))
			perf_fps_lbl.text = "FPS %d (1%%低 %d) · 渲染 %d%%" % [f_val, f1_val, int(perf.get("fsr_pct", 100))]
			perf_fps_lbl.add_theme_color_override("font_color", dot_c)
			var hist_raw: Variant = perf.get("history", PackedFloat32Array())
			if hist_raw is PackedFloat32Array:
				perf_sparkline.set_vals(hist_raw as PackedFloat32Array)

			var g_pct: int = int(perf.get("gpu_pct", 0))
			var g_temp: int = int(perf.get("gpu_temp", 0))
			perf_gpu_lbl.text = "GPU %d%% · %.1fms%s" % [g_pct, g_ms, (" · %d°C" % g_temp) if g_temp > 0 else ""]
			_update_bar(perf_gpu_bar, g_pct)

			var c_pct: int = int(perf.get("cpu_pct", 0))
			perf_cpu_lbl.text = "CPU %d%% · %.1fms" % [c_pct, c_ms]
			_update_bar(perf_cpu_bar, c_pct)

			perf_mem_lbl.text = "显存 %d/%dMB · DC %d" % [int(perf.get("vram_used", 0)), int(perf.get("vram_total", 4096)), int(perf.get("dc", 0))]


func update_gta_status(rpg: GtaRpgSystem, _radio_name: String) -> void:
	if not vc_box or rpg == null:
		return
	gta_cash_lbl.text = "$%06d  %s" % [rpg.cash, rpg.get_clock_str()]
	var stars_s: String = ""
	for i in range(5):
		stars_s += "★" if i < rpg.wanted_stars else "☆"
	gta_stars_lbl.text = stars_s
	var blink_on: bool = fmod(Time.get_ticks_msec() * 0.005, 1.0) > 0.4
	gta_stars_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.22) if (rpg.wanted_stars == 0 or blink_on) else Color(0.24, 0.64, 1.0))
	gta_hp_bar.value = rpg.health
	gta_st_bar.value = rpg.stamina


func _update_bar(pb: ProgressBar, pct: int) -> void:
	pb.value = clampf(float(pct), 0.0, 100.0)
	var fill := pb.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = Color(0.24, 0.88, 0.54) if pct < 68 else (Color(0.98, 0.74, 0.24) if pct < 90 else Color(0.96, 0.34, 0.34))


class RadarMapControl extends Control:
	var rects: Array[Rect2] = []
	var player_p := Vector3.ZERO
	var player_yaw: float = 0.0
	var lm_list: Array = []
	var disc_cnt: int = 0
	var veh_list: Array = []
	var has_m: bool = false
	var m_pos := Vector3.ZERO
	var vc_markers: Array = []

	func setup(blocks: Dictionary, origin_px: Vector2, m_per_px: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for key in blocks.keys():
			var blk: Dictionary = blocks[key]
			if String(blk.get("group", "")) == "X":
				continue
			var rc: Array = blk["rect"]
			var x0 := (float(rc[0]) - origin_px.x) * m_per_px
			var x1 := (float(rc[1]) - origin_px.x) * m_per_px
			var z0 := (float(rc[2]) - origin_px.y) * m_per_px
			var z1 := (float(rc[3]) - origin_px.y) * m_per_px
			rects.append(Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)))

	func update_state(pos: Vector3, yaw: float, lms: Array, d_cnt: int, v_pts: Array = [], hm: bool = false, mp: Vector3 = Vector3.ZERO, ex: Array = []) -> void:
		player_p = pos
		player_yaw = yaw
		lm_list = lms
		disc_cnt = d_cnt
		veh_list = v_pts
		has_m = hm
		m_pos = mp
		vc_markers = ex
		queue_redraw()

	func _draw() -> void:
		var ctr := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 4.0
		var map_scale := 0.36

		draw_circle(ctr, rad, Color(0.04, 0.09, 0.14, 0.78))
		draw_arc(ctr, rad, 0.0, TAU, 64, Color(0.32, 0.84, 1.0, 0.75), 2.5)

		for r in rects:
			var p0 := ctr + Vector2(r.position.x - player_p.x, r.position.y - player_p.z) * map_scale
			var sz := r.size * map_scale
			var center_rect := p0 + sz * 0.5
			if center_rect.distance_to(ctr) < rad - 4.0:
				draw_rect(Rect2(p0, sz), Color(0.58, 0.68, 0.76, 0.62), true)

		for lm in lm_list:
			var lp: Vector3 = lm["pos"]
			var d := Vector2(lp.x - player_p.x, lp.z - player_p.z) * map_scale
			if d.length() > rad - 7.0:
				d = d.normalized() * (rad - 7.0)
			var col := Color(1.0, 0.84, 0.28, 0.92) if bool(lm["found"]) else Color(0.75, 0.82, 0.88, 0.48)
			draw_circle(ctr + d, 3.0, col)

		for vp in veh_list:
			var vpos: Vector3 = vp["pos"]
			var vd := Vector2(vpos.x - player_p.x, vpos.z - player_p.z) * map_scale
			if vd.length() <= rad - 6.0:
				draw_rect(Rect2(ctr + vd - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.24, 0.92, 0.98, 0.92), true)

		for xm in vc_markers:
			var xp: Vector3 = xm["pos"]
			var kd: String = str(xm["kind"])
			var xd := Vector2(xp.x - player_p.x, xp.z - player_p.z) * map_scale
			if xd.length() > rad - 7.0:
				xd = xd.normalized() * (rad - 7.0)
			var mc := Color(1.0, 0.34, 0.78) if kd == "spray" else (Color(1.0, 0.86, 0.20) if kd == "prop_owned" else Color(0.22, 0.96, 0.54))
			draw_circle(ctr + xd, 4.4, mc)

		if has_m:
			var md := Vector2(m_pos.x - player_p.x, m_pos.z - player_p.z) * map_scale
			if md.length() > rad - 6.0:
				md = md.normalized() * (rad - 6.0)
			draw_line(ctr, ctr + md, Color(0.92, 0.36, 0.98, 0.65), 2.0)
			draw_circle(ctr + md, 5.2, Color(1.0, 0.55, 0.14, 0.95))

		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var left := fwd.rotated(-0.48) * 24.0
		var right := fwd.rotated(0.48) * 24.0
		draw_colored_polygon(PackedVector2Array([ctr, ctr + left, ctr + right]), Color(0.32, 0.85, 1.0, 0.24))
		draw_circle(ctr, 4.2, Color(0.25, 0.95, 0.65, 1.0))
		draw_line(ctr, ctr + fwd * 12.0, Color(1, 1, 1, 0.95), 2.0)

		var font := get_theme_default_font()
		draw_string(font, Vector2(0.0, size.y - 7.0), "探索 %d/12" % disc_cnt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.95, 0.92, 0.74))
