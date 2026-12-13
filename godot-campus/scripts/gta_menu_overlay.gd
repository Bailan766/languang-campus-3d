extends CanvasLayer
class_name GtaMenuOverlay

## Languang Campus v6.0.0 Control Center (8 Tabs):
##   1. GPS Map  2. Super Garage (8 Cars + Repaint)  3. Heroes & Companion  4. Vice City Empire & Stunts
##   5. Cheats & Lighting  6. Chip Optimization (Snapdragon / Dimensity / Kirin / PC)  7. Custom Key & Touch Layout  8. Settings & Pedals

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

var menu_open: bool = false
var panel: PanelContainer
var tab_bar: HBoxContainer
var content_vbox: VBoxContainer
var scroll: ScrollContainer
var current_tab: int = 0

var blocks_data: Dictionary = {}
var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673

var map_ctrl: InteractiveCampusMap
var stats_lbl: Label
var settings_values: Dictionary = {
	"ui_scale": 1.0, "master_volume": 1.0, "music_volume": 1.0, "sfx_volume": 1.0,
}
var _setting_sliders: Dictionary = {}
var _setting_labels: Dictionary = {}

var binder_ref: InputBinder
var vice_ref: ViceCitySystem
var perf_ref: PerfMonitor
var pedal_mode_enabled: bool = false
var rebinding_action_id: String = ""
var _key_buttons: Dictionary = {}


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


func setup_menu(p_blocks: Dictionary, p_orig: Vector2, p_mpp: float, p_binder: InputBinder = null, p_vice: ViceCitySystem = null, p_perf: PerfMonitor = null) -> void:
	layer = 30
	blocks_data = p_blocks
	origin_px = p_orig
	m_per_px = p_mpp
	binder_ref = p_binder
	vice_ref = p_vice
	perf_ref = p_perf

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 15

	panel = PanelContainer.new()
	panel.theme = th
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.12, 0.94)
	sb.border_color = Color(0.24, 0.82, 0.98, 0.80)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -480
	panel.offset_right = 480
	panel.offset_top = -290
	panel.offset_bottom = 290
	panel.visible = false
	add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var top_h := HBoxContainer.new()
	root_v.add_child(top_h)
	var title := Label.new()
	title.text = "蓝光中学 v6.0 · 罪恶都市控制中心"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.98, 0.48, 0.84))
	top_h.add_child(title)

	var btn_x := Button.new()
	btn_x.text = "✕ 返回校园"
	btn_x.custom_minimum_size = Vector2(110, 38)
	btn_x.pressed.connect(func() -> void: set_open(false))
	top_h.add_child(btn_x)

	var tab_scroll := ScrollContainer.new()
	tab_scroll.custom_minimum_size = Vector2(0, 46)
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(tab_scroll)

	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	tab_scroll.add_child(tab_bar)

	var tnames := [
		"1.GPS地图", "2.超级车库", "3.换装同伴", "4.罪城产业特技",
		"5.作弊码光影", "6.芯片稳60帧", "7.自定义键位", "8.设置踏板",
	]
	for i in range(tnames.size()):
		var tb := Button.new()
		tb.text = tnames[i]
		tb.add_theme_font_size_override("font_size", 14)
		var idx_c: int = i
		tb.pressed.connect(func() -> void: _switch_tab(idx_c))
		tab_bar.add_child(tb)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	content_vbox = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(content_vbox)

	_switch_tab(0)


func toggle_open() -> bool:
	set_open(not menu_open)
	return menu_open


func set_open(open: bool) -> void:
	menu_open = open
	rebinding_action_id = ""
	if panel:
		panel.visible = open
	if open:
		_switch_tab(current_tab)
	else:
		close_requested.emit()


func update_stats_text(rpg: GtaRpgSystem, p_pos: Vector3, veh_pts: Array) -> void:
	if map_ctrl:
		map_ctrl.player_pos = p_pos
		map_ctrl.veh_pts = veh_pts
		map_ctrl.queue_redraw()
	if stats_lbl and rpg:
		var own_cnt: int = vice_ref.get_owned_property_count() if vice_ref else 0
		var jade_cnt: int = vice_ref.collected_jade.size() if vice_ref else 0
		stats_lbl.text = "现金 $%d | 声望 %d | 校徽 %d/20 | 绿玉 %d/15 | 产业 %d/4 | 最佳漂移 %d分" % [
			rpg.cash, rpg.respect, rpg.collected_crests.size(), jade_cnt, own_cnt, rpg.best_drift_pts
		]


func _switch_tab(idx: int) -> void:
	current_tab = idx
	rebinding_action_id = ""
	for c in content_vbox.get_children():
		c.queue_free()

	if idx == 0:
		stats_lbl = Label.new()
		stats_lbl.text = "点击下方校园总览大地图任意位置设置紫色 GPS 导航信标！"
		stats_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		content_vbox.add_child(stats_lbl)
		map_ctrl = InteractiveCampusMap.new()
		map_ctrl.setup_blocks(blocks_data, origin_px, m_per_px)
		map_ctrl.custom_minimum_size = Vector2(860, 380)
		map_ctrl.clicked_world.connect(func(wp: Vector3) -> void: gps_waypoint_set.emit(wp))
		content_vbox.add_child(map_ctrl)

	elif idx == 1:
		var lbl := Label.new()
		lbl.text = "点击任意座驾立即在身前空投召唤，或直接换上罪恶都市霓虹清漆："
		content_vbox.add_child(lbl)
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 8)
		content_vbox.add_child(g)
		for vi in range(VehicleSystem.VEHICLE_SPECS.size()):
			var sp: Dictionary = VehicleSystem.VEHICLE_SPECS[vi]
			var b := Button.new()
			b.text = "召唤: %s (极速 %d KM/H)" % [str(sp["name"]), int(float(sp["max_spd"]) * 3.6)]
			b.custom_minimum_size = Vector2(410, 48)
			var idx_v: int = vi
			b.pressed.connect(func() -> void:
				spawn_vehicle_requested.emit(idx_v)
				set_open(false)
			)
			g.add_child(b)

		var p_lbl := Label.new()
		p_lbl.text = "一键车身改色清漆（也可以直接开车进校门旁 Pay 'n' Spray 免费改色+消星）："
		content_vbox.add_child(p_lbl)
		var pg := GridContainer.new()
		pg.columns = 4
		pg.add_theme_constant_override("h_separation", 8)
		pg.add_theme_constant_override("v_separation", 8)
		content_vbox.add_child(pg)
		for pi in range(ViceCitySystem.VICE_PAINTS.size()):
			var pt: Dictionary = ViceCitySystem.VICE_PAINTS[pi]
			var pb := Button.new()
			pb.text = str(pt["name"])
			pb.custom_minimum_size = Vector2(195, 40)
			var p_idx: int = pi
			pb.pressed.connect(func() -> void: repaint_vehicle_requested.emit(p_idx))
			pg.add_child(pb)

	elif idx == 2:
		var lbl := Label.new()
		lbl.text = "切换 5 款高精度 3D 主角形象（含新增汤米夏威夷花衬衫！换装同时消除通缉）："
		content_vbox.add_child(lbl)
		for hi in range(CharacterVisual.HERO_NAMES.size()):
			var b := Button.new()
			b.text = "换装: %s" % CharacterVisual.HERO_NAMES[hi]
			b.custom_minimum_size = Vector2(560, 48)
			var h_idx: int = hi
			b.pressed.connect(func() -> void:
				select_hero_requested.emit(h_idx)
				set_open(false)
			)
			content_vbox.add_child(b)
		var bc := Button.new()
		bc.text = "召唤 / 解散 AI 校园同伴（上车会自动坐进副驾）"
		bc.custom_minimum_size = Vector2(560, 48)
		bc.pressed.connect(func() -> void:
			toggle_companion_requested.emit()
			set_open(false)
		)
		content_vbox.add_child(bc)

	elif idx == 3:
		_build_vice_tab()

	elif idx == 4:
		_build_cheats_lighting_tab()

	elif idx == 5:
		_build_soc_perf_tab()

	elif idx == 6:
		_build_controls_tab()

	elif idx == 7:
		_build_settings_tab()


func _build_vice_tab() -> void:
	var btn_vm := Button.new()
	var is_vm: bool = vice_ref.vice_mode_enabled if vice_ref else false
	btn_vm.text = "一键切换「罪恶都市 1986 霓虹棕榈氛围」 · 当前: %s" % ("已开启" if is_vm else "写实原版")
	btn_vm.custom_minimum_size = Vector2(780, 50)
	btn_vm.pressed.connect(func() -> void:
		toggle_vice_mode_requested.emit()
		set_open(false)
	)
	content_vbox.add_child(btn_vm)

	var p_hdr := Label.new()
	p_hdr.text = "校园商业帝国（4大可购产业 — 前往门口绿标购买，或每分钟自动累计可收租 $）："
	content_vbox.add_child(p_hdr)
	if vice_ref:
		for pr in vice_ref.properties:
			var row := Label.new()
			var own_s: String = "【已拥有 · 待收租 $%d】" % int(pr["stored_cash"]) if bool(pr["owned"]) else "【待售 $%d · 前往门口按交互购置】" % int(pr["price"])
			row.text = "• %s  —  每分钟收益 $%d  %s" % [str(pr["name"]), int(pr["income"]), own_s]
			row.add_theme_color_override("font_color", Color(0.28, 0.96, 0.62) if bool(pr["owned"]) else Color(0.92, 0.94, 0.98))
			content_vbox.add_child(row)

	var s_hdr := Label.new()
	s_hdr.text = "玩法速览：校门旁 Pay 'n' Spray 进库改色消5星 | 全校6座特技飞跃跳台(0.48x慢镜) | 15尊绿玉雕像 | 4座电话亭支线"
	s_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	content_vbox.add_child(s_hdr)


func _build_cheats_lighting_tab() -> void:
	var l_lbl := Label.new()
	l_lbl.text = "6 套全景天空写实 & 罪恶都市光影时段："
	content_vbox.add_child(l_lbl)
	var lg := GridContainer.new()
	lg.columns = 3
	lg.add_theme_constant_override("h_separation", 8)
	lg.add_theme_constant_override("v_separation", 8)
	content_vbox.add_child(lg)
	var l_names := ["0. 写实晴空云层(默认)", "1. 阴天自然柔光", "2. 真实金色落日", "3. 晚自习实景夜", "4. 罪城1986霓虹夕阳", "5. 罪城1986霓虹夜"]
	for li in range(l_names.size()):
		var b := Button.new()
		b.text = l_names[li]
		b.custom_minimum_size = Vector2(265, 42)
		var lidx: int = li
		b.pressed.connect(func() -> void:
			toggle_lighting_requested.emit(lidx)
			set_open(false)
		)
		lg.add_child(b)

	var c_lbl := Label.new()
	c_lbl.text = "圣安地列斯 & 罪恶都市经典作弊码："
	content_vbox.add_child(c_lbl)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	content_vbox.add_child(g)
	var cheats := [
		["HESOYAM (+$1000 & 满血)", "hesoyam"],
		["ASPIRINE (满血 + 100护甲)", "aspirine"],
		["LEAVEMEALONE (秒清通缉星)", "leavemealone"],
		["PANZER (空投罪城 Infernus 超跑)", "panzer"],
		["SPEEDFREAK (无限氮气开关)", "inf_nitro"],
		["KANGAROO (超级跳跃开关)", "super_jump"],
		["SEAWAYS (1.65x 超级漂移倍率)", "seaways"],
		["ONSPEED (1.28x 狂飙流速)", "onspeed"],
		["BIGBANG (霓虹烟花盛典)", "bigbang"],
		["24小时动态昼夜流转开关", "clock_flow"],
	]
	for ch in cheats:
		var b := Button.new()
		b.text = str(ch[0])
		b.custom_minimum_size = Vector2(400, 44)
		var cid: String = str(ch[1])
		b.pressed.connect(func() -> void: cheat_action_requested.emit(cid))
		g.add_child(b)


func _build_soc_perf_tab() -> void:
	var chip_txt: String = perf_ref.soc_label if perf_ref else "自动侦测"
	var raw_txt: String = perf_ref.adapter_raw if perf_ref else ""
	var hdr := Label.new()
	hdr.text = "当前自动识别 GPU 架构: %s (%s) — 已自动应用专属 TBDR 带宽与阴影优化!" % [chip_txt, raw_txt]
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.add_theme_color_override("font_color", Color(0.32, 0.94, 1.0))
	content_vbox.add_child(hdr)

	var quals := [
		"档位0: 智能稳60帧 (按骁龙/天玑/麒麟自动适配动态分辨率)",
		"档位1: 旗舰写真全开 (最高清晰度 + 全特效)",
		"档位2: 天玑/麒麟极速满帧模式 (低过载稳帧防发热降频)"
	]
	for qi in range(quals.size()):
		var b := Button.new()
		b.text = quals[qi]
		b.custom_minimum_size = Vector2(740, 46)
		var qidx: int = qi
		b.pressed.connect(func() -> void:
			toggle_quality_requested.emit(qidx)
			set_open(false)
		)
		content_vbox.add_child(b)

	var cap_row := HBoxContainer.new()
	cap_row.add_theme_constant_override("separation", 10)
	content_vbox.add_child(cap_row)
	var cl := Label.new()
	cl.text = "目标帧率上限："
	cap_row.add_child(cl)
	for ci in [[0, "30 FPS 省电"], [1, "60 FPS 稳帧(推荐)"], [2, "120 FPS 高刷"]]:
		var cb := Button.new()
		cb.text = str(ci[1])
		cb.custom_minimum_size = Vector2(160, 42)
		var cap_v: int = int(ci[0])
		cb.pressed.connect(func() -> void: fps_cap_changed.emit(cap_v))
		cap_row.add_child(cb)

	var compat_chk := CheckButton.new()
	compat_chk.text = "老款中端天玑/麒麟「极速降载兼容模式」(70%分辨率 + 精简粒子阴影)"
	compat_chk.button_pressed = perf_ref.compat_fast_mode if perf_ref else false
	compat_chk.toggled.connect(func(on: bool) -> void: compat_mode_toggled.emit(on))
	content_vbox.add_child(compat_chk)


func _build_controls_tab() -> void:
	var btn_drag := Button.new()
	btn_drag.text = "打开「手机端可视化拖拽改键布局器」（任意拖动按键 / 调大小 / 改透明度 / 4套预设）"
	btn_drag.custom_minimum_size = Vector2(820, 52)
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color(0.14, 0.42, 0.68, 0.94)
	d_sb.set_corner_radius_all(12)
	btn_drag.add_theme_stylebox_override("normal", d_sb)
	btn_drag.pressed.connect(func() -> void:
		set_open(false)
		open_touch_editor_requested.emit()
	)
	content_vbox.add_child(btn_drag)

	var pc_hdr := Label.new()
	pc_hdr.text = "PC 键盘自定义改键（点击右侧按钮后按下新键即可重绑并自动防冲突交换，ESC 取消）："
	content_vbox.add_child(pc_hdr)

	_key_buttons.clear()
	if binder_ref:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 6)
		content_vbox.add_child(g)
		for entry in InputBinder.ACTION_ORDER:
			var aid: String = str(entry["id"])
			var row := HBoxContainer.new()
			row.custom_minimum_size = Vector2(410, 38)
			var l := Label.new()
			l.text = str(entry["label"])
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var kb := Button.new()
			kb.custom_minimum_size = Vector2(126, 36)
			kb.text = binder_ref.get_key_name(binder_ref.get_keycode(aid))
			kb.pressed.connect(func() -> void:
				rebinding_action_id = aid
				kb.text = "请按键..."
			)
			row.add_child(kb)
			_key_buttons[aid] = kb
			g.add_child(row)

		var btn_rst := Button.new()
		btn_rst.text = "恢复全部 PC 默认按键"
		btn_rst.custom_minimum_size = Vector2(260, 42)
		btn_rst.pressed.connect(func() -> void:
			binder_ref.reset_pc_defaults(true)
			_build_controls_tab_refresh()
		)
		content_vbox.add_child(btn_rst)


func _build_controls_tab_refresh() -> void:
	_switch_tab(6)


func _input(event: InputEvent) -> void:
	if not menu_open or rebinding_action_id.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ek := event as InputEventKey
		if ek.keycode != KEY_ESCAPE and binder_ref:
			binder_ref.rebind_key(rebinding_action_id, ek.keycode)
		rebinding_action_id = ""
		_switch_tab(6)
		get_viewport().set_input_as_handled()


func _build_settings_tab() -> void:
	_setting_sliders.clear()
	_setting_labels.clear()
	var pedal_chk := CheckButton.new()
	pedal_chk.text = "Veloce 赛车手游驾车双踏板模式（左转向按键 + 右油门/刹车双踏板，可双按烧胎弹射）"
	pedal_chk.button_pressed = pedal_mode_enabled
	pedal_chk.toggled.connect(func(on: bool) -> void:
		pedal_mode_enabled = on
		pedal_mode_toggled.emit(on)
	)
	content_vbox.add_child(pedal_chk)

	var tip := Label.new()
	tip.text = "全局缩放与音频总线（实时生效并自动持久化保存）："
	content_vbox.add_child(tip)
	_add_setting_slider("ui_scale", "全局 UI 缩放（按键 / 摇杆）", 0.7, 1.6, 0.05)
	_add_setting_slider("master_volume", "主音量", 0.0, 1.0, 0.01)
	_add_setting_slider("music_volume", "车载 FM 电台音量", 0.0, 1.0, 0.01)
	_add_setting_slider("sfx_volume", "环境 / 引擎 / 提示音效", 0.0, 1.0, 0.01)
	var btn_reset := Button.new()
	btn_reset.text = "恢复默认设置（UI 1.00x / 音量 100%）"
	btn_reset.custom_minimum_size = Vector2(360, 44)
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
	lbl.custom_minimum_size = Vector2(280, 40)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size = Vector2(320, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.set_value_no_signal(float(settings_values.get(key, 1.0)))
	row.add_child(slider)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(72, 40)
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
