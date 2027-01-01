extends CanvasLayer
class_name RadarHud

## Campus map, activity tracker and contextual controls. The scene stays clear at rest.
const INK := Color("15283f")
const PAPER := Color("f8f6ef")
const MINT := Color("48c6b1")
const GOLD := Color("f7c469")
const DARK := Color("15283fe8")
const EDGE := Color("ffffff48")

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


var _photo := false
var _photo_row: VBoxContainer
var _status: PanelContainer
var _quick_backdrop: Button
var _mission_summary := ""
var _distance: Label
var _objective: Label
var _layout: Dictionary = {}
var _track_size := Vector2.ZERO
var _safe_bottom := 22.0
var _bind: InputBinder
var _key := "E"
var _quick_first: Button
var _map_button: Button
var _prompt_key: Label
var _compact := false
var _speed_panel: Control


func setup(spawns: Array, blocks: Dictionary, origin_px: Vector2, m_per_px: float) -> void:
	layer = 21
	mobile_ui = OS.has_feature("mobile") or OS.has_feature("android")
	ui_theme = Theme.new()
	ui_theme.default_font = preload("res://fonts/CampusUI.otf")
	ui_theme.default_font_size = 18
	_bind = get_parent().get_node_or_null("InputBinder") as InputBinder
	if not _bind:
		for child in get_parent().get_children():
			if child is InputBinder:
				_bind = child
				break
	if _bind:
		_bind.bindings_changed.connect(_refresh_keys)

	crosshair = ColorRect.new()
	crosshair.color = Color(PAPER, 0.8)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)
	spawn_opt = OptionButton.new()
	spawn_opt.visible = false
	for s in spawns:
		spawn_opt.add_item(str(s["name"]))
	spawn_opt.item_selected.connect(func(idx: int): spawn_selected.emit(idx))
	add_child(spawn_opt)

	radar = RadarMapControl.new()
	radar.theme = ui_theme
	radar.setup(blocks, origin_px, m_per_px)
	add_child(radar)
	_map_button = Button.new()
	_map_button.theme = ui_theme
	_map_button.tooltip_text = "校园地图"
	_map_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		var ring := _paper_box(Color.TRANSPARENT, 999, 0)
		if state != "normal":
			ring.set_border_width_all(4)
			ring.border_color = MINT if state == "hover" else GOLD
		_map_button.add_theme_stylebox_override(state, ring)
	_map_button.pressed.connect(_action.bind("map"))
	radar.add_child(_map_button)
	_map_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_button.add_to_group("campus_hud_target")
	_map_button.set_meta("reserved_for_hud", true)

	walk_button = _button("", DARK)
	walk_button.pressed.connect(_follow_tracker)
	walk_button.set_meta("reserved_for_hud", true)
	add_child(walk_button)
	var track := HBoxContainer.new()
	walk_button.add_child(track)
	_fill(track, 18)
	track.add_theme_constant_override("separation", 18)
	_objective = _label(track, "", 21, PAPER)
	_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective.clip_text = true
	_objective.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_distance = _label(track, "", 21, GOLD)

	_build_performance()
	_build_corner()
	_build_messages()
	_build_photo_controls()
	_build_quick_drawer()
	_refresh_keys()
	refresh_season(false)
	set_walk_mode(walk_mode)
	get_viewport().size_changed.connect(_resize)
	_resize()


func _paper_box(bg: Color, radius: int, pad: int, edged := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(pad)
	if edged:
		style.set_border_width_all(1)
		style.border_color = EDGE
		style.shadow_color = Color(INK, 0.22)
		style.shadow_size = 5
		style.shadow_offset = Vector2(0, 3)
	return style


func _panel(bg: Color, pad: int, interactive := false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme = ui_theme
	panel.add_theme_stylebox_override("panel", _paper_box(bg, 18, pad, true))
	if not interactive:
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		panel.add_to_group("campus_hud_target")
	return panel


func _label(parent: Control, text: String, points: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", points)
	parent.add_child(label)
	return label


func _button(title: String, bg: Color, points := 22) -> Button:
	var b := Button.new()
	b.text = title
	b.theme = ui_theme
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", points)
	for state in ["normal", "hover", "pressed"]:
		var color := bg if state == "normal" else (MINT if state == "hover" else GOLD)
		if title.is_empty() and state != "normal":
			# These actions contain their own light-on-dark labels.
			color = Color("25505c") if state == "hover" else Color("254262")
		elif color == bg and state != "normal":
			color = Color("b9ebe0")
		b.add_theme_stylebox_override(state, _paper_box(color, 17, 0, bg == DARK))
		var key: String = "font_color" if state == "normal" else "font_%s_color" % state
		b.add_theme_color_override(key, PAPER if color == DARK else INK)
	var outline := _paper_box(Color.TRANSPARENT, 17, 0)
	outline.border_color = GOLD if bg == DARK else INK
	outline.set_border_width_all(3)
	b.add_theme_stylebox_override("focus", outline)
	b.add_to_group("campus_hud_target")
	return b


func _fill(node: Control, margin: float) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.offset_left = margin
	node.offset_right = -margin


func _build_corner() -> void:
	vc_box = VBoxContainer.new()
	vc_box.theme = ui_theme
	vc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vc_box.add_theme_constant_override("separation", 14)
	add_child(vc_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	vc_box.add_child(row)
	var journal := _button("手帐", PAPER, 25 if mobile_ui else 21)
	journal.pressed.connect(_action.bind("journal"))
	btn_quick_pill = _button("快捷", DARK, 25 if mobile_ui else 21)
	btn_quick_pill.pressed.connect(func(): toggle_quick_drawer())
	btn_menu_pill = _button("菜单", DARK, 25 if mobile_ui else 21)
	btn_menu_pill.pressed.connect(func(): menu_requested.emit())
	for b: Button in [journal, btn_quick_pill, btn_menu_pill]:
		b.custom_minimum_size = Vector2(122, 100) if mobile_ui else Vector2(94, 58)
		b.set_meta("reserved_for_hud", true)
		row.add_child(b)

	_status = _panel(DARK, 15)
	vc_box.add_child(_status)
	var detail := VBoxContainer.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_child(detail)
	var numbers := HBoxContainer.new()
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(numbers)
	gta_cash_lbl = _label(numbers, "", 20, PAPER)
	gta_cash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gta_stars_lbl = _label(numbers, "", 18, GOLD)
	var bars := HBoxContainer.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", 10)
	detail.add_child(bars)
	_label(bars, "生命", 17, PAPER)
	gta_hp_bar = _make_load_bar(GOLD)
	bars.add_child(gta_hp_bar)
	_label(bars, "体力", 17, PAPER)
	gta_st_bar = _make_load_bar(MINT)
	bars.add_child(gta_st_bar)


func _build_messages() -> void:
	bot_bar = _panel(DARK, 10)
	add_child(bot_bar)
	var hints := VBoxContainer.new()
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_bar.add_child(hints)
	sub_label = _label(hints, "", 17, PAPER)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aerial_label = _label(hints, "", 18, GOLD)
	aerial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aerial_label.clip_text = true
	aerial_label.visible = false
	prompt_panel = _panel(DARK, 12)
	prompt_panel.visible = false
	add_child(prompt_panel)
	var prompt_row := HBoxContainer.new()
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_row.add_theme_constant_override("separation", 16)
	prompt_panel.add_child(prompt_row)
	_prompt_key = _label(prompt_row, "", 22, GOLD)
	prompt_label = _label(prompt_row, "", 23, PAPER)
	prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_label.clip_text = true
	prompt_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_panel = _panel(DARK, 14)
	toast_panel.visible = false
	add_child(toast_panel)
	toast_label = _label(toast_panel, "", 22, PAPER)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.max_lines_visible = 3
	toast_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _build_photo_controls() -> void:
	_photo_row = VBoxContainer.new()
	_photo_row.add_theme_constant_override("separation", 22)
	_photo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo_row)
	for item in [["filter", "切换滤镜"], ["capture", "拍摄"], ["photo", "退出"]]:
		var shutter: bool = item[0] == "capture"
		var b := _button(str(item[1]), GOLD if shutter else DARK, 28 if shutter else 23)
		b.custom_minimum_size = Vector2(148, 134 if shutter else 102)
		b.pressed.connect(_action.bind(str(item[0])))
		_photo_row.add_child(b)


func _build_quick_drawer() -> void:
	_quick_backdrop = Button.new()
	_quick_backdrop.focus_mode = Control.FOCUS_NONE
	var scrim := _paper_box(Color(INK, 0.32), 0, 0)
	for state in ["normal", "pressed", "hover"]:
		_quick_backdrop.add_theme_stylebox_override(state, scrim)
	_quick_backdrop.pressed.connect(toggle_quick_drawer.bind(0))
	add_child(_quick_backdrop)
	_quick_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quick_backdrop.hide()
	quick_drawer = _panel(PAPER, 24, true)
	quick_drawer.hide()
	add_child(quick_drawer)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	quick_drawer.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	_label(heading, "快捷操作", 30, INK).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button("收起", DARK)
	close.custom_minimum_size = Vector2(128, 86 if mobile_ui else 60)
	close.pressed.connect(toggle_quick_drawer.bind(0))
	heading.add_child(close)
	var sections := [
		["校园", [["tour", "下一站"], ["tp_classroom", "找教室"], ["tp_lobby", "回主楼"],
			["outfit", "换装"], ["companion", "同伴"], ["mission", "切换任务"]]],
		["取景", [["photo", "拍照"], ["camera_mode", "换视角"], ["aerial", "航拍"],
			["season", "换季"], ["lighting", "换光线"], ["rain", "晴雨"]]],
		["更多", [["radio", "换电台"], ["time_attack", "环校计时"], ["flip_car", "车辆回正"],
			["vice_mode", "霓虹夜景"], ["walk_hud", "切换界面"], ["edit_layout", "触控布局"]]],
	]
	for section in sections:
		_label(stack, str(section[0]), 19, Color("37685f"))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 16)
		stack.add_child(grid)
		for item in section[1]:
			var aid := str(item[0])
			var tile := _button(str(item[1]), MINT if aid == "photo" else Color("e3eae7"), 24 if mobile_ui else 21)
			tile.custom_minimum_size = Vector2(159, 94) if mobile_ui else Vector2(144, 64)
			tile.pressed.connect(_action.bind(aid))
			grid.add_child(tile)
			if not _quick_first:
				_quick_first = tile


func _action(action_id: String) -> void:
	if quick_open:
		toggle_quick_drawer(0)
	quick_action_triggered.emit(action_id)


func toggle_quick_drawer(force_state: int = -1) -> bool:
	quick_open = (not quick_open if force_state < 0 else force_state == 1) and not _photo
	quick_drawer.visible = quick_open
	_quick_backdrop.visible = quick_open
	if quick_open:
		_resize_drawer(get_viewport().get_visible_rect().size)
		if not mobile_ui:
			_quick_first.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused and quick_drawer.is_ancestor_of(focused):
			focused.release_focus()
	_sync_display()
	return quick_open


func _refresh_keys() -> void:
	_key = OS.get_keycode_string(_bind.get_keycode("interact")) if _bind else "E"
	var keys := PackedStringArray()
	if _bind:
		for pair in [["interact", "互动"], ["camera_mode", "视角"], ["quick_wheel", "快捷"], ["menu", "菜单"]]:
			keys.append("%s  %s" % [OS.get_keycode_string(_bind.get_keycode(str(pair[0]))), str(pair[1])])
	sub_label.text = "      ".join(keys) if not keys.is_empty() else "E  互动      V  视角      Tab  快捷      F1  菜单"


func set_touch_ui(enabled: bool) -> void:
	if mobile_ui != enabled:
		mobile_ui = enabled
		_track_size.y = 82 if mobile_ui else 56
		_resize()
	_sync_display()


func set_photo_controls(enabled: bool) -> void:
	if enabled == _photo:
		return
	_photo = enabled
	if quick_open:
		toggle_quick_drawer(0)
	_sync_display()


func set_walk_mode(enabled: bool) -> void:
	walk_mode = enabled
	_sync_display()


func set_activity_controls(active: bool) -> void:
	if active != activity_controls:
		activity_controls = active
		_sync_display()


func _sync_display() -> void:
	_compact = walk_mode and not activity_controls
	var exploring := not _photo and not quick_open
	_photo_row.visible = _photo
	radar.visible = exploring
	walk_button.visible = exploring
	vc_box.visible = exploring
	_status.visible = not _compact
	fps_pill.visible = exploring and (not walk_mode or perf_visible)
	perf_panel.visible = exploring and perf_visible
	sub_label.visible = not mobile_ui and not walk_mode
	bot_bar.visible = exploring and (sub_label.visible or aerial_label.visible)
	if not exploring:
		crosshair.hide()
		prompt_panel.hide()


func refresh_season(autumn: bool) -> void:
	stop_season = "金秋" if autumn else "盛夏"
	_refresh_tracker()


func show_stop(index: int, title: String, autumn: bool) -> void:
	stop_text = "%02d  %s" % [index, title]
	refresh_season(autumn)


func set_mission_summary(text: String) -> void:
	if text == _mission_summary:
		return
	_mission_summary = text
	_refresh_tracker()


func _follow_tracker() -> void:
	if not _mission_summary.is_empty():
		_action("journal")
	elif radar.has_m:
		_action("map")
	else:
		_action("tour")


func _refresh_tracker() -> void:
	var title := _mission_summary.replace(" | ", "  ·  ")
	var suffix := "手帐"
	if mobile_ui:
		title = title.replace("按住Space漂移", "按住漂移")
	if radar.has_m:
		var delta := radar.m_pos - radar.player_p
		suffix = "%d m" % roundi(Vector2(delta.x, delta.z).length())
		if title.is_empty():
			title = "导航中"
	elif title.is_empty():
		title = "%s  ·  %s" % [stop_season, stop_text]
		suffix = "下一站"
	if title == _objective.text and suffix == _distance.text:
		return
	_objective.text = title
	_distance.text = suffix
	walk_button.tooltip_text = title + "   " + suffix
	var font := ui_theme.default_font
	var width := font.get_string_size(title + suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	_track_size = Vector2(clampf(ceilf(width) + 66.0, 230.0, 620.0), 82 if mobile_ui else 56)
	_position_tracker(get_viewport().get_visible_rect().size)


func _build_performance() -> void:
	fps_pill = _button("", DARK)
	fps_pill.tooltip_text = "性能详情"
	fps_pill.pressed.connect(toggle_perf_panel)
	add_child(fps_pill)
	var row := HBoxContainer.new()
	fps_pill.add_child(row)
	_fill(row, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 9)
	fps_dot = ColorRect.new()
	fps_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_dot.custom_minimum_size = Vector2(7, 7)
	fps_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fps_dot.color = MINT
	row.add_child(fps_dot)
	fps_pill_lbl = _label(row, "FPS", 17, PAPER)
	perf_panel = _panel(DARK, 16, true)
	add_child(perf_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	perf_panel.add_child(stack)
	perf_fps_lbl = _label(stack, "", 17, MINT)
	perf_sparkline = FpsSparkline.new()
	perf_sparkline.custom_minimum_size = Vector2(0, 40)
	stack.add_child(perf_sparkline)
	perf_gpu_lbl = _label(stack, "", 17, PAPER)
	perf_gpu_bar = _make_load_bar()
	stack.add_child(perf_gpu_bar)
	perf_cpu_lbl = _label(stack, "", 17, PAPER)
	perf_cpu_bar = _make_load_bar()
	stack.add_child(perf_cpu_bar)
	perf_mem_lbl = _label(stack, "", 17, PAPER)


func _make_load_bar(tint: Color = MINT) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(0, 7)
	bar.add_theme_stylebox_override("background", _paper_box(Color("ffffff35"), 4, 0))
	bar.add_theme_stylebox_override("fill", _paper_box(tint, 4, 0))
	return bar


func toggle_perf_panel() -> bool:
	perf_visible = not perf_visible
	_sync_display()
	return perf_visible


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	toast_timer = 3.0


func _resize() -> void:
	var vp := get_viewport().get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	_safe_left = 28.0
	_safe_right = 28.0
	_safe_top = 24.0
	_safe_bottom = 22.0
	if OS.has_feature("mobile") and win.x > 0 and win.y > 0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area():
			_safe_left += safe.position.x * vp.x / win.x
			_safe_right += maxf(0, win.x - safe.end.x) * vp.x / win.x
			_safe_top += safe.position.y * vp.y / win.y
			_safe_bottom += maxf(0, win.y - safe.end.y) * vp.y / win.y
	crosshair.size = Vector2(4, 4)
	crosshair.position = vp * 0.5 - crosshair.size * 0.5
	vc_box.size = vc_box.get_combined_minimum_size()
	vc_box.position = Vector2(vp.x - _safe_right - vc_box.size.x, _safe_top)
	_photo_row.size = _photo_row.get_combined_minimum_size()
	_photo_row.position = Vector2(vp.x - _safe_right - _photo_row.size.x, (vp.y - _photo_row.size.y) * 0.5)
	_resize_drawer(vp)
	prompt_panel.position = Vector2((vp.x - prompt_panel.size.x) * 0.5, vp.y - _safe_bottom - 192)
	toast_panel.size = Vector2(minf(740, vp.x * 0.39), 58)
	toast_panel.position = Vector2((vp.x - toast_panel.size.x) * 0.5, _safe_top)
	bot_bar.size = Vector2(550, 46)
	bot_bar.position = Vector2((vp.x - bot_bar.size.x) * 0.5, vp.y - _safe_bottom - 50)
	apply_custom_layout(_layout, vp)


func _resize_drawer(vp: Vector2) -> void:
	quick_drawer.size = quick_drawer.get_combined_minimum_size()
	var room := vp.y - _safe_top - _safe_bottom
	var fit := minf(1.0, room / maxf(1.0, quick_drawer.size.y))
	quick_drawer.scale = Vector2.ONE * fit
	quick_drawer.position = Vector2(vp.x - _safe_right - quick_drawer.size.x * fit, _safe_top + (room - quick_drawer.size.y * fit) * 0.5)


func get_layout_descriptors(_vp_sz: Vector2) -> Array:
	var map_size := Vector2.ONE * (220.0 if mobile_ui else 194.0)
	var fps_size := Vector2(196, 84 if mobile_ui else 52)
	var top := Vector2(_safe_left, _safe_top)
	return [
		{"id": "radar", "label": "校园地图", "default_pos": top + map_size * 0.5, "default_size": map_size},
		{"id": "fps_pill", "label": "性能", "default_pos": top + Vector2(map_size.x + 16, 0) + fps_size * 0.5, "default_size": fps_size},
	]


func apply_custom_layout(layout: Dictionary, vp_sz: Vector2) -> void:
	_layout = layout.duplicate(true)
	var occupied := Rect2(vc_box.position, Vector2(vc_box.size.x, 212)).grow(10)
	for desc in get_layout_descriptors(vp_sz):
		var entry: Dictionary = layout.get(desc.id, {})
		var scaling := clampf(float(entry.get("scale", 1.0)), 0.7, 1.8)
		var sz: Vector2 = desc.default_size * scaling
		var pos: Vector2 = desc.default_pos
		var center := Vector2(float(entry.get("nx", pos.x / vp_sz.x)) * vp_sz.x, float(entry.get("ny", pos.y / vp_sz.y)) * vp_sz.y)
		var target: Control = radar if desc.id == "radar" else fps_pill
		target.size = sz
		target.position = (center - sz * 0.5).clamp(Vector2(_safe_left, _safe_top), vp_sz - sz - Vector2(_safe_right, _safe_bottom))
		if target.get_rect().intersects(occupied):
			target.position.y = occupied.end.y
		target.modulate.a = clampf(float(entry.get("alpha", 1.0)), 0.25, 1.0)
		if target == fps_pill:
			fps_pill_lbl.add_theme_font_size_override("font_size", maxi(13, roundi(17 * scaling)))
			if target.get_rect().intersects(radar.get_rect().grow(10)):
				target.position.x = radar.get_rect().end.x + 12 if radar.get_rect().end.x + 12 + sz.x < vp_sz.x - _safe_right else radar.position.x - sz.x - 12
	_position_tracker(vp_sz)


func _place_perf_panel(vp_sz: Vector2) -> void:
	perf_panel.size = Vector2(400, 220)
	var below := fps_pill.get_rect().end.y + 12
	if below + perf_panel.size.y > vp_sz.y - _safe_bottom:
		below = fps_pill.position.y - perf_panel.size.y - 12
	perf_panel.position = Vector2(clampf(fps_pill.position.x, _safe_left, vp_sz.x - _safe_right - perf_panel.size.x), below)
	if perf_panel.get_rect().intersects(walk_button.get_rect().grow(8)):
		var room_below := walk_button.get_rect().end.y + 12
		perf_panel.position.y = room_below if room_below + perf_panel.size.y < vp_sz.y - _safe_bottom else walk_button.position.y - perf_panel.size.y - 12


func _position_tracker(vp: Vector2) -> void:
	walk_button.size = _track_size
	var x := minf(radar.position.x, vp.x - _safe_right - _track_size.x)
	var y := radar.get_rect().end.y + 12
	if y + _track_size.y > vp.y - _safe_bottom:
		y = radar.position.y - _track_size.y - 12
	walk_button.position = Vector2(x, y)
	if fps_pill.get_rect().grow(8).intersects(walk_button.get_rect()):
		var right := radar.get_rect().end.x + 12
		var left := radar.position.x - fps_pill.size.x - 12
		fps_pill.position = Vector2(right if right + fps_pill.size.x <= vp.x - _safe_right else left, radar.position.y)
	_place_perf_panel(vp)


func _set_prompt(text: String) -> void:
	prompt_panel.visible = not text.is_empty() and text != _mission_summary and not _photo and not quick_open
	if not prompt_panel.visible:
		return
	var body := text.trim_prefix("[交互]").trim_prefix("[E]").strip_edges()
	if mobile_ui:
		body = body.replace("或 [左键] ", "").replace(" · [Backspace] 球回球场", "").replace("[E]", "互动")
	else:
		body = body.replace("[E]", "[%s]" % _key)
	var action := ("互动" if mobile_ui else _key) if text.begins_with("[") else ""
	if prompt_label.text == body and _prompt_key.text == action:
		return
	_prompt_key.visible = not action.is_empty()
	_prompt_key.text = action
	prompt_label.text = body
	var width := ui_theme.default_font.get_string_size(body + action, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	prompt_panel.size = Vector2(clampf(ceilf(width) + 54, 140, 740), 64)
	var vp := get_viewport().get_visible_rect().size
	prompt_panel.position = Vector2((vp.x - prompt_panel.size.x) * 0.5, vp.y - _safe_bottom - 192)


func update_hud(dt: float, _telemetry: String, prompt_text: String, player_pos: Vector3, yaw: float,
		landmarks: Array, discovered_cnt: int, show_crosshair: bool, perf: Dictionary = {},
		veh_pts: Array = [], has_m_target: bool = false, m_target: Vector3 = Vector3.ZERO, extra_markers: Array = []) -> void:
	crosshair.visible = show_crosshair and not quick_open and not _photo
	if not is_instance_valid(_speed_panel):
		_speed_panel = get_tree().get_first_node_in_group("campus_speedometer") as Control
	var driving := _speed_panel != null and _speed_panel.is_visible_in_tree()
	bot_bar.visible = not driving and not _photo and not quick_open and (aerial_label.visible or sub_label.visible)
	_set_prompt(prompt_text)
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - dt)
		toast_panel.modulate.a = minf(1.0, toast_timer * 5.0)
		toast_panel.visible = toast_timer > 0.0
	radar_accum += dt
	if radar_accum < 0.066 or not radar.visible:
		return
	radar_accum = 0.0
	radar.update_state(player_pos, yaw, landmarks, discovered_cnt, veh_pts, has_m_target, m_target, extra_markers)
	_refresh_tracker()
	if (fps_pill.visible or perf_visible) and not perf.is_empty():
		var f_val: int = int(perf.get("fps", 60))
		var g_ms: float = float(perf.get("gpu_ms", 0.0))
		var c_ms: float = float(perf.get("cpu_ms", 0.0))
		var ms_show: float = maxf(g_ms, c_ms)
		if ms_show < 0.2:
			ms_show = 1000.0 / float(maxi(1, f_val))
		var soc_s: String = str(perf.get("soc", "GPU"))
		fps_pill_lbl.text = "%d FPS  ·  %.0f ms" % [f_val, ms_show]
		var dot_c := Color(0.24, 0.96, 0.58) if f_val >= 55 else (Color(1.0, 0.80, 0.24) if f_val >= 40 else Color(1.0, 0.34, 0.38))
		fps_dot.color = dot_c

		if perf_visible:
			var f1_val: int = int(perf.get("fps_1pct", 60))
			perf_fps_lbl.text = "%s   %d FPS   1%%低 %d   渲染 %d%%" % [soc_s, f_val, f1_val, int(perf.get("fsr_pct", 100))]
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
	gta_cash_lbl.text = "%s    ¥ %d" % [rpg.get_clock_str(), rpg.cash]
	gta_stars_lbl.text = "警戒 %d/5" % rpg.wanted_stars if rpg.wanted_stars else ""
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

	func _offset(point: Vector3, zoom: float) -> Vector2:
		return Vector2(point.x - player_p.x, point.z - player_p.z) * zoom

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(center.x, center.y) - 6.0
		var zoom := radius / 138.0
		var font := get_theme_default_font()
		draw_circle(center + Vector2(0, 3), radius + 6.0, Color(INK, 0.32), true, -1, true)
		draw_circle(center, radius + 4.0, PAPER, true, -1, true)
		draw_circle(center, radius, Color("cee1d6"), true, -1, true)
		# North stays up. Clip only footprints that straddle the paper map's rim.
		var edge := PackedVector2Array()
		for i in range(48):
			edge.append(center + Vector2.from_angle(TAU * i / 48.0) * radius)
		for r in rects:
			var block := Rect2(center + (r.position - Vector2(player_p.x, player_p.z)) * zoom, r.size * zoom)
			var delta := (block.get_center() - center).abs()
			if (delta - block.size * 0.5).max(Vector2.ZERO).length() > radius:
				continue
			var fill := Color("91afa8")
			if (delta + block.size * 0.5).length() <= radius:
				draw_rect(block, fill)
				draw_rect(block, Color("edf4e9"), false, 1.3)
			else:
				var polygon := PackedVector2Array([block.position, Vector2(block.end.x, block.position.y), block.end, Vector2(block.position.x, block.end.y)])
				for part in Geometry2D.intersect_polygons(polygon, edge):
					if part.size() >= 3:
						draw_colored_polygon(part, fill)
		for lm in lm_list:
			var point := _offset(lm["pos"], zoom)
			if point.length() < radius - 6:
				draw_circle(center + point, 5.2, INK, true, -1, true)
				draw_circle(center + point, 3.4, GOLD if lm["found"] else PAPER, true, -1, true)
		for vehicle in veh_list:
			var point := _offset(vehicle["pos"], zoom)
			if point.length() < radius - 6:
				draw_rect(Rect2(center + point - Vector2(4, 3), Vector2(8, 6)), Color("245883"))
		for marker in vc_markers:
			var point := _offset(marker["pos"], zoom)
			if point.length() < radius - 6:
				var tint := Color("aa506d") if marker["kind"] == "spray" else (Color("bb7423") if marker["kind"] == "prop_owned" else Color("107361"))
				draw_circle(center + point, 4.0, tint, true, -1, true)
		var target := center + _offset(m_pos, zoom).limit_length(radius - 10.0)
		var north := center + Vector2(0, -radius + 10)
		if has_m and target.distance_to(north) < 24:
			north.x += 25.0 if target.x <= center.x else -25.0
		draw_circle(north, 12.0, INK, true, -1, true)
		draw_string(font, north + Vector2(-12, 6), "N", HORIZONTAL_ALIGNMENT_CENTER, 24, 15, PAPER)
		var badge := Vector2(100.0, 26.0)
		var caption := center + Vector2(0, radius - 13)
		draw_line(caption - Vector2(39, 0), caption + Vector2(39, 0), INK, badge.y)
		for side in [-1, 1]:
			draw_circle(caption + Vector2(side * 39, 0), 13, INK, true, -1, true)
		draw_string(font, caption + Vector2(-50, 6), "地图 %d/%d" % [disc_cnt, lm_list.size()], HORIZONTAL_ALIGNMENT_CENTER, badge.x, 16, PAPER)
		if has_m:
			if absf(target.x - caption.x) < 60 and target.y > caption.y - 24:
				target.y = caption.y - 24
			if target.distance_to(center) > 1.0:
				draw_dashed_line(center, target, INK, 3, 6)
			var diamond := PackedVector2Array([target + Vector2.UP * 10, target + Vector2.RIGHT * 9, target + Vector2.DOWN * 10, target + Vector2.LEFT * 9])
			draw_colored_polygon(diamond, GOLD)
			diamond.append(diamond[0])
			draw_polyline(diamond, INK, 2.4, true)
		var forward := Vector2(-sin(player_yaw), -cos(player_yaw))
		var right := forward.rotated(PI * 0.5)
		var tail := center - forward * 9
		var arrow := PackedVector2Array([center + forward * 14, tail + right * 10, center - forward * 5, tail - right * 10])
		draw_colored_polygon(arrow, MINT)
		arrow.append(arrow[0])
		draw_polyline(arrow, INK, 2.6, true)
