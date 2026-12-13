extends CanvasLayer
class_name MobileTouchHud

## Veloce × GTA Oversized Ergonomic 4-Button Mobile HUD + Dual-Pedal Driving + Speedometer (v6.0.0).
## ZERO top button clutter! Only Left Floating Joystick / Steer Pads + Right 4 Big Circular Buttons.
## Supports full per-button drag/scale/opacity customization via UiLayoutEditor.

signal interact_pressed
signal horn_pressed
signal perspective_pressed
signal vehicle_cam_pressed

var active_enabled: bool = false
var driving_pedal_mode: bool = false
var joy_finger_id: int = -1
var look_finger_id: int = -1
var joy_center := Vector2(190.0, 860.0)
var base_joy_radius: float = 148.0
var joy_radius: float = 148.0
var joy_vec := Vector2.ZERO
var joy_custom_norm := Vector2(-1.0, -1.0)
var joy_scale: float = 1.0
var joy_alpha: float = 0.90
var look_delta_accum := Vector2.ZERO
var jump_held: bool = false
var nitro_held: bool = false
var pedal_gas_held: bool = false
var pedal_brake_held: bool = false
var pad_left_held: bool = false
var pad_right_held: bool = false

var root_ctrl: Control
var joy_drawer: Control
var speed_panel: Button
var speed_lbl: Label
var rpm_bar: ProgressBar

var btn_interact: Button
var btn_jump: Button
var btn_nitro: Button
var btn_cam: Button
var btn_steer_l: Button
var btn_steer_r: Button
var btn_pedal_gas: Button
var btn_pedal_brake: Button

var all_buttons: Array[Button] = []
var button_ids: Dictionary = {}  # String id -> Button
var _base_specs: Dictionary = {} # String id -> {pos_from_br: Vector2, size: Vector2, fsz: int}
var ui_scale: float = 1.0
var custom_layout: Dictionary = {}
var _is_driving_cache: bool = false


class JoystickPad extends Control:
	var hud_ref: MobileTouchHud

	func _draw() -> void:
		if not hud_ref or not hud_ref.active_enabled:
			return
		if hud_ref._is_driving_cache and hud_ref.driving_pedal_mode:
			return
		var c: Vector2 = hud_ref.joy_center
		var r: float = hud_ref.joy_radius
		var a: float = hud_ref.joy_alpha
		draw_circle(c, r, Color(0.05, 0.09, 0.15, 0.34 * a))
		draw_arc(c, r, 0.0, TAU, 48, Color(0.32, 0.88, 1.0, 0.72 * a), 3.0, true)
		draw_arc(c, r * 0.85, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.18 * a), 1.5, true)
		var knob: Vector2 = c + hud_ref.joy_vec * (r * 0.70)
		var knob_r: float = 46.0 * hud_ref.ui_scale * hud_ref.joy_scale
		draw_circle(knob, knob_r, Color(0.90, 0.97, 1.0, 0.82 * a))
		draw_arc(knob, knob_r, 0.0, TAU, 32, Color(0.24, 0.86, 1.0, 0.96 * a), 3.0, true)


func _ready() -> void:
	layer = 20
	active_enabled = OS.has_feature("android") or OS.get_name() == "Android"

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])

	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	joy_drawer = JoystickPad.new()
	joy_drawer.hud_ref = self
	joy_drawer.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(joy_drawer)

	# Veloce Bottom-Center Frosted Speedometer + RPM Bar (tap while driving to switch 5 car cameras!)
	speed_panel = Button.new()
	speed_panel.focus_mode = Control.FOCUS_NONE
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(0.04, 0.08, 0.14, 0.78)
	sp_st.border_color = Color(0.26, 0.86, 1.0, 0.72)
	sp_st.set_border_width_all(2)
	sp_st.set_corner_radius_all(16)
	sp_st.set_content_margin_all(10)
	speed_panel.add_theme_stylebox_override("normal", sp_st)
	speed_panel.add_theme_stylebox_override("hover", sp_st)
	speed_panel.add_theme_stylebox_override("pressed", sp_st)
	speed_panel.anchor_left = 0.5
	speed_panel.anchor_right = 0.5
	speed_panel.anchor_top = 1.0
	speed_panel.anchor_bottom = 1.0
	speed_panel.offset_left = -165
	speed_panel.offset_right = 165
	speed_panel.offset_top = -98
	speed_panel.offset_bottom = -16
	speed_panel.visible = false
	speed_panel.pressed.connect(func() -> void: vehicle_cam_pressed.emit())
	add_child(speed_panel)

	var sp_vb := VBoxContainer.new()
	sp_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	sp_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	sp_vb.add_theme_constant_override("separation", 4)
	speed_panel.add_child(sp_vb)

	speed_lbl = Label.new()
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_lbl.add_theme_font_override("font", font)
	speed_lbl.add_theme_font_size_override("font_size", 21)
	speed_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_vb.add_child(speed_lbl)

	rpm_bar = ProgressBar.new()
	rpm_bar.min_value = 0.0
	rpm_bar.max_value = 100.0
	rpm_bar.show_percentage = false
	rpm_bar.custom_minimum_size = Vector2(280, 6)
	rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rbg := StyleBoxFlat.new()
	rbg.bg_color = Color(0.10, 0.14, 0.22, 0.85)
	rbg.set_corner_radius_all(3)
	var rfl := StyleBoxFlat.new()
	rfl.bg_color = Color(0.24, 0.94, 0.98)
	rfl.set_corner_radius_all(3)
	rpm_bar.add_theme_stylebox_override("background", rbg)
	rpm_bar.add_theme_stylebox_override("fill", rfl)
	sp_vb.add_child(rpm_bar)

	# ZONE 4 (Bottom-Right): ONLY 4 Oversized Ergonomic Thumb-Arc Circular Buttons!
	btn_interact = _make_circle_btn("btn_interact", "互动", font, Vector2(-214, -214), Vector2(164, 164), Color(0.96, 0.62, 0.14, 0.86), 28)
	btn_interact.button_down.connect(func() -> void: interact_pressed.emit())

	btn_jump = _make_circle_btn("btn_jump", "跳跃", font, Vector2(-382, -168), Vector2(142, 142), Color(0.20, 0.78, 0.48, 0.84), 25)
	btn_jump.button_down.connect(func() -> void: jump_held = true)
	btn_jump.button_up.connect(func() -> void: jump_held = false)

	btn_nitro = _make_circle_btn("btn_nitro", "冲刺", font, Vector2(-362, -338), Vector2(132, 132), Color(0.14, 0.74, 0.96, 0.84), 23)
	btn_nitro.button_down.connect(func() -> void: nitro_held = true)
	btn_nitro.button_up.connect(func() -> void: nitro_held = false)

	btn_cam = _make_circle_btn("btn_cam", "视角", font, Vector2(-176, -372), Vector2(118, 118), Color(0.32, 0.42, 0.72, 0.82), 21)
	btn_cam.button_down.connect(func() -> void:
		if _is_driving_cache:
			horn_pressed.emit()
		else:
			perspective_pressed.emit()
	)

	# Veloce Optional Driving Dual-Pedal Controls (visible only when driving + pedal mode ON)
	btn_steer_l = _make_rect_pad("steer_left", "◀", font, true, Vector2(46, -210), Vector2(136, 136), Color(0.10, 0.18, 0.28, 0.76), 34)
	btn_steer_l.button_down.connect(func() -> void: pad_left_held = true)
	btn_steer_l.button_up.connect(func() -> void: pad_left_held = false)

	btn_steer_r = _make_rect_pad("steer_right", "▶", font, true, Vector2(204, -210), Vector2(136, 136), Color(0.10, 0.18, 0.28, 0.76), 34)
	btn_steer_r.button_down.connect(func() -> void: pad_right_held = true)
	btn_steer_r.button_up.connect(func() -> void: pad_right_held = false)

	btn_pedal_brake = _make_rect_pad("pedal_brake", "刹车/烧胎", font, false, Vector2(-396, -210), Vector2(142, 146), Color(0.82, 0.22, 0.26, 0.80), 22)
	btn_pedal_brake.button_down.connect(func() -> void: pedal_brake_held = true)
	btn_pedal_brake.button_up.connect(func() -> void: pedal_brake_held = false)

	btn_pedal_gas = _make_rect_pad("pedal_gas", "油门", font, false, Vector2(-224, -242), Vector2(168, 184), Color(0.18, 0.76, 0.46, 0.82), 28)
	btn_pedal_gas.button_down.connect(func() -> void: pedal_gas_held = true)
	btn_pedal_gas.button_up.connect(func() -> void: pedal_gas_held = false)

	_sync_visibility()
	apply_ui_scale(ui_scale)


func _make_circle_btn(bid: String, text: String, font: Font, br_off: Vector2, sz: Vector2, bg_col: Color, fsz: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = br_off.x
	b.offset_top = br_off.y
	b.offset_right = br_off.x + sz.x
	b.offset_bottom = br_off.y + sz.y
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color(1.0, 1.0, 1.0, 0.62)
	st.set_border_width_all(2)
	st.set_corner_radius_all(999)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	var pst := st.duplicate() as StyleBoxFlat
	pst.bg_color = bg_col.lightened(0.18)
	b.add_theme_stylebox_override("pressed", pst)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fsz)
	b.button_down.connect(func() -> void: b.scale = Vector2(0.92, 0.92))
	b.button_up.connect(func() -> void: b.scale = Vector2.ONE)
	b.pivot_offset = sz * 0.5
	root_ctrl.add_child(b)
	all_buttons.append(b)
	button_ids[bid] = b
	_base_specs[bid] = {"ol": b.offset_left, "ot": b.offset_top, "orr": b.offset_right, "ob": b.offset_bottom, "sz": sz, "fsz": fsz}
	return b


func _make_rect_pad(bid: String, text: String, font: Font, left_anchor: bool, off: Vector2, sz: Vector2, bg_col: Color, fsz: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 0.0 if left_anchor else 1.0
	b.anchor_right = 0.0 if left_anchor else 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = off.x
	b.offset_top = off.y
	b.offset_right = off.x + sz.x
	b.offset_bottom = off.y + sz.y
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color(0.45, 0.90, 1.0, 0.65)
	st.set_border_width_all(2)
	st.set_corner_radius_all(22)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fsz)
	b.visible = false
	root_ctrl.add_child(b)
	all_buttons.append(b)
	button_ids[bid] = b
	_base_specs[bid] = {"ol": b.offset_left, "ot": b.offset_top, "orr": b.offset_right, "ob": b.offset_bottom, "sz": sz, "fsz": fsz}
	return b


func apply_ui_scale(new_scale: float) -> void:
	ui_scale = clampf(new_scale, 0.70, 1.60)
	joy_radius = base_joy_radius * ui_scale * joy_scale
	if custom_layout.is_empty():
		for bid in button_ids.keys():
			var b: Button = button_ids[bid] as Button
			var spec: Dictionary = _base_specs[bid]
			b.offset_left = float(spec["ol"]) * ui_scale
			b.offset_top = float(spec["ot"]) * ui_scale
			b.offset_right = float(spec["orr"]) * ui_scale
			b.offset_bottom = float(spec["ob"]) * ui_scale
			b.pivot_offset = (spec["sz"] as Vector2) * ui_scale * 0.5
			b.add_theme_font_size_override("font_size", int(round(float(spec["fsz"]) * ui_scale)))
	else:
		apply_custom_layout(custom_layout, driving_pedal_mode)
	if joy_drawer:
		joy_drawer.queue_redraw()


func get_layout_descriptors(vp_sz: Vector2) -> Array:
	var out: Array = [
		{"id": "joystick", "label": "左侧移动摇杆", "default_pos": joy_center, "default_size": Vector2(base_joy_radius * 2.0, base_joy_radius * 2.0)},
	]
	var labels := {
		"btn_interact": "主交互(上车/买)",
		"btn_jump": "跳跃 / 漂移",
		"btn_nitro": "冲刺 / 氮气",
		"btn_cam": "视角 / 鸣笛",
		"steer_left": "踏板左转◀",
		"steer_right": "踏板右转▶",
		"pedal_gas": "油门踏板",
		"pedal_brake": "刹车/烧胎",
	}
	for bid in button_ids.keys():
		var b: Button = button_ids[bid] as Button
		var spec: Dictionary = _base_specs[bid]
		out.append({
			"id": bid,
			"label": str(labels.get(bid, bid)),
			"default_pos": b.position + b.size * 0.5,
			"default_size": spec["sz"],
		})
	return out


func apply_custom_layout(layout: Dictionary, pedal_mode: bool) -> void:
	custom_layout = layout.duplicate(true)
	driving_pedal_mode = pedal_mode
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	if vp_sz.x <= 1.0:
		vp_sz = Vector2(1920, 1080)

	if layout.has("joystick"):
		var je: Dictionary = layout["joystick"]
		joy_custom_norm = Vector2(float(je.get("nx", 0.13)), float(je.get("ny", 0.80)))
		joy_scale = clampf(float(je.get("scale", 1.0)), 0.70, 1.80)
		joy_alpha = clampf(float(je.get("alpha", 0.90)), 0.25, 1.0)
		joy_radius = base_joy_radius * ui_scale * joy_scale

	for bid in button_ids.keys():
		if not layout.has(bid):
			continue
		var entry: Dictionary = layout[bid]
		var b: Button = button_ids[bid] as Button
		var spec: Dictionary = _base_specs[bid]
		var sc: float = clampf(float(entry.get("scale", 1.0)), 0.70, 1.80) * ui_scale
		var al: float = clampf(float(entry.get("alpha", 0.90)), 0.25, 1.0)
		var sz: Vector2 = (spec["sz"] as Vector2) * sc
		var c := Vector2(float(entry.get("nx", 0.85)) * vp_sz.x, float(entry.get("ny", 0.75)) * vp_sz.y)
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.offset_left = clampf(c.x - sz.x * 0.5, 8.0, vp_sz.x - sz.x - 8.0)
		b.offset_top = clampf(c.y - sz.y * 0.5, 8.0, vp_sz.y - sz.y - 8.0)
		b.offset_right = b.offset_left + sz.x
		b.offset_bottom = b.offset_top + sz.y
		b.pivot_offset = sz * 0.5
		b.modulate.a = al
		b.add_theme_font_size_override("font_size", int(round(float(spec["fsz"]) * sc)))
	_sync_visibility()


func toggle_enabled() -> bool:
	active_enabled = not active_enabled
	joy_finger_id = -1
	look_finger_id = -1
	joy_vec = Vector2.ZERO
	jump_held = false
	nitro_held = false
	pedal_gas_held = false
	pedal_brake_held = false
	pad_left_held = false
	pad_right_held = false
	_sync_visibility()
	return active_enabled


func _sync_visibility() -> void:
	if root_ctrl:
		root_ctrl.visible = active_enabled
	var use_pedals: bool = active_enabled and _is_driving_cache and driving_pedal_mode
	if btn_steer_l:
		btn_steer_l.visible = use_pedals
	if btn_steer_r:
		btn_steer_r.visible = use_pedals
	if btn_pedal_gas:
		btn_pedal_gas.visible = use_pedals
	if btn_pedal_brake:
		btn_pedal_brake.visible = use_pedals
	if btn_jump:
		btn_jump.visible = active_enabled and not use_pedals
	if joy_drawer:
		joy_drawer.queue_redraw()


func update_state(is_driving: bool, vehicle_name: String, speed_kmh: int, near_vehicle: bool, has_ball: bool, extra_prompt: bool = false, gear_txt: String = "N", rpm_val: float = 0.2) -> void:
	_is_driving_cache = is_driving
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if joy_custom_norm.x >= 0.0:
		joy_center = Vector2(joy_custom_norm.x * vp_size.x, joy_custom_norm.y * vp_size.y)
	else:
		var base_cx: float = maxf(175.0, vp_size.x * 0.14)
		var base_cy: float = maxf(180.0, vp_size.y * 0.21)
		joy_center = Vector2(base_cx * ui_scale, vp_size.y - base_cy * ui_scale)
	joy_center.x = clampf(joy_center.x, joy_radius + 8.0, maxf(joy_radius + 8.0, vp_size.x - joy_radius - 8.0))
	joy_center.y = clampf(joy_center.y, joy_radius + 8.0, maxf(joy_radius + 8.0, vp_size.y - joy_radius - 8.0))

	speed_panel.visible = is_driving
	if is_driving:
		speed_lbl.text = "%d KM/H · %s档 · %s" % [speed_kmh, gear_txt, vehicle_name]
		if rpm_bar:
			rpm_bar.value = clampf(rpm_val * 100.0, 0.0, 100.0)
			var rfl := rpm_bar.get_theme_stylebox("fill") as StyleBoxFlat
			if rfl:
				rfl.bg_color = Color(1.0, 0.26, 0.36) if rpm_val > 0.85 else Color(0.24, 0.94, 0.98)

	if active_enabled:
		btn_interact.text = "下车" if is_driving else ("上车" if near_vehicle else ("买/接" if extra_prompt else ("投篮" if has_ball else "互动")))
		btn_jump.text = "漂移" if is_driving else "跳跃"
		btn_nitro.text = "氮气" if is_driving else "冲刺"
		btn_cam.text = "鸣笛" if is_driving else "视角"
		_sync_visibility()


func consume_look_delta() -> Vector2:
	var d := look_delta_accum
	look_delta_accum = Vector2.ZERO
	return d


func get_virtual_throttle() -> float:
	if driving_pedal_mode and _is_driving_cache:
		return (1.0 if pedal_gas_held else 0.0)
	return clampf(-joy_vec.y, -1.0, 1.0)


func get_virtual_brake() -> float:
	if driving_pedal_mode and _is_driving_cache:
		return (1.0 if pedal_brake_held else 0.0)
	return clampf(maxf(0.0, joy_vec.y), 0.0, 1.0)


func get_virtual_steer() -> float:
	if driving_pedal_mode and _is_driving_cache:
		return (1.0 if pad_right_held else 0.0) - (1.0 if pad_left_held else 0.0)
	return joy_vec.x


func _is_over_button(pos: Vector2) -> bool:
	for b in all_buttons:
		if b.visible and b.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not active_enabled:
		return
	var vp_w: float = get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _is_over_button(st.position):
				return
			if st.position.x < vp_w * 0.45 and joy_finger_id == -1 and not (_is_driving_cache and driving_pedal_mode):
				joy_finger_id = st.index
				_update_joy(st.position)
			elif st.position.x >= vp_w * 0.45 and look_finger_id == -1:
				look_finger_id = st.index
		else:
			if st.index == joy_finger_id:
				joy_finger_id = -1
				joy_vec = Vector2.ZERO
				joy_drawer.queue_redraw()
			elif st.index == look_finger_id:
				look_finger_id = -1

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == joy_finger_id:
			_update_joy(sd.position)
		elif sd.index == look_finger_id:
			look_delta_accum += sd.relative * 1.15


func _update_joy(pos: Vector2) -> void:
	var d := pos - joy_center
	var len_d := d.length()
	if len_d > joy_radius:
		d = d / len_d * joy_radius
	joy_vec = d / maxf(1.0, joy_radius)
	joy_drawer.queue_redraw()
