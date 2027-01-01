extends CanvasLayer
## The cover is laid over the actual campus camera, never a substituted photograph.
signal play_requested
signal route_requested
signal settings_requested
const FACE = preload("res://fonts/CampusUI.otf")
const PAPER := Color("f8f6ef")
const INK := Color("15283f")
const GOLD := Color("f7c469")
var resume_button: Button
var detail: Label
var route_button: Button

func _ready() -> void:
	layer = 26
	var shade := TextureRect.new()
	var paint := GradientTexture2D.new()
	paint.width = 512
	paint.height = 4
	paint.gradient = Gradient.new()
	paint.gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.61, 1.0])
	paint.gradient.colors = PackedColorArray([Color("10223af8"), Color("10223acb"), Color("10223a37"), Color("10223a09")])
	shade.texture = paint
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 134
	col.offset_right = 614
	col.offset_top = -322
	col.offset_bottom = 322
	col.add_theme_constant_override("separation", 14)
	shade.add_child(col)
	_label(col, "蓝 光 中 学     /     校 园 手 帐", 25, GOLD)
	_label(col, "拾 光", 116, PAPER)
	detail = _label(col, "", 25, PAPER)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 44
	col.add_child(spacer)
	resume_button = _button(col, "进入校园", true)
	resume_button.pressed.connect(func(): play_requested.emit())
	route_button = _button(col, "放学路上   /   散步路线")
	route_button.pressed.connect(func(): route_requested.emit())
	_button(col, "声音与操作").pressed.connect(func(): settings_requested.emit())

func refresh(count: int, total: int, returning: bool, walking: bool) -> void:
	detail.text = "已走过 %d / %d 处地点" % [count,total] if returning else "从主楼前的广场出发"
	resume_button.text = "继续漫游" if returning else "进入校园"
	route_button.text = "继续散步   /   放学路上" if walking else "放学路上   /   散步路线"
	show()
	resume_button.grab_focus()

func _label(col: VBoxContainer, text: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font",FACE)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	col.add_child(label)
	return label

func _button(col: VBoxContainer, text: String, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(450,84)
	b.add_theme_font_override("font",FACE)
	b.add_theme_font_size_override("font_size",29)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(12)
		style.bg_color = PAPER if main else Color("182f48dc")
		if key == "hover": style.bg_color = GOLD if main else Color("27566a")
		if key == "pressed": style.bg_color = Color("48c6b1")
		if key == "focus":
			style.draw_center = false
			style.set_border_width_all(4)
			style.expand_margin_left = 4
			style.expand_margin_right = 4
			style.expand_margin_top = 4
			style.expand_margin_bottom = 4
			style.border_color = GOLD
		b.add_theme_stylebox_override(key,style)
		b.add_theme_color_override("font_" + key + "_color",INK if main or key == "pressed" else PAPER)
	b.add_theme_color_override("font_color",INK if main else PAPER)
	col.add_child(b)
	return b
