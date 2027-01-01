extends CanvasLayer
class_name MobileTouchHud

## Touch ownership is per finger: steering, braking and looking can happen together.
const INK := Color("15283f")
const PAPER := Color("f8f6ef")
const MINT := Color("48c6b1")
const GOLD := Color("f7c469")
const PAD := Color("15283fc2")
const MOUSE_ID := -2

signal interact_pressed
signal horn_pressed
signal perspective_pressed
signal vehicle_cam_pressed

var active_enabled: bool = false
var driving_pedal_mode: bool = false
var joy_finger_id: int = -1
var look_finger_id: int = -1
var joy_center := Vector2(190.0, 860.0)
var base_joy_radius: float = 135.0
var joy_radius: float = 135.0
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
var joy_drawer: JoystickPad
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
var _base_specs: Dictionary = {} # Unscaled reference positions, including hidden pedal controls.
var ui_scale: float = 1.0
var custom_layout: Dictionary = {}
var _is_driving_cache: bool = false


var _modal := false
var _photo := false
var _held: Dictionary = {}
var _pedals_active := false
var _bounds := Rect2()
var _speed_hint: Label
var _has_interaction := false
var _last_mode := false


class JoystickPad extends Control:
	var hud_ref: MobileTouchHud

	func _draw() -> void:
		if not hud_ref or hud_ref._pedals_active:
			return
		var c := hud_ref.joy_center
		var r := hud_ref.joy_radius
		var active := hud_ref.joy_finger_id != -1
		var a := hud_ref.joy_alpha * (1.0 if active else 0.72)
		draw_circle(c, r, Color(INK, 0.46 * a), true, -1, true)
		draw_arc(c, r, 0, TAU, 72, Color(PAPER, 0.66 * a), 2.5, true)
		for i in range(4):
			var dir := Vector2.from_angle(PI * 0.5 * i)
			var side := dir.rotated(PI * 0.5)
			var mid := c + dir * r * 0.83
			var base := mid - dir * r * 0.08
			draw_polyline(PackedVector2Array([base + side * r * 0.09, mid, base - side * r * 0.09]), Color(PAPER, a), 4.0, true)
		var knob := c + hud_ref.joy_vec * (r * 0.68)
		draw_circle(knob, r * 0.33, Color(MINT if active else PAPER, a), true, -1, true)
		draw_arc(knob, r * 0.30, 0, TAU, 48, Color(INK, 0.36 * a), 2.0, true)


func _ready() -> void:
	layer = 20
	active_enabled = OS.has_feature("mobile") or OS.has_feature("android")
	var theme := Theme.new()
	theme.default_font = preload("res://fonts/CampusUI.otf")
	root_ctrl = Control.new()
	root_ctrl.theme = theme
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joy_drawer = JoystickPad.new()
	joy_drawer.hud_ref = self
	joy_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(joy_drawer)
	joy_drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Offsets measure from the bottom-left or bottom-right safe corner to the button center.
	btn_interact = _pad("btn_interact", "互动", Vector2(-132, -133), Vector2(160, 160), GOLD, 29)
	btn_jump = _pad("btn_jump", "跳跃", Vector2(-313, -104), Vector2(134, 134), PAD, 26)
	btn_nitro = _pad("btn_nitro", "冲刺", Vector2(-296, -270), Vector2(132, 132), PAD, 26)
	btn_cam = _pad("btn_cam", "视角", Vector2(-108, -318), Vector2(122, 122), PAD, 25)
	btn_steer_l = _pad("steer_left", "左转", Vector2(114, -133), Vector2(152, 138), PAD, 27)
	btn_steer_r = _pad("steer_right", "右转", Vector2(289, -133), Vector2(152, 138), PAD, 27)
	btn_pedal_brake = _pad("pedal_brake", "刹车", Vector2(-309, -133), Vector2(148, 154), PAPER, 27)
	btn_pedal_gas = _pad("pedal_gas", "油门", Vector2(-123, -148), Vector2(170, 184), MINT, 29)
	_build_speedometer(theme)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_sync_visibility()


func _style(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.border_color = Color(PAPER, 0.64)
	box.set_border_width_all(2)
	box.set_content_margin_all(0)
	return box


func _pad(bid: String, title: String, offset: Vector2, sz: Vector2, tint: Color, points: int) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	# Use indexed screen events, not one emulated mouse press shared by all fingers.
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var roundness := 999 if bid.begins_with("btn_") else 29
	b.add_theme_stylebox_override("normal", _style(tint, roundness))
	b.add_theme_color_override("font_color", PAPER if tint == PAD else INK)
	root_ctrl.add_child(b)
	all_buttons.append(b)
	button_ids[bid] = b
	_base_specs[bid] = {"off": offset, "sz": sz, "fsz": points, "tint": tint, "radius": roundness}
	b.set_meta("bid", bid)
	return b


func _build_speedometer(theme: Theme) -> void:
	speed_panel = Button.new()
	speed_panel.focus_mode = Control.FOCUS_NONE
	speed_panel.theme = theme
	speed_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed"]:
		speed_panel.add_theme_stylebox_override(state, _style(Color(INK, 0.92) if state == "normal" else Color("28505b"), 21))
	speed_panel.pressed.connect(func():
		if not _modal and not _photo and _is_driving_cache:
			vehicle_cam_pressed.emit()
	)
	add_child(speed_panel)
	speed_panel.add_to_group("campus_speedometer")
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 5)
	speed_panel.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 20
	stack.offset_right = -20
	speed_lbl = Label.new()
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_lbl.add_theme_font_size_override("font_size", 28)
	speed_lbl.add_theme_color_override("font_color", PAPER)
	stack.add_child(speed_lbl)
	rpm_bar = ProgressBar.new()
	rpm_bar.show_percentage = false
	rpm_bar.custom_minimum_size = Vector2(0, 6)
	rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state in ["background", "fill"]:
		var box := _style(Color(PAPER, 0.2) if state == "background" else MINT, 3)
		box.set_border_width_all(0)
		rpm_bar.add_theme_stylebox_override(state, box)
	stack.add_child(rpm_bar)
	_speed_hint = Label.new()
	_speed_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_hint.clip_text = true
	_speed_hint.add_theme_font_size_override("font_size", 18)
	_speed_hint.add_theme_color_override("font_color", MINT)
	stack.add_child(_speed_hint)


func apply_ui_scale(new_scale: float) -> void:
	ui_scale = clampf(new_scale, 0.70, 1.60)
	_layout()


func _safe_rect(vp: Vector2) -> Rect2:
	var win := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") and win.x > 0.0 and win.y > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area():
			return Rect2(safe.position * vp / win, safe.size * vp / win).grow(-16)
	return Rect2(Vector2.ZERO, vp).grow(-16)


func _corner_pos(offset: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(bounds.position.x if offset.x > 0 else bounds.end.x, bounds.end.y) + offset * ui_scale


func get_layout_descriptors(vp_sz: Vector2) -> Array:
	var safe := _safe_rect(vp_sz)
	var out: Array = [
		{"id": "joystick", "label": "移动摇杆", "default_pos": _corner_pos(Vector2(220, -205), safe), "default_size": Vector2.ONE * base_joy_radius * 2.0 * ui_scale},
	]
	var labels := {
		"btn_interact": "互动 / 上下车", "btn_jump": "跳跃 / 漂移", "btn_nitro": "冲刺 / 氮气", "btn_cam": "视角 / 鸣笛",
		"steer_left": "左转", "steer_right": "右转", "pedal_gas": "油门", "pedal_brake": "刹车 / 倒车",
	}
	for bid in button_ids:
		var spec: Dictionary = _base_specs[bid]
		var offset: Vector2 = spec.off
		# The alternate bank is editable without placing pedal proxies on top of walking buttons.
		var center := _corner_pos(offset, safe)
		if str(bid).begins_with("pedal_") or str(bid).begins_with("steer_"):
			center.y = maxf(260, center.y - 398 * ui_scale)
		out.append({"id": bid, "label": labels[bid], "default_pos": center, "default_size": spec.sz * ui_scale})
	return out


func apply_custom_layout(layout: Dictionary, pedal_mode: bool) -> void:
	custom_layout = layout.duplicate(true)
	driving_pedal_mode = pedal_mode
	_layout()
	_sync_visibility()


func _clamp_center(center: Vector2, sz: Vector2) -> Vector2:
	return center.clamp(_bounds.position + sz * 0.5, _bounds.end - sz * 0.5)


func _layout() -> void:
	_reset_input()
	var vp := get_viewport().get_visible_rect().size
	_bounds = _safe_rect(vp)
	_last_mode = driving_pedal_mode
	_pedals_active = driving_pedal_mode and _is_driving_cache
	var je: Dictionary = custom_layout.get("joystick", {})
	joy_scale = clampf(float(je.get("scale", 1)), 0.7, 1.8)
	joy_alpha = clampf(float(je.get("alpha", 0.9)), 0.25, 1.0)
	joy_radius = clampf(base_joy_radius * ui_scale * joy_scale, 90, _bounds.size.y * 0.30)
	joy_center = _corner_pos(Vector2(220, -205), _bounds)
	joy_custom_norm = Vector2(float(je.get("nx", -1)), float(je.get("ny", -1)))
	if joy_custom_norm.x >= 0 and joy_custom_norm.y >= 0:
		joy_center = vp * joy_custom_norm
	joy_center = _clamp_center(joy_center, Vector2.ONE * joy_radius * 2)
	speed_panel.size = Vector2(344, 106)
	speed_panel.position = Vector2(vp.x * 0.5 - speed_panel.size.x * 0.5, _bounds.end.y - speed_panel.size.y - 8)
	var reserved: Array[Rect2] = []
	# Keep custom touch banks away from the map and the three persistent menu buttons.
	for node in get_tree().get_nodes_in_group("campus_hud_target"):
		if node is Control and node.has_meta("reserved_for_hud"):
			reserved.append(node.get_global_rect())
	if _is_driving_cache:
		reserved.append(speed_panel.get_rect())
	if not _pedals_active:
		var joy_size := Vector2.ONE * (joy_radius * 2)
		joy_center = _available_center(joy_center, joy_size, reserved)
		reserved.append(Rect2(joy_center - joy_size * 0.5, joy_size))
	# Pedals take priority; move the four auxiliary keys out of the pedal zone only when needed.
	var order := ["steer_left", "steer_right", "pedal_gas", "pedal_brake", "btn_interact", "btn_jump", "btn_nitro", "btn_cam"]
	for bid in order:
		var b: Button = button_ids[bid]
		var spec: Dictionary = _base_specs[bid]
		var entry: Dictionary = custom_layout.get(bid, {})
		var aux := str(bid).begins_with("btn_")
		var scale_factor := clampf(float(entry.get("scale", 1)), 0.7, 1.8) * ui_scale
		var sz: Vector2 = spec.sz * scale_factor
		var center := _corner_pos(spec.off, _bounds)
		if _pedals_active and aux:
			var slot := order.find(bid) - 4
			var column := slot % 2
			var row := floori(float(slot) * 0.5)
			var span := clampf(ui_scale, 0.9, 1.25)
			center = _bounds.end - Vector2((124 + 170 * column) * span, 240 * ui_scale + (90 + 146 * row) * span)
			sz = Vector2.ONE * 124 * span
		if not entry.is_empty():
			center = Vector2(float(entry.get("nx", center.x / vp.x)) * vp.x, float(entry.get("ny", center.y / vp.y)) * vp.y)
			if _pedals_active and aux:
				sz *= clampf(float(entry.get("scale", 1)), 0.7, 1.8)
		sz = sz.max(Vector2.ONE * 96)
		center = _clamp_center(center, sz)
		if aux or _pedals_active:
			center = _available_center(center, sz, reserved)
			reserved.append(Rect2(center - sz * 0.5, sz))
		b.size = sz
		b.position = center - sz * 0.5
		b.modulate.a = clampf(float(entry.get("alpha", 1.0)), 0.25, 1.0)
		b.add_theme_font_size_override("font_size", clampi(roundi(float(spec.fsz) * scale_factor), 20, 36))
	joy_drawer.queue_redraw()


func _available_center(initial: Vector2, sz: Vector2, occupied: Array[Rect2]) -> Vector2:
	var xs: Array[float] = [initial.x]
	var ys: Array[float] = [initial.y]
	var nearest := initial
	var best := INF
	for area in occupied:
		var gap := area.grow(14)
		xs.append(gap.position.x - sz.x * 0.5)
		xs.append(gap.end.x + sz.x * 0.5)
		ys.append(gap.position.y - sz.y * 0.5)
		ys.append(gap.end.y + sz.y * 0.5)
	for x in xs:
		for y in ys:
			var option := Vector2(x, y)
			var dist := option.distance_squared_to(initial)
			if dist >= best:
				continue
			var rect := Rect2(option - sz * 0.5, sz)
			if not _bounds.encloses(rect):
				continue
			var clear := true
			for area in occupied:
				if area.grow(10).intersects(rect):
					clear = false
					break
			if clear:
				nearest = option
				best = dist
				if is_zero_approx(dist):
					return initial
	return nearest


func toggle_enabled() -> bool:
	active_enabled = not active_enabled
	_reset_input()
	_sync_visibility()
	return active_enabled


func set_modal(blocked: bool) -> void:
	if _modal != blocked:
		_modal = blocked
		_reset_input()
		_sync_visibility()


func set_photo_mode(enabled: bool) -> void:
	if _photo != enabled:
		_photo = enabled
		_reset_input()
		_sync_visibility()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_reset_input()


func _reset_input() -> void:
	for finger in _held.keys():
		_end_touch(int(finger))
	joy_finger_id = -1
	look_finger_id = -1
	look_delta_accum = Vector2.ZERO
	joy_vec = Vector2.ZERO
	jump_held = false
	nitro_held = false
	pedal_gas_held = false
	pedal_brake_held = false
	pad_left_held = false
	pad_right_held = false
	if joy_drawer:
		joy_drawer.queue_redraw()


func _sync_visibility() -> void:
	root_ctrl.visible = active_enabled and not _modal and not _photo
	speed_panel.visible = _is_driving_cache and not _modal and not _photo
	for b in [btn_steer_l, btn_steer_r, btn_pedal_gas, btn_pedal_brake]:
		b.visible = _pedals_active
	btn_interact.visible = _is_driving_cache or _has_interaction
	joy_drawer.visible = not _pedals_active
	joy_drawer.queue_redraw()


func update_state(is_driving: bool, vehicle_name: String, speed_kmh: int, near_vehicle: bool, has_ball: bool, extra_prompt: bool = false, gear_txt: String = "N", rpm_val: float = 0.2) -> void:
	var interaction := near_vehicle or has_ball or extra_prompt
	var changed := _is_driving_cache != is_driving or _last_mode != driving_pedal_mode
	_is_driving_cache = is_driving
	if changed:
		_layout()
	if changed or _has_interaction != interaction:
		_has_interaction = interaction
		_sync_visibility()
	if is_driving:
		speed_lbl.text = "%d km/h     %s 档" % [speed_kmh, gear_txt]
		_speed_hint.text = vehicle_name + ("   ·   点按换视角" if active_enabled else "   ·   换视角")
		rpm_bar.value = clampf(rpm_val * 100.0, 0.0, 100.0)
		var fill := rpm_bar.get_theme_stylebox("fill") as StyleBoxFlat
		fill.bg_color = GOLD if rpm_val > 0.85 else MINT
	if active_enabled:
		btn_interact.text = "下车" if is_driving else ("上车" if near_vehicle else ("投篮" if has_ball else "互动"))
		btn_jump.text = "漂移" if is_driving else "跳跃"
		btn_nitro.text = "氮气" if is_driving else "冲刺"
		btn_cam.text = "鸣笛" if is_driving else "视角"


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
	if speed_panel.is_visible_in_tree() and speed_panel.get_global_rect().has_point(pos):
		return true
	for control in get_tree().get_nodes_in_group("campus_hud_target"):
		if control is Control and control.is_visible_in_tree() and control.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not active_enabled or _modal:
		return
	if not visible:
		# A capture may hide this layer between the press and release events.
		_reset_input()
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_begin_touch(event.index, event.position)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		_drag_touch(event.index, event.position, event.relative)
	elif event.device != -1:
		# F4 desktop touch preview uses a real mouse, not Android's emulated mouse events.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_begin_touch(MOUSE_ID, event.position)
			else:
				_end_touch(MOUSE_ID)
		elif event is InputEventMouseMotion:
			_drag_touch(MOUSE_ID, event.position, event.relative)


func _begin_touch(finger: int, pos: Vector2) -> void:
	if _is_over_button(pos):
		return
	if not _photo:
		for b in all_buttons:
			if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
				if not _held.values().has(b):
					_held[finger] = b
					_press(b, true)
				return
		if not _pedals_active and pos.distance_to(joy_center) <= joy_radius * 1.35:
			if joy_finger_id == -1:
				joy_finger_id = finger
				_update_joy(pos)
			return
	if look_finger_id == -1:
		look_finger_id = finger


func _drag_touch(finger: int, pos: Vector2, delta: Vector2) -> void:
	if finger == joy_finger_id:
		_update_joy(pos)
	elif finger == look_finger_id:
		look_delta_accum += delta * 1.15


func _end_touch(finger: int) -> void:
	if _held.has(finger):
		var b: Button = _held[finger]
		_held.erase(finger)
		_press(b, false)
	if joy_finger_id == finger:
		joy_finger_id = -1
		joy_vec = Vector2.ZERO
		joy_drawer.queue_redraw()
	if look_finger_id == finger:
		look_finger_id = -1


func _press(b: Button, pressed: bool) -> void:
	var bid := str(b.get_meta("bid"))
	var spec: Dictionary = _base_specs[bid]
	var color: Color = spec.tint
	if pressed:
		color = GOLD if color == MINT else MINT
	b.add_theme_stylebox_override("normal", _style(color, int(spec.radius)))
	b.add_theme_color_override("font_color", PAPER if color == PAD else INK)
	match bid:
		"btn_jump": jump_held = pressed
		"btn_nitro": nitro_held = pressed
		"steer_left": pad_left_held = pressed
		"steer_right": pad_right_held = pressed
		"pedal_gas": pedal_gas_held = pressed
		"pedal_brake": pedal_brake_held = pressed
		"btn_interact":
			if pressed:
				interact_pressed.emit()
		"btn_cam":
			if pressed:
				if _is_driving_cache:
					horn_pressed.emit()
				else:
					perspective_pressed.emit()


func _update_joy(pos: Vector2) -> void:
	var axis := (pos - joy_center) / maxf(1, joy_radius)
	var strength := clampf((axis.length() - 0.08) / 0.92, 0.0, 1.0)
	joy_vec = axis.normalized() * strength
	joy_drawer.queue_redraw()
