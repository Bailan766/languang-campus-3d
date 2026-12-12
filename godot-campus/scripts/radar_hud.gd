extends CanvasLayer
class_name RadarHud

## CS2-style Top Telemetry + Top-Right Circular Radar Minimap + Contextual [E] Prompt + Photo Mode Overlay + Toast.

signal spawn_selected(idx: int)

var ui_theme: Theme
var crosshair: ColorRect
var top_bar: PanelContainer
var bot_bar: PanelContainer
var top_label: Label
var sub_label: Label
var aerial_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_panel: PanelContainer
var toast_label: Label
var toast_timer: float = 0.0
var spawn_opt: OptionButton
var radar: RadarMapControl


func setup(spawns: Array, blocks: Dictionary, origin_px: Vector2, m_per_px: float) -> void:
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	ui_theme = Theme.new()
	ui_theme.default_font = cjk_font
	ui_theme.default_font_size = 14

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.13, 0.19, 0.78)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7

	# Center 1P dot crosshair
	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.76)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-2, -2)
	add_child(crosshair)

	# Top telemetry bar (leaves room on right for circular radar)
	top_bar = PanelContainer.new()
	top_bar.theme = ui_theme
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_right = -212
	top_bar.offset_top = 12
	top_bar.add_theme_stylebox_override("panel", sb)
	add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(hbox)

	spawn_opt = OptionButton.new()
	for s in spawns:
		spawn_opt.add_item(s["name"])
	spawn_opt.item_selected.connect(func(idx: int): spawn_selected.emit(idx))
	hbox.add_child(spawn_opt)

	top_label = Label.new()
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(top_label)

	# Bottom shortcut hint & aerial status bar
	bot_bar = PanelContainer.new()
	bot_bar.theme = ui_theme
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_left = 14
	bot_bar.offset_right = -14
	bot_bar.offset_bottom = -12
	bot_bar.offset_top = -50
	bot_bar.add_theme_stylebox_override("panel", sb)
	add_child(bot_bar)

	var bv := HBoxContainer.new()
	bot_bar.add_child(bv)
	sub_label = Label.new()
	sub_label.text = "WASD走 · B手感 · T四时段含夜景 · R雨天 · K秋叶 · E开门/投篮 · P拍照 · F航拍校验 · O卷帘 · C人称 · V飞行"
	sub_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(sub_label)

	aerial_label = Label.new()
	aerial_label.visible = false
	bv.add_child(aerial_label)

	# Contextual [E] interaction prompt centered above bottom bar
	prompt_panel = PanelContainer.new()
	prompt_panel.theme = ui_theme
	prompt_panel.visible = false
	var psb := sb.duplicate()
	psb.bg_color = Color(0.08, 0.22, 0.30, 0.88)
	prompt_panel.add_theme_stylebox_override("panel", psb)
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -190
	prompt_panel.offset_right = 190
	prompt_panel.offset_bottom = -64
	prompt_panel.offset_top = -102
	add_child(prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_label)

	# Landmark discovery toast
	toast_panel = PanelContainer.new()
	toast_panel.theme = ui_theme
	toast_panel.visible = false
	var tsb := sb.duplicate()
	tsb.bg_color = Color(0.16, 0.14, 0.05, 0.90)
	tsb.border_width_left = 2
	tsb.border_width_top = 2
	tsb.border_width_right = 2
	tsb.border_width_bottom = 2
	tsb.border_color = Color(0.92, 0.76, 0.30, 0.95)
	toast_panel.add_theme_stylebox_override("panel", tsb)
	toast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_panel.offset_right = -212
	toast_panel.offset_left = -520
	toast_panel.offset_top = 64
	toast_panel.offset_bottom = 102
	add_child(toast_panel)

	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	toast_panel.add_child(toast_label)

	# Top-right circular CS2 Radar Minimap
	radar = RadarMapControl.new()
	radar.theme = ui_theme
	radar.setup(blocks, origin_px, m_per_px)
	radar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	radar.offset_right = -14
	radar.offset_left = -196
	radar.offset_top = 12
	radar.offset_bottom = 194
	add_child(radar)


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_panel.visible = true
	toast_timer = 3.2


func update_hud(dt: float, telemetry: String, prompt_text: String, player_pos: Vector3, yaw: float,
		landmarks: Array, discovered_cnt: int, show_crosshair: bool) -> void:
	top_label.text = telemetry
	crosshair.visible = show_crosshair

	if prompt_text.is_empty():
		prompt_panel.visible = false
	else:
		prompt_panel.visible = true
		prompt_label.text = prompt_text

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0:
			toast_panel.visible = false

	radar.update_state(player_pos, yaw, landmarks, discovered_cnt)


class RadarMapControl extends Control:
	var rects: Array[Rect2] = []
	var player_p := Vector3.ZERO
	var player_yaw: float = 0.0
	var lm_list: Array = []
	var disc_cnt: int = 0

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

	func update_state(pos: Vector3, yaw: float, lms: Array, d_cnt: int) -> void:
		player_p = pos
		player_yaw = yaw
		lm_list = lms
		disc_cnt = d_cnt
		queue_redraw()

	func _draw() -> void:
		var ctr := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 4.0
		var map_scale := 0.38  # 1m -> 0.38 px (~220m radius shown)

		# Translucent radar disc + outer ring
		draw_circle(ctr, rad, Color(0.05, 0.11, 0.16, 0.78))
		draw_arc(ctr, rad, 0.0, TAU, 64, Color(0.35, 0.72, 0.88, 0.72), 2.0)

		# Draw rotating or north-up? North-up (clear orientation on campus!) with clipped bounds
		for r in rects:
			var p0 := ctr + Vector2(r.position.x - player_p.x, r.position.y - player_p.z) * map_scale
			var sz := r.size * map_scale
			var center_rect := p0 + sz * 0.5
			if center_rect.distance_to(ctr) < rad - 4.0:
				draw_rect(Rect2(p0, sz), Color(0.58, 0.66, 0.72, 0.65), true)

		# 12 Landmarks (gold if discovered, gray otherwise)
		for lm in lm_list:
			var lp: Vector3 = lm["pos"]
			var d := Vector2(lp.x - player_p.x, lp.z - player_p.z) * map_scale
			if d.length() > rad - 7.0:
				d = d.normalized() * (rad - 7.0)
			var col := Color(1.0, 0.84, 0.28, 0.95) if lm["found"] else Color(0.75, 0.82, 0.88, 0.55)
			draw_circle(ctr + d, 3.2, col)

		# Player FOV cone & direction arrow
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var left := fwd.rotated(-0.48) * 26.0
		var right := fwd.rotated(0.48) * 26.0
		draw_colored_polygon(PackedVector2Array([ctr, ctr + left, ctr + right]), Color(0.32, 0.85, 1.0, 0.22))
		draw_circle(ctr, 4.2, Color(0.25, 0.95, 0.65, 1.0))
		draw_line(ctr, ctr + fwd * 12.0, Color(1, 1, 1, 0.95), 2.0)

		# Discovery badge bottom of radar (uses ui_theme CJK SystemFont)
		var font := get_theme_default_font()
		draw_string(font, Vector2(0.0, size.y - 8.0), "探索 %d/12" % disc_cnt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.95, 0.92, 0.74))
