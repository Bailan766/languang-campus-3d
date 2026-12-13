extends CanvasLayer
class_name UiLayoutEditor

## Interactive Drag-and-Drop Mobile & HUD Custom Layout Editor (v6.0.0).
## Allows dragging every touch button, joystick, dual pedals, radar & live FPS pill,
## resizing individually (0.70x - 1.80x), adjusting opacity (25% - 100%), and saving 4 presets.

signal editor_saved(layout_dict: Dictionary, pedal_mode: bool)
signal editor_closed

var editor_open: bool = false
var selected_id: String = ""
var dragging_id: String = ""
var drag_offset := Vector2.ZERO

var working_layout: Dictionary = {}
var snapshot_layout: Dictionary = {}
var working_pedal_mode: bool = false
var snapshot_pedal_mode: bool = false

var descriptors: Array = []  # [{id, label, default_pos, default_size}]
var proxy_boxes: Dictionary = {}  # id -> Panel

var bg_grid: Control
var toolbar: PanelContainer
var sel_lbl: Label
var size_slider: HSlider
var size_val_lbl: Label
var alpha_slider: HSlider
var alpha_val_lbl: Label
var pedal_chk: CheckButton
var _ui_font: SystemFont


class GridBackdrop extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.08, 0.62), true)
		var step: float = 64.0
		var lc := Color(0.28, 0.78, 0.98, 0.14)
		var x: float = step
		while x < size.x:
			draw_line(Vector2(x, 0.0), Vector2(x, size.y), lc, 1.0)
			x += step
		var y: float = step
		while y < size.y:
			draw_line(Vector2(0.0, y), Vector2(size.x, y), lc, 1.0)
			y += step
		draw_line(Vector2(size.x * 0.5, 0.0), Vector2(size.x * 0.5, size.y), Color(0.28, 0.88, 1.0, 0.30), 1.5)


func setup_editor() -> void:
	layer = 45
	visible = false
	_ui_font = SystemFont.new()
	_ui_font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])

	bg_grid = GridBackdrop.new()
	bg_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg_grid)

	toolbar = PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.05, 0.09, 0.16, 0.94)
	tsb.border_color = Color(0.24, 0.84, 1.0, 0.85)
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(14)
	tsb.set_content_margin_all(10)
	toolbar.add_theme_stylebox_override("panel", tsb)
	toolbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toolbar.offset_left = 24
	toolbar.offset_right = -24
	toolbar.offset_top = 14
	toolbar.offset_bottom = 114
	add_child(toolbar)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	toolbar.add_child(v)

	# Row 1: selection + sliders + action buttons
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	v.add_child(r1)

	sel_lbl = _mk_lbl("点击任意按键拖拽调位", 15, Color(0.32, 0.94, 1.0))
	sel_lbl.custom_minimum_size = Vector2(205, 28)
	r1.add_child(sel_lbl)

	r1.add_child(_mk_lbl("大小:", 14))
	size_slider = HSlider.new()
	size_slider.min_value = 0.70
	size_slider.max_value = 1.80
	size_slider.step = 0.05
	size_slider.value = 1.0
	size_slider.custom_minimum_size = Vector2(125, 24)
	size_slider.value_changed.connect(_on_size_changed)
	r1.add_child(size_slider)
	size_val_lbl = _mk_lbl("1.00x", 14)
	size_val_lbl.custom_minimum_size = Vector2(46, 24)
	r1.add_child(size_val_lbl)

	r1.add_child(_mk_lbl("透明:", 14))
	alpha_slider = HSlider.new()
	alpha_slider.min_value = 0.25
	alpha_slider.max_value = 1.00
	alpha_slider.step = 0.05
	alpha_slider.value = 0.90
	alpha_slider.custom_minimum_size = Vector2(115, 24)
	alpha_slider.value_changed.connect(_on_alpha_changed)
	r1.add_child(alpha_slider)
	alpha_val_lbl = _mk_lbl("90%", 14)
	alpha_val_lbl.custom_minimum_size = Vector2(42, 24)
	r1.add_child(alpha_val_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(sp)

	var btn_save := _mk_btn("保存并生效", Color(0.14, 0.72, 0.42), func():
		editor_saved.emit(working_layout.duplicate(true), working_pedal_mode)
		close_editor()
	)
	r1.add_child(btn_save)
	var btn_cancel := _mk_btn("取消", Color(0.45, 0.24, 0.28), func():
		working_layout = snapshot_layout.duplicate(true)
		working_pedal_mode = snapshot_pedal_mode
		editor_saved.emit(working_layout.duplicate(true), working_pedal_mode)
		close_editor()
	)
	r1.add_child(btn_cancel)

	# Row 2: 4 presets + dual-pedal toggle + factory reset
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	v.add_child(r2)

	for pinfo in [
		{"id": "two_finger", "title": "大键位二指(推荐)"},
		{"id": "claw3",      "title": "三指爪型"},
		{"id": "left_mirror","title": "左手镜像"},
		{"id": "veloce_pedal","title": "Veloce双踏板"},
		{"id": "reset",      "title": "恢复默认"},
	]:
		var pid: String = str(pinfo["id"])
		r2.add_child(_mk_btn(str(pinfo["title"]), Color(0.16, 0.28, 0.44), func(): _apply_preset(pid)))

	pedal_chk = CheckButton.new()
	pedal_chk.text = "驾车双踏板(可烧胎)"
	pedal_chk.add_theme_font_override("font", _ui_font)
	pedal_chk.add_theme_font_size_override("font_size", 13)
	pedal_chk.toggled.connect(func(on: bool): working_pedal_mode = on)
	r2.add_child(pedal_chk)


func open_editor(p_descriptors: Array, current_layout: Dictionary, current_pedal_mode: bool) -> void:
	descriptors = p_descriptors.duplicate(true)
	working_layout = current_layout.duplicate(true)
	snapshot_layout = current_layout.duplicate(true)
	working_pedal_mode = current_pedal_mode
	snapshot_pedal_mode = current_pedal_mode
	if pedal_chk:
		pedal_chk.button_pressed = working_pedal_mode

	_rebuild_proxies()
	if descriptors.size() > 0:
		_select_item(str(descriptors[0]["id"]))
	editor_open = true
	visible = true


func close_editor() -> void:
	editor_open = false
	visible = false
	dragging_id = ""
	editor_closed.emit()


func _rebuild_proxies() -> void:
	for id_k in proxy_boxes.keys():
		var nd: Panel = proxy_boxes[id_k] as Panel
		if nd and is_instance_valid(nd):
			nd.queue_free()
	proxy_boxes.clear()

	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	for desc in descriptors:
		var cid: String = str(desc["id"])
		var def_pos: Vector2 = desc["default_pos"]
		var def_sz: Vector2 = desc["default_size"]
		var entry: Dictionary = working_layout.get(cid, {})
		var nx: float = float(entry.get("nx", def_pos.x / maxf(1.0, vp_sz.x)))
		var ny: float = float(entry.get("ny", def_pos.y / maxf(1.0, vp_sz.y)))
		var sc: float = clampf(float(entry.get("scale", 1.0)), 0.70, 1.80)
		var al: float = clampf(float(entry.get("alpha", 0.90)), 0.25, 1.00)
		working_layout[cid] = {"nx": nx, "ny": ny, "scale": sc, "alpha": al}

		var pnl := Panel.new()
		pnl.size = def_sz * sc
		pnl.position = Vector2(nx * vp_sz.x, ny * vp_sz.y) - pnl.size * 0.5
		pnl.modulate.a = al
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color(0.12, 0.34, 0.52, 0.56)
		ps.border_color = Color(0.32, 0.92, 1.0, 0.95)
		ps.set_border_width_all(2)
		ps.set_corner_radius_all(16)
		pnl.add_theme_stylebox_override("panel", ps)

		var lbl := _mk_lbl(str(desc["label"]), 14, Color.WHITE)
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pnl.add_child(lbl)

		bg_grid.add_child(pnl)
		proxy_boxes[cid] = pnl


func _select_item(cid: String) -> void:
	selected_id = cid
	var entry: Dictionary = working_layout.get(cid, {"scale": 1.0, "alpha": 0.90})
	var label_txt: String = cid
	for desc in descriptors:
		if str(desc["id"]) == cid:
			label_txt = str(desc["label"])
			break
	sel_lbl.text = "已选: " + label_txt
	var sc: float = float(entry.get("scale", 1.0))
	var al: float = float(entry.get("alpha", 0.90))
	size_slider.set_value_no_signal(sc)
	size_val_lbl.text = "%.2fx" % sc
	alpha_slider.set_value_no_signal(al)
	alpha_val_lbl.text = "%d%%" % int(round(al * 100.0))

	for k in proxy_boxes.keys():
		var p: Panel = proxy_boxes[k] as Panel
		var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = Color(1.0, 0.84, 0.24, 1.0) if str(k) == cid else Color(0.32, 0.92, 1.0, 0.85)


func _on_size_changed(val: float) -> void:
	if selected_id.is_empty() or not working_layout.has(selected_id):
		return
	var entry: Dictionary = working_layout[selected_id]
	entry["scale"] = val
	size_val_lbl.text = "%.2fx" % val
	_refresh_proxy(selected_id)


func _on_alpha_changed(val: float) -> void:
	if selected_id.is_empty() or not working_layout.has(selected_id):
		return
	var entry: Dictionary = working_layout[selected_id]
	entry["alpha"] = val
	alpha_val_lbl.text = "%d%%" % int(round(val * 100.0))
	_refresh_proxy(selected_id)


func _refresh_proxy(cid: String) -> void:
	if not proxy_boxes.has(cid):
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var entry: Dictionary = working_layout[cid]
	var def_sz := Vector2(120, 120)
	for desc in descriptors:
		if str(desc["id"]) == cid:
			def_sz = desc["default_size"]
			break
	var sc: float = float(entry["scale"])
	var pnl: Panel = proxy_boxes[cid] as Panel
	pnl.size = def_sz * sc
	pnl.position = Vector2(float(entry["nx"]) * vp_sz.x, float(entry["ny"]) * vp_sz.y) - pnl.size * 0.5
	pnl.modulate.a = float(entry["alpha"])


func _apply_preset(pid: String) -> void:
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	for desc in descriptors:
		var cid: String = str(desc["id"])
		var def_pos: Vector2 = desc["default_pos"]
		var nx: float = def_pos.x / maxf(1.0, vp_sz.x)
		var ny: float = def_pos.y / maxf(1.0, vp_sz.y)
		var sc: float = 1.0
		var al: float = 0.90
		if pid == "two_finger" or pid == "reset":
			sc = 1.08 if cid.begins_with("btn_") or cid == "joystick" else 1.0
		elif pid == "claw3":
			if cid == "btn_jump":
				nx = 0.72
				ny = 0.34
				sc = 1.12
			elif cid == "btn_nitro":
				nx = 0.84
				ny = 0.44
		elif pid == "left_mirror":
			nx = 1.0 - nx
		elif pid == "veloce_pedal":
			working_pedal_mode = true
			if pedal_chk:
				pedal_chk.button_pressed = true
		working_layout[cid] = {"nx": clampf(nx, 0.06, 0.94), "ny": clampf(ny, 0.14, 0.92), "scale": sc, "alpha": al}
	if pid != "veloce_pedal":
		working_pedal_mode = (pid == "reset") and false
		if pedal_chk:
			pedal_chk.button_pressed = working_pedal_mode
	_rebuild_proxies()
	if not selected_id.is_empty():
		_select_item(selected_id)


func _input(event: InputEvent) -> void:
	if not editor_open:
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.position.y > 122.0:
				for k in proxy_boxes.keys():
					var pnl: Panel = proxy_boxes[k] as Panel
					if Rect2(pnl.position, pnl.size).has_point(mb.position):
						dragging_id = str(k)
						_select_item(dragging_id)
						var center := pnl.position + pnl.size * 0.5
						drag_offset = center - mb.position
						break
			elif not mb.pressed:
				dragging_id = ""
	elif event is InputEventMouseMotion and not dragging_id.is_empty():
		var mm := event as InputEventMouseMotion
		var nc: Vector2 = mm.position + drag_offset
		nc.x = clampf(nc.x, 48.0, vp_sz.x - 48.0)
		nc.y = clampf(nc.y, 138.0, vp_sz.y - 48.0)
		var entry: Dictionary = working_layout[dragging_id]
		entry["nx"] = nc.x / maxf(1.0, vp_sz.x)
		entry["ny"] = nc.y / maxf(1.0, vp_sz.y)
		_refresh_proxy(dragging_id)


func _mk_lbl(txt: String, fsz: int, col: Color = Color(0.92, 0.96, 1.0)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _ui_font)
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


func _mk_btn(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_override("font", _ui_font)
	b.add_theme_font_size_override("font_size", 13)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", sb)
	b.pressed.connect(cb)
	return b
