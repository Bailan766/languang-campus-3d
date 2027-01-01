extends RefCounted

## Coordinates are in the registered R2 plan until converted to world metres.
## All four floors of a wing share the same footprint, with distinct door states.
var blocks: Array = []
var rooms: Dictionary = {}
var step_height := 4.05
var levels := 4
var level := 0
var active_block := ""
var panel: PanelContainer
var selection := 0
var buttons: Array[Button] = []
var floor_buttons: Array[Button] = []
var subjects := ["数学", "语文", "物理", "英语", "地理", "化学", "历史", "美术"]


func configure(game, plan: Dictionary) -> void:
	blocks = plan["blocks"]
	step_height = float(plan["floor_height"])
	levels = int(plan["floors"])
	for block: Dictionary in blocks:
		var edges: Array = block.edges
		var front := float(block.front)
		var s := float(block.side)
		block.end = float(game.layout_data.blocks[block.key].rect[1])
		block.lift = (float(edges.back()) + float(block.end)) * 0.5
		game._add_px_collider(edges.back(), block.end, front - 28*s, front, 16.0)
		for x in edges + [block.end]:
			game._add_px_collider(x - 0.52, x + 0.52, front + 6.15*s, front + 7.54*s, 16.0)
		for i in block.rooms.size():
			var mid := (float(edges[i]) + float(edges[i+1])) * 0.5
			var scale_x := (float(edges[i+1]) - float(edges[i])) / 33.0
			var pivot := mid + 7.0*s*scale_x
			var px := mid + 10.0*s*scale_x
			for wall in [[479.5,480.85,759.5,789.0],[511.15,512.5,759.5,789.0],
					[480.85,511.15,759.25,760.6],[480.85,503.0,784.95,787.1],[509,511.15,784.95,787.1]]:
				game._add_px_collider(mid+(wall[0]-496)*s*scale_x, mid+(wall[1]-496)*s*scale_x,
					front+(wall[2]-787)*s, front+(wall[3]-787)*s, 16.0)
			for fl in levels:
				var number := 100*(fl+1) + int(block.rooms[i])
				var pos: Vector3 = game._px_to_world(px, front + s*3.9)
				pos.y = 0.085 + fl*step_height
				var hinge: Vector3 = game._px_to_world(pivot, front - s*0.9)
				hinge.y = pos.y-0.005
				rooms[number] = {"number":number, "block":block.key, "label":block.label, "floor":fl,
					"subject":subjects[(number%100-1+fl*3)%subjects.size()], "landing":pos,
					"hinge":hinge, "width":1.90*scale_x, "side":s, "mid":mid, "sx":scale_x, "front":front}


func register_doors(root: Node, interactions: CampusInteractions) -> void:
	var nodes := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		nodes[str(mi.name)] = mi
	for number in rooms:
		var room: Dictionary = rooms[number]
		var key := "Door_Classroom1" if number == 101 else "TeachingDoor_%d" % number
		var door := nodes.get(key) as Node3D
		if not door or door.global_position.distance_to(room.hinge) > 0.025:
			push_error("Classroom hinge mismatch for " + key)
			continue
		var spot: Vector3 = room.landing
		spot.z -= float(room.side)*1.22
		spot.y += 1.05
		var state := {"id": "classroom" if number == 101 else str(number),
			"number":number, "label":"%s %d · %s" % [room.label, number, room.subject],
			"node":door, "open":false, "angle":0.0, "target":0.0, "pos":spot,
			"rest":door.rotation.y, "side":room.side, "width":room.width, "hinge":room.hinge}
		room.door = state
		interactions.door_nodes.append(state)


func contains(block: Dictionary, p: Vector2, margin := 0.0) -> bool:
	var depth := (p.y-float(block.front))*float(block.side)
	return p.x >= float(block.edges[0])-margin and p.x <= float(block.end)+margin and depth >= -28.0-margin and depth <= 7.6+margin


func ground(p: Vector2) -> float:
	for block: Dictionary in blocks:
		if contains(block,p):
			return 0.085 + (level*step_height if active_block == block.key else 0.0)
	return -1.0


func near_lift(p: Vector2) -> String:
	for block: Dictionary in blocks:
		var d := (p.y-float(block.front))*float(block.side)
		if d > 0.0 and d < 6.9 and absf(p.x-float(block.lift)) < 4.6:
			return block.key
	return ""


func door_hit(p: Vector2, radius: float, height: float) -> bool:
	var fl := clampi(floori(height/step_height), 0, levels-1)
	if height-fl*step_height > 2.61:
		return false
	for block: Dictionary in blocks:
		if not contains(block, p, 1.5) or absf(p.y-float(block.front)) > 9.0:
			continue
		for suffix in block.rooms:
			var room: Dictionary = rooms[100*(fl+1)+int(suffix)]
			if not room.has("door") or absf(p.x-float(room.mid)) > 17.0:
				continue
			var start := Vector2(float(room.mid)+7.0*room.side*room.sx, float(room.front)-0.9*room.side)
			var end := start + Vector2(float(room.width)*room.side/metres,0).rotated(-float(room.door.angle))
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,start,end))*metres < radius+0.035:
				return true
	return false


var metres := 0.3208364643913673

func blocked(p: Vector2, height: float) -> bool:
	for block: Dictionary in blocks:
		if not contains(block,p,2.0):
			continue
		var d := (p.y-float(block.front))*float(block.side)
		if level > 0 and active_block == block.key:
			if d > 6.0 or p.x < float(block.edges[0])+1.6 or p.x > float(block.end)-1.6:
				return true
		if door_hit(p,0.36,height):
			return true
		if d > -2.0 or d < -27.5 or height-level*step_height > 1.0:
			continue
		for i in block.rooms.size():
			var room: Dictionary = rooms[100+int(block.rooms[i])]
			var x := (p.x-float(room.mid))*float(room.side)/float(room.sx)+496.0
			var z := d+787.0
			if x < 479.5 or x > 512.5:
				continue
			if x > 482.9 and x < 486.7 and z > 771.7 and z < 777.3:
				return true
			if x > 508.1 and z > 767.8 and z < 781.1:
				return true
			for row in [764.2,769.7,777.6,781.9]:
				if absf(z-row) > 2.30:
					continue
				for col in [490.0,496.0,502.0]:
					var dx := x-float(col)+(2.6 if row == 781.9 else 0.0)
					if dx > -1.9 and dx < 3.12:
						return true
	return false


func camera_limit(p: Vector2, origin: Vector3, dir: Vector3, distance: float, to_px: Callable) -> float:
	for block: Dictionary in blocks:
		if not contains(block,p,15.0):
			continue
		if contains(block,p):
			var y := level*step_height
			if dir.y > 0.001:
				distance = minf(distance,maxf(.2,(y+3.22-origin.y)/dir.y))
			elif dir.y < -0.001:
				distance = minf(distance,maxf(.2,(y+.24-origin.y)/dir.y))
		var t := 0.1
		while t < distance:
			var sample := origin+dir*t
			if door_hit(to_px.call(sample.x,sample.z),0.13,sample.y):
				return maxf(0.15,t-0.15)
			t += .10
		break
	return distance


func _button(title: String, width: int, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(width, 50)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(callback)
	return b


func build_directory(game) -> void:
	panel = PanelContainer.new()
	panel.name = "RoomDirectory"
	panel.theme = game.hud.ui_theme
	var style := StyleBoxFlat.new()
	style.bg_color = Color("102738fa")
	style.set_corner_radius_all(16)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -378
	panel.offset_right = 378
	panel.offset_top = -318
	panel.offset_bottom = 318
	game.hud.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Label.new()
	title.text = "教学区  /  选择教室"
	title.add_theme_font_size_override("font_size", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("返回", 98, game._close_directory))
	var floors := HBoxContainer.new()
	floors.add_theme_constant_override("separation", 8)
	column.add_child(floors)
	for fl in levels:
		var b := _button("%d 楼" % (fl+1), 170, _select_floor.bind(fl))
		floors.add_child(b)
		floor_buttons.append(b)
	for block: Dictionary in blocks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = block.label
		label.custom_minimum_size = Vector2(118,0)
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_color_override("font_color", Color("efcf94"))
		row.add_child(label)
		column.add_child(row)
		var order: Array = block.rooms.duplicate()
		order.sort()
		for suffix in order:
			var b := _button("", 138, _go.bind(game, int(suffix)))
			b.set_meta("suffix",suffix)
			row.add_child(b)
			buttons.append(b)
	var hint := Label.new()
	hint.text = "到达门外后按 E 或点「互动」开门。走廊尽头可换楼层。"
	hint.add_theme_font_size_override("font_size", 18)
	column.add_child(hint)
	panel.hide()


func _go(game, suffix: int) -> void:
	game._visit_room((selection+1)*100+suffix)


func _select_floor(fl: int) -> void:
	selection = fl
	for i in floor_buttons.size():
		floor_buttons[i].disabled = i == selection
	for button in buttons:
		var n := 100*(selection+1) + int(button.get_meta("suffix"))
		button.text = "%d  %s" % [n, rooms[n].subject]


func show_directory() -> void:
	_select_floor(level)
	panel.show()
	if not buttons.is_empty(): buttons[0].grab_focus()
