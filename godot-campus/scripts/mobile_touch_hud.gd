extends CanvasLayer
class_name MobileTouchHud

## GTA-Style Multi-Touch Mobile Controls + Speedometer HUD (v5.0.0).
## Auto-enabled on Android; toggleable on PC desktop via F4 for quick preview/testing.
## Left-bottom analog ring controls WASD / steering & auto-sprint on outer ring.
## Right-half open screen drag smoothly turns the camera look.
## Right-side GTA action buttons fire E (interact/enter car), Jump/Drift, Outfit, Companion, Camera, Mission, Night, Horn.

signal interact_pressed
signal horn_pressed
signal outfit_pressed
signal companion_pressed
signal perspective_pressed
signal mission_pressed
signal lighting_pressed
signal aerial_pressed
signal menu_pressed
signal radio_pressed

var active_enabled: bool = false
var joy_finger_id: int = -1
var look_finger_id: int = -1
var joy_center := Vector2(180.0, 860.0)
var joy_radius: float = 124.0
var joy_vec := Vector2.ZERO
var look_delta_accum := Vector2.ZERO
var jump_held: bool = false
var nitro_held: bool = false

var root_ctrl: Control
var joy_drawer: Control
var speed_panel: PanelContainer
var speed_lbl: Label
var btn_interact: Button
var btn_jump: Button
var btn_horn: Button
var btn_nitro: Button
var all_buttons: Array[Button] = []
# v5.0.3: adjustable UI scale (0.7-1.5). Base offsets/font sizes are recorded at
# creation time; apply_ui_scale() rescales offsets from each button's anchor
# corner, so the whole cluster zooms without overlapping or leaving the screen.
var ui_scale: float = 1.0
var base_joy_radius: float = 124.0
var _btn_base: Dictionary = {}  # Button -> {ol, ot, orr, ob, fsz}
var _speed_base: Dictionary = {}


class JoystickPad extends Control:
	var hud_ref: MobileTouchHud
	func _draw() -> void:
		if not hud_ref or not hud_ref.active_enabled:
			return
		var c: Vector2 = hud_ref.joy_center
		var r: float = hud_ref.joy_radius
		draw_circle(c, r, Color(0.06, 0.09, 0.14, 0.34))
		draw_arc(c, r, 0.0, TAU, 48, Color(0.45, 0.85, 1.0, 0.65), 2.5, true)
		var knob: Vector2 = c + hud_ref.joy_vec * (r * 0.72)
		var knob_r: float = 36.0 * hud_ref.ui_scale
		draw_circle(knob, knob_r, Color(0.88, 0.96, 1.0, 0.82))
		draw_arc(knob, knob_r, 0.0, TAU, 32, Color(0.24, 0.82, 1.0, 0.95), 2.5, true)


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

	# Bottom-center digital speedometer card when driving
	speed_panel = PanelContainer.new()
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(0.05, 0.08, 0.14, 0.76)
	sp_st.border_color = Color(0.26, 0.84, 1.0, 0.72)
	sp_st.set_border_width_all(2)
	sp_st.set_corner_radius_all(14)
	sp_st.set_content_margin_all(10)
	speed_panel.add_theme_stylebox_override("panel", sp_st)
	speed_panel.anchor_left = 0.5
	speed_panel.anchor_right = 0.5
	speed_panel.anchor_top = 1.0
	speed_panel.anchor_bottom = 1.0
	speed_panel.offset_left = -120
	speed_panel.offset_right = 120
	speed_panel.offset_top = -94
	speed_panel.offset_bottom = -24
	speed_panel.visible = false
	_speed_base = {"ol": -120.0, "orr": 120.0, "ot": -94.0, "ob": -24.0, "fsz": 22}
	add_child(speed_panel)

	speed_lbl = Label.new()
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speed_lbl.add_theme_font_override("font", font)
	speed_lbl.add_theme_font_size_override("font_size", 22)
	speed_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	speed_panel.add_child(speed_lbl)

	# Right-bottom primary action buttons (circular GTA pills)
	btn_interact = _make_btn("互动", font, Vector2(-205, -285), Vector2(140, 140), Color(0.14, 0.62, 0.92, 0.78), 26)
	btn_interact.button_down.connect(func() -> void: interact_pressed.emit())

	btn_jump = _make_btn("跳跃", font, Vector2(-365, -215), Vector2(128, 128), Color(0.16, 0.22, 0.34, 0.72), 24)
	btn_jump.button_down.connect(func() -> void: jump_held = true)
	btn_jump.button_up.connect(func() -> void: jump_held = false)

	btn_horn = _make_btn("鸣笛", font, Vector2(-365, -365), Vector2(118, 96), Color(0.92, 0.64, 0.14, 0.78), 22)
	btn_horn.button_down.connect(func() -> void: horn_pressed.emit())

	btn_nitro = _make_btn("氮气", font, Vector2(-205, -425), Vector2(130, 96), Color(0.14, 0.74, 0.96, 0.80), 24)
	btn_nitro.button_down.connect(func() -> void: nitro_held = true)
	btn_nitro.button_up.connect(func() -> void: nitro_held = false)

	# Top-right GTA secondary toolbar positioned cleanly below top_bar & left of radar
	var b_m := _make_top_btn("菜单", font, -836, Color(0.86, 0.56, 0.16, 0.82))
	b_m.pressed.connect(func() -> void: menu_pressed.emit())
	var b_rd := _make_top_btn("电台", font, -740, Color(0.24, 0.64, 0.86, 0.80))
	b_rd.pressed.connect(func() -> void: radio_pressed.emit())
	var b_u := _make_top_btn("换装", font, -644, Color(0.72, 0.34, 0.82, 0.78))
	b_u.pressed.connect(func() -> void: outfit_pressed.emit())
	var b_n := _make_top_btn("同伴", font, -548, Color(0.24, 0.68, 0.56, 0.78))
	b_n.pressed.connect(func() -> void: companion_pressed.emit())
	var b_c := _make_top_btn("视角", font, -452, Color(0.22, 0.48, 0.78, 0.78))
	b_c.pressed.connect(func() -> void: perspective_pressed.emit())
	var b_j := _make_top_btn("任务", font, -356, Color(0.88, 0.42, 0.18, 0.82))
	b_j.pressed.connect(func() -> void: mission_pressed.emit())

	var b_t := _make_btn("时段", font, Vector2(-495, -200), Vector2(104, 72), Color(0.18, 0.24, 0.42, 0.74), 20)
	b_t.pressed.connect(func() -> void: lighting_pressed.emit())
	var b_f := _make_btn("航拍", font, Vector2(-495, -292), Vector2(104, 72), Color(0.18, 0.34, 0.44, 0.74), 20)
	b_f.pressed.connect(func() -> void: aerial_pressed.emit())

	_sync_visibility()
	apply_ui_scale(ui_scale)


## v5.0.3: live-rescale touch buttons / joystick / top toolbar / speedometer.
## Offsets scale from each control's anchor corner (bottom-right cluster zooms
## up-left, top row zooms left/down), preserving relative layout and touch
## rects (Button hit-testing follows its rect, _is_over_button uses global rect).
func apply_ui_scale(new_scale: float) -> void:
	ui_scale = clampf(new_scale, 0.7, 1.5)
	var eff: float = ui_scale
	# Safety cap: keep the top toolbar (base leftmost offset -836) on-screen
	# on narrow viewports. No effect at the 1920-wide design resolution.
	if is_inside_tree():
		var vp_w: float = get_viewport().get_visible_rect().size.x
		if vp_w > 0.0:
			eff = minf(eff, maxf(0.7, (vp_w - 16.0) / 836.0))
	for b in all_buttons:
		var base: Dictionary = _btn_base.get(b, {})
		if base.is_empty():
			continue
		b.offset_left = float(base["ol"]) * eff
		b.offset_top = float(base["ot"]) * eff
		b.offset_right = float(base["orr"]) * eff
		b.offset_bottom = float(base["ob"]) * eff
		b.add_theme_font_size_override("font_size", int(round(float(base["fsz"]) * eff)))
	joy_radius = base_joy_radius * eff
	if speed_panel and not _speed_base.is_empty():
		speed_panel.offset_left = float(_speed_base["ol"]) * eff
		speed_panel.offset_right = float(_speed_base["orr"]) * eff
		speed_panel.offset_top = float(_speed_base["ot"]) * eff
		speed_panel.offset_bottom = float(_speed_base["ob"]) * eff
		if speed_lbl:
			speed_lbl.add_theme_font_size_override("font_size", int(round(float(_speed_base["fsz"]) * eff)))
	if joy_drawer:
		joy_drawer.queue_redraw()


func _make_btn(text: String, font: Font, offset_br: Vector2, sz: Vector2, bg_col: Color, fsz: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = offset_br.x
	b.offset_top = offset_br.y
	b.offset_right = offset_br.x + sz.x
	b.offset_bottom = offset_br.y + sz.y
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color(1.0, 1.0, 1.0, 0.55)
	st.set_border_width_all(2)
	st.set_corner_radius_all(999)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fsz)
	root_ctrl.add_child(b)
	all_buttons.append(b)
	_btn_base[b] = {
		"ol": b.offset_left, "ot": b.offset_top,
		"orr": b.offset_right, "ob": b.offset_bottom,
		"fsz": b.get_theme_font_size("font_size"),
	}
	return b


func _make_top_btn(text: String, font: Font, x_off: float, bg_col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0
	b.anchor_bottom = 0.0
	b.offset_left = x_off
	b.offset_right = x_off + 88
	b.offset_top = 52
	b.offset_bottom = 108
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color(1.0, 1.0, 1.0, 0.45)
	st.set_border_width_all(1)
	st.set_corner_radius_all(12)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 19)
	root_ctrl.add_child(b)
	all_buttons.append(b)
	_btn_base[b] = {
		"ol": b.offset_left, "ot": b.offset_top,
		"orr": b.offset_right, "ob": b.offset_bottom,
		"fsz": b.get_theme_font_size("font_size"),
	}
	return b


func toggle_enabled() -> bool:
	active_enabled = not active_enabled
	joy_finger_id = -1
	look_finger_id = -1
	joy_vec = Vector2.ZERO
	jump_held = false
	_sync_visibility()
	return active_enabled


func _sync_visibility() -> void:
	if root_ctrl:
		root_ctrl.visible = active_enabled
	if joy_drawer:
		joy_drawer.queue_redraw()


func update_state(is_driving: bool, vehicle_name: String, speed_kmh: int, near_vehicle: bool, has_ball: bool) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	# v5.0.3: joystick centre distance from the bottom-left corner scales with
	# ui_scale, then clamps so the ring never leaves the screen.
	var base_cx: float = maxf(145.0, vp_size.x * 0.13)
	var base_cy_from_bottom: float = maxf(155.0, vp_size.y * 0.19)
	joy_center = Vector2(base_cx * ui_scale, vp_size.y - base_cy_from_bottom * ui_scale)
	joy_center.x = clampf(joy_center.x, joy_radius + 8.0, maxf(joy_radius + 8.0, vp_size.x - joy_radius - 8.0))
	joy_center.y = clampf(joy_center.y, joy_radius + 8.0, maxf(joy_radius + 8.0, vp_size.y - joy_radius - 8.0))

	speed_panel.visible = is_driving
	if is_driving:
		speed_lbl.text = "%s  |  %d KM/H" % [vehicle_name, speed_kmh]
	if active_enabled:
		btn_horn.visible = is_driving
		btn_nitro.visible = is_driving
		btn_interact.text = "下车" if is_driving else ("上车" if near_vehicle else ("投篮" if has_ball else "互动"))
		btn_jump.text = "漂移" if is_driving else "跳跃"
		joy_drawer.queue_redraw()


func consume_look_delta() -> Vector2:
	var d := look_delta_accum
	look_delta_accum = Vector2.ZERO
	return d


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
			if st.position.x < vp_w * 0.44 and joy_finger_id == -1:
				joy_finger_id = st.index
				_update_joy(st.position)
			elif st.position.x >= vp_w * 0.44 and look_finger_id == -1:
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
			look_delta_accum += sd.relative * 1.45


func _update_joy(pos: Vector2) -> void:
	var diff: Vector2 = pos - joy_center
	var len_d: float = diff.length()
	if len_d > joy_radius:
		diff = diff / len_d * joy_radius
	joy_vec = diff / joy_radius
	joy_drawer.queue_redraw()
