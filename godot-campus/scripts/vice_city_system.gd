extends Node3D
class_name ViceCitySystem

## GTA Vice City 1986 Open-World Campus System (v6.0.0):
##   - Pay 'n' Spray Garage (drive in -> spray mist + repaint metallic/neon + full repair + clear 5 wanted stars)
##   - Campus Empire: 4 buyable landmark properties generating passive income + glowing spinning $ pickup pillars
##   - 6 Unique Stunt Jump Ramps with 0.45x slow-motion cinematic camera & air-distance bonuses
##   - Vice City 1986 Neon Mode toggle (Miami palms + pink/cyan neon arch strips; off in clean photoreal default)
##   - 15 Hidden Jade Packages + 4 Payphone Missions + Vice City Cheats + Wasted/Busted/Mission Passed Banners

signal status_toast(msg: String)
signal cash_earned(amount: int)
signal vice_mode_changed(enabled: bool)
signal lighting_override_requested(idx: int)
signal mission_banner_requested(title: String, subtitle: String, tone: Color)

const SAVE_V6_PATH := "user://languang_v6_save.json"

const PAY_N_SPRAY_PX := Vector2(1290.0, 1045.0)
const PAYPHONE_SPOTS_PX := [
	Vector2(1470.0, 1086.0),
	Vector2(745.0, 865.0),
	Vector2(1195.0, 625.0),
	Vector2(560.0, 425.0),
]

const PROPERTY_SPECS := [
	{"id": "tuck",   "name": "蓝光精品小卖部", "price": 500,  "income": 40,  "px": Vector2(525.0, 385.0)},
	{"id": "garage", "name": "林荫超跑俱乐部", "price": 1200, "income": 100, "px": Vector2(1235.0, 1045.0)},
	{"id": "court",  "name": "南侧冠军篮球馆", "price": 2000, "income": 160, "px": Vector2(1315.0, 825.0)},
	{"id": "lounge", "name": "主楼空中观景台", "price": 3500, "income": 300, "px": Vector2(781.5, 735.0)},
]

const STUNT_RAMP_SPECS := [
	{"name": "林荫极速飞跃台",   "px": Vector2(960.0, 1098.0),  "yaw": 1.57,  "len": 6.2, "h": 1.45},
	{"name": "大道东门腾空台",   "px": Vector2(1380.0, 1098.0), "yaw": 1.57,  "len": 6.0, "h": 1.40},
	{"name": "操场看台飞檐坡",   "px": Vector2(1170.0, 460.0),  "yaw": 0.0,   "len": 6.4, "h": 1.55},
	{"name": "西翼广场腾龙跳台", "px": Vector2(615.0, 895.0),   "yaw": 1.57,  "len": 5.8, "h": 1.35},
	{"name": "东翼环校直道跳台", "px": Vector2(1125.0, 665.0),  "yaw": 0.0,   "len": 6.0, "h": 1.40},
	{"name": "后园中轴彩虹飞跃", "px": Vector2(789.0, 320.0),   "yaw": 3.14,  "len": 6.5, "h": 1.60},
]

const JADE_SPOTS_PX := [
	Vector2(781.5, 620.0), Vector2(835.0, 740.0), Vector2(725.0, 740.0),
	Vector2(490.0, 815.0), Vector2(540.0, 620.0), Vector2(1015.0, 620.0),
	Vector2(1355.0, 745.0), Vector2(1245.0, 520.0), Vector2(1425.0, 340.0),
	Vector2(789.0, 240.0), Vector2(630.0, 285.0), Vector2(945.0, 285.0),
	Vector2(1545.0, 1110.0), Vector2(880.0, 1110.0), Vector2(1180.0, 910.0),
]

const VICE_PAINTS := [
	{"name": "迈阿密霓虹粉", "col": Color(0.98, 0.24, 0.64)},
	{"name": "比斯坎海滩青", "col": Color(0.08, 0.86, 0.90)},
	{"name": "法拉利焰红",   "col": Color(0.90, 0.10, 0.14)},
	{"name": "午夜紫罗兰",   "col": Color(0.46, 0.16, 0.84)},
	{"name": "香槟金属金",   "col": Color(0.92, 0.74, 0.28)},
	{"name": "珊瑚日落橙",   "col": Color(0.98, 0.44, 0.14)},
	{"name": "珠光宝石蓝",   "col": Color(0.14, 0.42, 0.96)},
	{"name": "纯白清漆典藏", "col": Color(0.95, 0.96, 0.98)},
]

var spray_pos := Vector3.ZERO
var spray_cd: float = 0.0
var spray_paint_idx: int = 0
var spray_smoke: GPUParticles3D

var properties: Array[Dictionary] = []
var stunt_ramps: Array[Dictionary] = []
var stunt_active: bool = false
var stunt_start_pos := Vector3.ZERO
var stunt_peak_h: float = 0.0
var stunt_timer: float = 0.0
var completed_stunts: Array[int] = []

var jade_nodes: Array[Node3D] = []
var jade_positions: Array[Vector3] = []
var collected_jade: Array[int] = []

var payphone_positions: Array[Vector3] = []
var payphone_idx: int = -1
var payphone_timer: float = 0.0
var payphone_target := Vector3.ZERO

var vice_mode_enabled: bool = false
var vice_decor_group: Node3D
var firework_particles: GPUParticles3D

var armor: float = 50.0
var income_accum: float = 0.0

var banner_layer: CanvasLayer
var banner_panel: PanelContainer
var banner_title: Label
var banner_sub: Label
var banner_timer: float = 0.0

var sfx_spray_player: AudioStreamPlayer
var sfx_cash_player: AudioStreamPlayer
var ground_callable: Callable
var px_callable: Callable
var banner_font: SystemFont


func setup_vice_city(px_to_world: Callable, ground_fn: Callable) -> void:
	px_callable = px_to_world
	ground_callable = ground_fn

	banner_font = SystemFont.new()
	banner_font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])

	_setup_audio()
	_setup_banner_overlay()
	_build_pay_n_spray(px_to_world, ground_fn)
	_build_properties(px_to_world, ground_fn)
	_build_stunt_ramps(px_to_world, ground_fn)
	_build_jade_packages(px_to_world, ground_fn)
	_build_payphones(px_to_world, ground_fn)
	_build_vice_neon_decor(px_to_world, ground_fn)
	_build_fireworks()
	load_v6_state()
	set_vice_mode(vice_mode_enabled, false)


func _setup_audio() -> void:
	sfx_spray_player = AudioStreamPlayer.new()
	sfx_spray_player.bus = GameSettings.SFX_BUS
	if ResourceLoader.exists("res://audio/sfx_spray.wav"):
		sfx_spray_player.stream = load("res://audio/sfx_spray.wav")
	add_child(sfx_spray_player)

	sfx_cash_player = AudioStreamPlayer.new()
	sfx_cash_player.bus = GameSettings.SFX_BUS
	if ResourceLoader.exists("res://audio/sfx_cash.wav"):
		sfx_cash_player.stream = load("res://audio/sfx_cash.wav")
	elif ResourceLoader.exists("res://audio/cash_pickup.wav"):
		sfx_cash_player.stream = load("res://audio/cash_pickup.wav")
	add_child(sfx_cash_player)


func _setup_banner_overlay() -> void:
	banner_layer = CanvasLayer.new()
	banner_layer.layer = 35
	add_child(banner_layer)

	banner_panel = PanelContainer.new()
	banner_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.08, 0.72)
	sb.border_color = Color(0.98, 0.36, 0.74, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(22)
	banner_panel.add_theme_stylebox_override("panel", sb)
	banner_panel.anchor_left = 0.5
	banner_panel.anchor_right = 0.5
	banner_panel.anchor_top = 0.22
	banner_panel.anchor_bottom = 0.22
	banner_panel.offset_left = -280
	banner_panel.offset_right = 280
	banner_panel.offset_top = 0
	banner_panel.offset_bottom = 128
	banner_layer.add_child(banner_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	banner_panel.add_child(vb)

	banner_title = Label.new()
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.add_theme_font_override("font", banner_font)
	banner_title.add_theme_font_size_override("font_size", 36)
	banner_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	banner_title.add_theme_constant_override("shadow_offset_x", 3)
	banner_title.add_theme_constant_override("shadow_offset_y", 3)
	vb.add_child(banner_title)

	banner_sub = Label.new()
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.add_theme_font_override("font", banner_font)
	banner_sub.add_theme_font_size_override("font_size", 18)
	banner_sub.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	vb.add_child(banner_sub)


func show_classic_banner(title: String, subtitle: String, col: Color, duration: float = 3.2) -> void:
	banner_title.text = title
	banner_title.add_theme_color_override("font_color", col)
	banner_sub.text = subtitle
	banner_panel.visible = true
	banner_timer = duration
	mission_banner_requested.emit(title, subtitle, col)


func _build_pay_n_spray(px_to_world: Callable, ground_fn: Callable) -> void:
	spray_pos = px_to_world.call(PAY_N_SPRAY_PX.x, PAY_N_SPRAY_PX.y)
	spray_pos.y = float(ground_fn.call(spray_pos.x, spray_pos.z))

	var g_root := Node3D.new()
	g_root.position = spray_pos
	add_child(g_root)

	var wall_m := StandardMaterial3D.new()
	wall_m.albedo_color = Color(0.22, 0.25, 0.30)
	wall_m.roughness = 0.85
	var neon_m := StandardMaterial3D.new()
	neon_m.albedo_color = Color(0.98, 0.32, 0.70)
	neon_m.emission_enabled = true
	neon_m.emission = Color(1.0, 0.28, 0.72)
	neon_m.emission_energy_multiplier = 2.6
	var ring_m := StandardMaterial3D.new()
	ring_m.albedo_color = Color(1.0, 0.84, 0.22)
	ring_m.emission_enabled = true
	ring_m.emission = Color(1.0, 0.78, 0.16)
	ring_m.emission_energy_multiplier = 1.8
	ring_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_m.albedo_color.a = 0.52

	# Garage arch pillars + roof
	for sx in [-3.2, 3.2]:
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.65, 3.8, 5.8)
		p.mesh = bm
		p.position = Vector3(sx, 1.9, 0.0)
		p.material_override = wall_m
		g_root.add_child(p)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(7.2, 0.55, 6.2)
	roof.mesh = rm
	roof.position = Vector3(0.0, 3.95, 0.0)
	roof.material_override = wall_m
	g_root.add_child(roof)

	# Glowing Pay 'n' Spray Signboard facing avenue
	var sign_b := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(5.6, 0.85, 0.24)
	sign_b.mesh = sbm
	sign_b.position = Vector3(0.0, 4.65, 2.95)
	sign_b.material_override = neon_m
	g_root.add_child(sign_b)

	var lbl3d := Label3D.new()
	lbl3d.text = "PAY 'N' SPRAY · 喷漆改色消星"
	lbl3d.font_size = 44
	lbl3d.modulate = Color(1.0, 0.96, 0.98)
	lbl3d.outline_modulate = Color(0.14, 0.02, 0.12)
	lbl3d.outline_size = 8
	lbl3d.position = Vector3(0.0, 4.65, 3.10)
	g_root.add_child(lbl3d)

	# Yellow drive-in ground pad
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 2.4
	pm.bottom_radius = 2.4
	pm.height = 0.04
	pad.mesh = pm
	pad.position = Vector3(0.0, 0.03, 0.0)
	pad.material_override = ring_m
	g_root.add_child(pad)

	spray_smoke = GPUParticles3D.new()
	spray_smoke.amount = 90
	spray_smoke.lifetime = 0.85
	spray_smoke.emitting = false
	spray_smoke.one_shot = true
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(2.0, 0.8, 2.2)
	pmat.gravity = Vector3(0.0, 0.4, 0.0)
	pmat.initial_velocity_min = 1.0
	pmat.initial_velocity_max = 2.6
	spray_smoke.process_material = pmat
	var smesh := SphereMesh.new()
	smesh.radius = 0.35
	smesh.height = 0.65
	var smm := StandardMaterial3D.new()
	smm.albedo_color = Color(0.94, 0.96, 1.0, 0.42)
	smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = smm
	spray_smoke.draw_pass_1 = smesh
	spray_smoke.position = Vector3(0.0, 0.9, 0.0)
	g_root.add_child(spray_smoke)


func _build_properties(px_to_world: Callable, ground_fn: Callable) -> void:
	for pr in properties:
		var root_nd: Node3D = pr.get("marker_root") as Node3D
		if root_nd and is_instance_valid(root_nd):
			root_nd.queue_free()
	properties.clear()

	var buy_mat := StandardMaterial3D.new()
	buy_mat.albedo_color = Color(0.16, 0.96, 0.56)
	buy_mat.emission_enabled = true
	buy_mat.emission = Color(0.14, 0.94, 0.54)
	buy_mat.emission_energy_multiplier = 2.0

	var cash_mat := StandardMaterial3D.new()
	cash_mat.albedo_color = Color(1.0, 0.86, 0.18)
	cash_mat.emission_enabled = true
	cash_mat.emission = Color(1.0, 0.82, 0.14)
	cash_mat.emission_energy_multiplier = 2.4

	for spec in PROPERTY_SPECS:
		var p2: Vector2 = spec["px"]
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		var root_nd := Node3D.new()
		root_nd.position = wp
		add_child(root_nd)

		# Buy marker (spinning green prism + Label3D)
		var buy_icon := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.72, 0.72, 0.72)
		buy_icon.mesh = bm
		buy_icon.position = Vector3(0.0, 1.35, 0.0)
		buy_icon.material_override = buy_mat
		root_nd.add_child(buy_icon)

		var lbl := Label3D.new()
		lbl.text = "%s\n$%d (每分钟+$%d)" % [str(spec["name"]), int(spec["price"]), int(spec["income"])]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.modulate = Color(0.24, 1.0, 0.68)
		lbl.outline_size = 6
		lbl.position = Vector3(0.0, 2.35, 0.0)
		root_nd.add_child(lbl)

		# Cash pickup icon (hidden until revenue > 0)
		var cash_icon := Label3D.new()
		cash_icon.text = "$ 待收租"
		cash_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cash_icon.font_size = 56
		cash_icon.modulate = Color(1.0, 0.88, 0.22)
		cash_icon.outline_size = 8
		cash_icon.position = Vector3(0.0, 1.45, 0.0)
		cash_icon.visible = false
		root_nd.add_child(cash_icon)

		properties.append({
			"id": str(spec["id"]),
			"name": str(spec["name"]),
			"price": int(spec["price"]),
			"income": int(spec["income"]),
			"pos": wp,
			"owned": false,
			"stored_cash": 0,
			"marker_root": root_nd,
			"buy_icon": buy_icon,
			"buy_lbl": lbl,
			"cash_icon": cash_icon,
		})


func _build_stunt_ramps(px_to_world: Callable, ground_fn: Callable) -> void:
	for sr in stunt_ramps:
		var rn: Node3D = sr.get("node") as Node3D
		if rn and is_instance_valid(rn):
			rn.queue_free()
	stunt_ramps.clear()

	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.95, 0.74, 0.14)
	ramp_mat.roughness = 0.72
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.14, 0.15, 0.18)
	rail_mat.roughness = 0.85

	for idx in range(STUNT_RAMP_SPECS.size()):
		var spec: Dictionary = STUNT_RAMP_SPECS[idx]
		var p2: Vector2 = spec["px"]
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		var yaw: float = float(spec["yaw"])
		var rlen: float = float(spec["len"])
		var rh: float = float(spec["h"])

		var root_nd := Node3D.new()
		root_nd.position = wp
		root_nd.rotation.y = yaw
		add_child(root_nd)

		var slope_ang: float = atan2(rh, rlen)
		var plank_len: float = sqrt(rlen * rlen + rh * rh)
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.4, 0.18, plank_len)
		deck.mesh = bm
		deck.position = Vector3(0.0, rh * 0.5, 0.0)
		deck.rotation.x = slope_ang
		deck.material_override = ramp_mat
		root_nd.add_child(deck)

		for sx in [-1.65, 1.65]:
			var side_bar := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.14, 0.24, plank_len)
			side_bar.mesh = sbm
			side_bar.position = Vector3(sx, rh * 0.5 + 0.08, 0.0)
			side_bar.rotation.x = slope_ang
			side_bar.material_override = rail_mat
			root_nd.add_child(side_bar)

		stunt_ramps.append({
			"idx": idx,
			"name": str(spec["name"]),
			"pos": wp,
			"yaw": yaw,
			"len": rlen,
			"height": rh,
			"node": root_nd,
		})


func _build_jade_packages(px_to_world: Callable, ground_fn: Callable) -> void:
	for n in jade_nodes:
		if n and is_instance_valid(n):
			n.queue_free()
	jade_nodes.clear()
	jade_positions.clear()

	var jade_mat := StandardMaterial3D.new()
	jade_mat.albedo_color = Color(0.12, 0.92, 0.62)
	jade_mat.metallic = 0.65
	jade_mat.roughness = 0.16
	jade_mat.emission_enabled = true
	jade_mat.emission = Color(0.10, 0.95, 0.64)
	jade_mat.emission_energy_multiplier = 2.0

	for i in range(JADE_SPOTS_PX.size()):
		var p2: Vector2 = JADE_SPOTS_PX[i]
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z)) + 1.1
		jade_positions.append(wp)

		var nd := Node3D.new()
		nd.position = wp
		var pr := PrismMesh.new()
		pr.size = Vector3(0.55, 0.95, 0.55)
		var mi := MeshInstance3D.new()
		mi.mesh = pr
		mi.material_override = jade_mat
		nd.add_child(mi)
		nd.visible = not collected_jade.has(i)
		add_child(nd)
		jade_nodes.append(nd)


func _build_payphones(px_to_world: Callable, ground_fn: Callable) -> void:
	payphone_positions.clear()
	var booth_mat := StandardMaterial3D.new()
	booth_mat.albedo_color = Color(0.14, 0.64, 0.86)
	booth_mat.roughness = 0.45
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.16, 0.94, 0.98)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.16, 0.94, 0.98)
	glow_mat.emission_energy_multiplier = 2.4

	for p2 in PAYPHONE_SPOTS_PX:
		var wp: Vector3 = px_to_world.call(p2.x, p2.y)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		payphone_positions.append(wp)
		var nd := Node3D.new()
		nd.position = wp
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 2.2, 0.55)
		post.mesh = bm
		post.position = Vector3(0.0, 1.1, 0.0)
		post.material_override = booth_mat
		nd.add_child(post)

		var top_lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.20
		sm.height = 0.40
		top_lamp.mesh = sm
		top_lamp.position = Vector3(0.0, 2.45, 0.0)
		top_lamp.material_override = glow_mat
		nd.add_child(top_lamp)
		add_child(nd)


func _build_vice_neon_decor(px_to_world: Callable, ground_fn: Callable) -> void:
	if vice_decor_group and is_instance_valid(vice_decor_group):
		vice_decor_group.queue_free()
	vice_decor_group = Node3D.new()
	vice_decor_group.visible = false
	add_child(vice_decor_group)

	var pink_neon := StandardMaterial3D.new()
	pink_neon.albedo_color = Color(1.0, 0.28, 0.72)
	pink_neon.emission_enabled = true
	pink_neon.emission = Color(1.0, 0.24, 0.68)
	pink_neon.emission_energy_multiplier = 3.2

	var cyan_neon := StandardMaterial3D.new()
	cyan_neon.albedo_color = Color(0.14, 0.94, 0.98)
	cyan_neon.emission_enabled = true
	cyan_neon.emission = Color(0.14, 0.94, 0.98)
	cyan_neon.emission_energy_multiplier = 3.0

	var palm_trunk := StandardMaterial3D.new()
	palm_trunk.albedo_color = Color(0.36, 0.25, 0.18)
	palm_trunk.roughness = 0.88
	var palm_leaf := StandardMaterial3D.new()
	palm_leaf.albedo_color = Color(0.18, 0.56, 0.34)
	palm_leaf.roughness = 0.65

	# Neon edge strips along avenue & palm trees (hidden unless Vice City 1986 Mode is ON)
	for i in range(10):
		var px := 340.0 + float(i) * 130.0
		var wp: Vector3 = px_to_world.call(px, 1068.0)
		wp.y = float(ground_fn.call(wp.x, wp.z))
		var tree := Node3D.new()
		tree.position = wp
		var trunk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.26
		cm.height = 7.2
		trunk.mesh = cm
		trunk.position = Vector3(0.0, 3.6, 0.0)
		trunk.rotation.z = 0.07 * sin(float(i))
		trunk.material_override = palm_trunk
		tree.add_child(trunk)

		for fi in range(6):
			var leaf := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.55, 0.08, 2.8)
			leaf.mesh = lm
			leaf.position = Vector3(0.0, 7.1, 0.0)
			leaf.rotation = Vector3(-0.32, float(fi) * TAU / 6.0, 0.0)
			leaf.translate(Vector3(0.0, 0.0, 1.35))
			leaf.material_override = palm_leaf
			tree.add_child(leaf)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.24
		tm.outer_radius = 0.34
		ring.mesh = tm
		ring.position = Vector3(0.0, 2.2, 0.0)
		ring.material_override = pink_neon if i % 2 == 0 else cyan_neon
		tree.add_child(ring)
		vice_decor_group.add_child(tree)

	# Vice City main gate & plaza neon archway bars
	for arch_px in [Vector2(781.5, 760.0), Vector2(1540.0, 1106.0)]:
		var ap: Vector3 = px_to_world.call(arch_px.x, arch_px.y)
		ap.y = float(ground_fn.call(ap.x, ap.z))
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(14.0, 0.28, 0.28)
		bar.mesh = bm
		bar.position = Vector3(ap.x, ap.y + 7.4, ap.z)
		bar.material_override = pink_neon
		vice_decor_group.add_child(bar)


func _build_fireworks() -> void:
	firework_particles = GPUParticles3D.new()
	firework_particles.amount = 110
	firework_particles.lifetime = 1.4
	firework_particles.one_shot = true
	firework_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 80.0
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0.0, -7.5, 0.0)
	firework_particles.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.38, 0.86)
	mat.emission_enabled = true
	mat.emission = Color(0.24, 0.94, 1.0)
	mat.emission_energy_multiplier = 3.2
	sm.material = mat
	firework_particles.draw_pass_1 = sm
	add_child(firework_particles)


func set_vice_mode(enabled: bool, emit_lighting: bool = true) -> void:
	vice_mode_enabled = enabled
	if vice_decor_group:
		vice_decor_group.visible = enabled
	if emit_lighting:
		lighting_override_requested.emit(4 if enabled else 0)
		show_classic_banner(
			"VICE CITY 1986" if enabled else "写实晴空蓝光",
			"罪恶都市霓虹氛围与棕榈海滩色温开启!" if enabled else "已切换回真实物理日光蓝光校园",
			Color(1.0, 0.36, 0.78) if enabled else Color(0.32, 0.88, 1.0),
			2.4
		)
	vice_mode_changed.emit(enabled)
	save_v6_state()


var arcade_visible := true


func set_arcade_visible(enabled: bool) -> void:
	if enabled == arcade_visible:
		return
	arcade_visible = enabled
	for ramp in stunt_ramps:
		ramp.node.visible = enabled
	for pr in properties:
		pr.marker_root.visible = enabled
	for i in jade_nodes.size():
		jade_nodes[i].visible = enabled and not collected_jade.has(i)


func update_vice_city(dt: float, player_pos: Vector3, vehicles: VehicleSystem, rpg: GtaRpgSystem, camera_rig: CameraRig) -> void:
	if banner_timer > 0.0:
		banner_timer -= dt
		if banner_timer <= 0.0 and banner_panel:
			banner_panel.visible = false

	spray_cd = maxf(0.0, spray_cd - dt)
	var t_now: float = float(Time.get_ticks_msec()) * 0.0022

	# 1. Spin & update Empire properties + passive cash generation
	income_accum += dt
	var give_cycle: bool = income_accum >= 60.0
	if give_cycle:
		income_accum -= 60.0

	for pr in properties:
		var bi: Node3D = pr["buy_icon"] as Node3D
		var bl: Label3D = pr["buy_lbl"] as Label3D
		var ci: Label3D = pr["cash_icon"] as Label3D
		var is_owned: bool = bool(pr["owned"])
		if is_owned and give_cycle:
			pr["stored_cash"] = mini(int(pr["income"]) * 12, int(pr["stored_cash"]) + int(pr["income"]))
		var scash: int = int(pr["stored_cash"])
		if bi:
			bi.visible = not is_owned
			bi.rotation.y = t_now
		if bl:
			bl.visible = not is_owned
		if ci:
			ci.visible = is_owned and scash > 0
			ci.rotation.y = t_now * 1.4
			ci.text = "$%d 收租" % scash

		# Auto-collect cash on walkover
		if is_owned and scash > 0 and player_pos.distance_to(pr["pos"] as Vector3) < 3.6:
			pr["stored_cash"] = 0
			if rpg:
				rpg.add_cash(scash, false)
			if sfx_cash_player:
				sfx_cash_player.play()
			cash_earned.emit(scash)
			status_toast.emit("已收取「%s」分红 +$%d!" % [str(pr["name"]), scash])
			save_v6_state()

	# 2. Spin Jade Packages & collect
	for i in range(jade_positions.size()):
		if not arcade_visible or collected_jade.has(i):
			continue
		var nd: Node3D = jade_nodes[i]
		if nd:
			nd.rotation.y = t_now + float(i) * 0.4
		if player_pos.distance_to(jade_positions[i]) < 2.2:
			collected_jade.append(i)
			if nd:
				nd.visible = false
			if rpg:
				rpg.add_cash(150, true)
			if sfx_cash_player:
				sfx_cash_player.play()
			armor = minf(100.0, armor + 25.0)
			if collected_jade.size() >= JADE_SPOTS_PX.size():
				show_classic_banner("全部绿玉雕像集齐!", "护甲永久拉满 · 奖励 $2,000!", Color(0.24, 1.0, 0.68), 3.6)
				if rpg:
					rpg.add_cash(2000, false)
			else:
				status_toast.emit("找到秘密绿玉雕像 (%d/%d) +$150 +25护甲" % [collected_jade.size(), JADE_SPOTS_PX.size()])
			save_v6_state()

	# 3. Pay 'n' Spray Garage trigger while driving inside
	if vehicles and vehicles.is_driving() and spray_cd <= 0.0:
		var veh_pos: Vector3 = vehicles.get_active_vehicle_pos()
		if veh_pos.distance_to(spray_pos) < 3.6:
			spray_cd = 6.5
			var paint: Dictionary = VICE_PAINTS[spray_paint_idx % VICE_PAINTS.size()]
			spray_paint_idx += 1
			var paint_col: Color = paint["col"]
			vehicles.repaint_active_vehicle(paint_col)
			vehicles.repair_active_vehicle()
			if spray_smoke:
				spray_smoke.restart()
				spray_smoke.emitting = true
			if sfx_spray_player:
				sfx_spray_player.play()
			if rpg and rpg.wanted_stars > 0:
				rpg.clear_wanted()
			show_classic_banner("PAY 'N' SPRAY", "新涂装: %s · 车损全修 · 通缉星已清零!" % str(paint["name"]), Color(1.0, 0.84, 0.22), 2.8)

	# 4. Stunt Jump Ramps detection + cinematic 0.45x slow-mo
	if vehicles and vehicles.is_driving():
		var vp: Vector3 = vehicles.get_active_vehicle_pos()
		var spd: float = absf(vehicles.drive_speed)
		if not stunt_active and spd > 13.5:
			for sr in stunt_ramps:
				var rpos: Vector3 = sr["pos"] as Vector3
				if Vector2(vp.x - rpos.x, vp.z - rpos.z).length() < 3.1:
					stunt_active = true
					stunt_start_pos = vp
					stunt_peak_h = 0.0
					stunt_timer = 0.0
					Engine.time_scale = 0.48
					if camera_rig:
						camera_rig.fov_boost = 10.0
					break
		elif stunt_active:
			stunt_timer += dt / maxf(0.1, Engine.time_scale)
			var gy: float = float(ground_callable.call(vp.x, vp.z))
			var air_h: float = maxf(0.0, vp.y - gy)
			stunt_peak_h = maxf(stunt_peak_h, air_h)
			if stunt_timer > 0.75 and (air_h < 0.25 or stunt_timer > 2.8):
				stunt_active = false
				Engine.time_scale = 1.0
				var dist_m: float = Vector2(vp.x - stunt_start_pos.x, vp.z - stunt_start_pos.z).length()
				if dist_m > 10.0:
					var bonus: int = clampi(int(dist_m * 18.0), 250, 1000)
					if rpg:
						rpg.add_cash(bonus, true)
					show_classic_banner("UNIQUE STUNT BONUS!", "腾空飞跃 %.1f 米 · 赏金 +$%d" % [dist_m, bonus], Color(1.0, 0.86, 0.24), 3.0)
					save_v6_state()

	# 5. Payphone mission active countdown
	if payphone_idx >= 0:
		payphone_timer -= dt
		if player_pos.distance_to(payphone_target) < 4.5:
			var rw: int = 450 + payphone_idx * 150
			if rpg:
				rpg.add_cash(rw, true)
			show_classic_banner("MISSION PASSED!", "暗语任务达成 · 赏金 +$%d" % rw, Color(1.0, 0.86, 0.24), 3.4)
			payphone_idx = -1
			save_v6_state()
		elif payphone_timer <= 0.0:
			show_classic_banner("MISSION FAILED", "超时未到达暗语接头点", Color(1.0, 0.34, 0.34), 2.8)
			payphone_idx = -1


func get_nearby_prompt(player_pos: Vector3) -> String:
	for pr in properties:
		if not bool(pr["owned"]) and player_pos.distance_to(pr["pos"] as Vector3) < 4.2:
			return "[交互] 购置产业「%s」 ($%d)" % [str(pr["name"]), int(pr["price"])]
	for i in range(payphone_positions.size()):
		if player_pos.distance_to(payphone_positions[i]) < 3.6:
			return "[交互] 接听罪城公用电话亭暗语任务"
	return ""


func try_interact(player_pos: Vector3, rpg: GtaRpgSystem, vehicles: VehicleSystem) -> bool:
	for pr in properties:
		if not bool(pr["owned"]) and player_pos.distance_to(pr["pos"] as Vector3) < 4.2:
			var price: int = int(pr["price"])
			if rpg and rpg.cash >= price:
				rpg.cash -= price
				pr["owned"] = true
				if sfx_cash_player:
					sfx_cash_player.play()
				show_classic_banner("ASSET ACQUIRED!", "已买下「%s」 · 每分钟收益 $%d" % [str(pr["name"]), int(pr["income"])], Color(0.24, 0.96, 0.62), 3.2)
				save_v6_state()
			else:
				status_toast.emit("资金不足！购置「%s」需要 $%d" % [str(pr["name"]), price])
			return true

	for i in range(payphone_positions.size()):
		if player_pos.distance_to(payphone_positions[i]) < 3.6:
			payphone_idx = i
			payphone_timer = 55.0
			var tgt_idx: int = (i + 2) % PROPERTY_SPECS.size()
			payphone_target = (properties[tgt_idx]["pos"] as Vector3)
			status_toast.emit("公用电话任务: 55秒内冲刺赶往「%s」!" % str(PROPERTY_SPECS[tgt_idx]["name"]))
			return true

	if vehicles and vehicles.is_driving() and vehicles.get_active_vehicle_pos().distance_to(spray_pos) < 5.0:
		spray_cd = 0.0
		return true
	return false


func trigger_vice_cheat(cheat_id: String, rpg: GtaRpgSystem, vehicles: VehicleSystem, player_pos: Vector3, player_yaw: float) -> bool:
	match cheat_id:
		"aspirine":
			if rpg:
				rpg.health = 100.0
				rpg.stamina = 100.0
			armor = 100.0
			show_classic_banner("ASPIRINE", "生命值与防弹护甲全满!", Color(0.24, 0.96, 0.72), 2.2)
			return true
		"leavemealone":
			if rpg:
				rpg.clear_wanted()
			show_classic_banner("LEAVEMEALONE", "通缉星星已全部清除!", Color(0.32, 0.88, 1.0), 2.2)
			return true
		"panzer":
			if vehicles:
				var sname: String = vehicles.spawn_vehicle_near(6, player_pos, player_yaw, ground_callable)
				show_classic_banner("PANZER / INFERNUS", "已在身前空投罪城超跑: " + sname, Color(1.0, 0.36, 0.76), 2.4)
			return true
		"seaways":
			if vehicles:
				vehicles.drift_multiplier = 1.65 if vehicles.drift_multiplier <= 1.2 else 1.0
				status_toast.emit("SEAWAYS 超级漂移滑行倍率: %s" % ("1.65x 开启" if vehicles.drift_multiplier > 1.2 else "标准"))
			return true
		"onspeed":
			Engine.time_scale = 1.28 if absf(Engine.time_scale - 1.0) < 0.05 else 1.0
			status_toast.emit("ONSPEED 极速时间流速: %s" % ("1.28x 狂飙" if Engine.time_scale > 1.1 else "1.0x 正常"))
			return true
		"bigbang":
			if firework_particles:
				firework_particles.position = player_pos + Vector3(0.0, 1.8, -5.0)
				firework_particles.restart()
				firework_particles.emitting = true
			show_classic_banner("BIGBANG!", "罪恶都市霓虹烟花盛典!", Color(1.0, 0.42, 0.88), 2.4)
			return true
	return false


func repaint_from_menu(paint_idx: int, vehicles: VehicleSystem) -> void:
	var p: Dictionary = VICE_PAINTS[posmod(paint_idx, VICE_PAINTS.size())]
	if vehicles:
		vehicles.repaint_active_or_nearest(p["col"])
	if sfx_spray_player:
		sfx_spray_player.play()
	status_toast.emit("已更换车漆: " + str(p["name"]))


func get_owned_property_count() -> int:
	var cnt: int = 0
	for pr in properties:
		if bool(pr["owned"]):
			cnt += 1
	return cnt


func get_radar_markers() -> Array:
	var out: Array = [{"kind": "spray", "pos": spray_pos}]
	for pr in properties:
		out.append({"kind": "prop_owned" if bool(pr["owned"]) else "prop_buy", "pos": pr["pos"]})
	return out


func save_v6_state() -> void:
	var owned_ids: Array = []
	for pr in properties:
		if bool(pr["owned"]):
			owned_ids.append(str(pr["id"]))
	var data := {
		"owned_props": owned_ids,
		"collected_jade": collected_jade,
		"vice_mode": vice_mode_enabled,
		"armor": armor,
	}
	var fa := FileAccess.open(SAVE_V6_PATH, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify(data))


func load_v6_state() -> void:
	if not FileAccess.file_exists(SAVE_V6_PATH):
		return
	var fa := FileAccess.open(SAVE_V6_PATH, FileAccess.READ)
	if not fa:
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	var op: Array = d.get("owned_props", [])
	for pr in properties:
		if op.has(str(pr["id"])):
			pr["owned"] = true
	var cj: Array = d.get("collected_jade", [])
	collected_jade.clear()
	for v in cj:
		var idx: int = int(v)
		if idx >= 0 and idx < jade_nodes.size():
			collected_jade.append(idx)
			jade_nodes[idx].visible = false
	vice_mode_enabled = bool(d.get("vice_mode", false))
	armor = clampf(float(d.get("armor", 50.0)), 0.0, 100.0)
