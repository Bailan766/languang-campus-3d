extends Node3D

const Data = preload("res://scripts/district/district_data.gd")
var environment: Environment
var sun: DirectionalLight3D
var lamps: Array[OmniLight3D] = []
var mats: Dictionary = {}
var markers: Dictionary = {}
var npcs: Array[Dictionary] = []
var time_index := 1
var npc_clock := 0.0
var dispute_resolved := false
var visuals_enabled := DisplayServer.get_name() != "headless"
const TIMES := ["清晨", "阴天", "傍晚", "夜间"]

func _ready() -> void:
	_build_materials()
	_build_environment()
	_build_ground_and_roads()
	_build_campus()
	_build_shops()
	_build_parking()
	_build_life()
	_build_npcs()
	set_time(1)

func _build_materials() -> void:
	mats["stone"] = _material(Color("9a9990"), 0.88, 0.0, true)
	mats["wall"] = _material(Color("c2b9a7"), 0.85, 0.0, true)
	mats["brick"] = _material(Color("79685b"), 0.91, 0.0, true)
	mats["asphalt"] = _material(Color("34383a"), 0.96, 0.0, true)
	mats["walk"] = _material(Color("8c8c83"), 0.93, 0.0, true)
	mats["grass"] = _material(Color("54624b"), 0.97)
	mats["metal"] = _material(Color("4a5255"), 0.48, 0.7)
	mats["wood"] = _material(Color("685443"), 0.8, 0.0, true)
	mats["dark"] = _material(Color("252f35"), 0.85)
	mats["glass"] = _material(Color("405966"), 0.23, 0.35)
	mats["stripe"] = _material(Color("c7bf9b"), 0.92)
	mats["paper"] = _material(Color("ded6bd"), 0.94)
	mats["leaf"] = _material(Color("53634c"), 0.97)

func _material(color: Color, roughness: float, metallic: float = 0.0, worn: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if worn and visuals_enabled:
		var noise := FastNoiseLite.new()
		noise.seed = 73
		noise.frequency = 0.06
		var texture := NoiseTexture2D.new()
		texture.width = 128
		texture.height = 128
		texture.noise = noise
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.72, 0.72, 0.72), Color(1, 1, 1)])
		texture.color_ramp = ramp
		material.albedo_texture = texture
		material.uv1_scale = Vector3(4, 4, 4)
	return material

func box(size: Vector3, pos: Vector3, material: Material, solid: bool = false, parent: Node3D = null) -> MeshInstance3D:
	if parent == null:
		parent = self
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	if visuals_enabled:
		mesh.mesh = shape
		mesh.material_override = material
	mesh.position = pos
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		collision.shape = box_shape
		body.position = pos
		body.add_child(collision)
		parent.add_child(body)
	return mesh

func cylinder(radius: float, height: float, pos: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	if parent == null:
		parent = self
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 12
	if visuals_enabled:
		mesh.mesh = shape
		mesh.material_override = material
	mesh.position = pos
	parent.add_child(mesh)
	return mesh

func label3d(text: String, pos: Vector3, size: int = 32, parent: Node3D = null) -> Label3D:
	if parent == null:
		parent = self
	var label := Label3D.new()
	if not visuals_enabled:
		parent.add_child(label)
		return label
	label.text = text
	label.font_size = size
	if ResourceLoader.exists("res://fonts/district_cjk.otf"):
		label.font = load("res://fonts/district_cjk.otf")
	label.pixel_size = 0.013
	label.position = pos
	label.modulate = Color("ede7d8")
	label.outline_modulate = Color("263238")
	label.outline_size = 5
	parent.add_child(label)
	return label

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	environment = Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("536b80")
	sky_material.sky_horizon_color = Color("aab3b5")
	sky_material.ground_bottom_color = Color("333b40")
	sky_material.ground_horizon_color = Color("aab3b5")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b4c4d0")
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Compatibility and headless renderers have no RenderingDevice and cannot run SSAO.
	environment.ssao_enabled = RenderingServer.get_rendering_device() != null
	environment.ssao_intensity = 1.1
	environment.ssao_radius = 1.3
	environment.fog_enabled = true
	environment.fog_light_color = Color("88979c")
	environment.fog_density = 0.0008
	world_environment.environment = environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.light_angular_distance = 2.5
	add_child(sun)

func set_time(index: int) -> void:
	time_index = posmod(index, TIMES.size())
	var energies := [0.75, 0.58, 0.85, 0.06]
	var rotations := [Vector3(-21, -65, 0), Vector3(-50, -32, 0), Vector3(-13, 60, 0), Vector3(-37, 22, 0)]
	var colors := [Color("f0d5b5"), Color("d7e0e4"), Color("f1b57b"), Color("8badd2")]
	sun.rotation_degrees = rotations[time_index]
	sun.light_color = colors[time_index]
	sun.light_energy = energies[time_index]
	environment.ambient_light_energy = [0.42, 0.68, 0.37, 0.16][time_index]
	environment.background_energy_multiplier = [0.65, 0.72, 0.52, 0.045][time_index]
	for lamp in lamps:
		lamp.visible = time_index >= 2

func _build_ground_and_roads() -> void:
	box(Vector3(1000, 0.5, 1000), Vector3(0, -0.25, 0), mats["grass"], true)
	for axis in [-400, -260, 80, 350]:
		box(Vector3(980, 0.025, 15), Vector3(0, 0.0125, axis), mats["asphalt"])
		box(Vector3(15, 0.025, 980), Vector3(axis, 0.0125, 0), mats["asphalt"])
		for side in [-1, 1]:
			box(Vector3(980, 0.035, 3.4), Vector3(0, 0.0175, axis + side * 9.2), mats["walk"])
			box(Vector3(3.4, 0.035, 980), Vector3(axis + side * 9.2, 0.0175, 0), mats["walk"])
		for dash in range(-47, 48):
			box(Vector3(4, 0.015, 0.14), Vector3(dash * 10, 0.035, axis), mats["stripe"])
			box(Vector3(0.14, 0.015, 4), Vector3(axis, 0.035, dash * 10), mats["stripe"])
	box(Vector3(13, 0.03, 700), Vector3(0, 0.015, 0), mats["asphalt"])
	box(Vector3(12, 0.035, 68), Vector3(-84, 0.0175, 49), mats["walk"])
	box(Vector3(12, 0.035, 90), Vector3(150, 0.0175, 39), mats["walk"])
	box(Vector3(12, 0.035, 95), Vector3(220, 0.0175, 120), mats["asphalt"])
	for x in range(-7, 8, 2):
		box(Vector3(1, 0.02, 5), Vector3(x, 0.04, 93), mats["paper"])
	for edge in [-1, 1]:
		box(Vector3(1000, 2.3, 0.35), Vector3(0, 1.15, edge * 500), mats["stone"], true)
		box(Vector3(0.35, 2.3, 1000), Vector3(edge * 500, 1.15, 0), mats["stone"], true)
	label3d("街区施工边界 · 请沿开放道路通行", Vector3(0, 2.5, 346), 30)
	for pos in [Vector3(-300, 0, -145), Vector3(240, 0, -210), Vector3(-280, 0, 240)]:
		box(Vector3(100, 9, 72), pos + Vector3(0, 4.5, 0), mats["brick"], true)
		label3d("远景功能体块 · 非完成美术", pos + Vector3(0, 9.5, 37), 24)

func _build_campus() -> void:
	box(Vector3(64, 0.045, 53), Vector3(0, 0.0225, 116), mats["walk"])
	for side in [-1, 1]:
		box(Vector3(3.6, 4.8, 2.4), Vector3(side * 8.4, 2.4, 180), mats["stone"], true)
		box(Vector3(95, 1.5, 0.4), Vector3(side * 59, 0.75, 180), mats["brick"], true)
	box(Vector3(20.5, 1.0, 2.2), Vector3(0, 5, 180), mats["stone"], true)
	label3d("澄川大学", Vector3(0, 5, 181.15), 54)
	label3d("原创虚构街区 · 功能原型 / 美术未验收", Vector3(0, 3.7, 181.2), 22)
	box(Vector3(22, 0.045, 90), Vector3(0, 0.025, 140), mats["walk"])
	box(Vector3(70, 0.04, 48), Vector3(0, 0.02, 53), mats["walk"])
	for x in [-24, 24]:
		box(Vector3(7, 0.45, 15), Vector3(x, 0.225, 52), mats["stone"], true)
		box(Vector3(6.4, 0.1, 14.4), Vector3(x, 0.5, 52), mats["grass"])
	# Walk-in teaching room: front entrance and internal doorway remain physically open.
	box(Vector3(38, 0.025, 28), Vector3(-96, 0.0125, 7), mats["walk"])
	box(Vector3(38, 4.4, 0.45), Vector3(-96, 2.2, -7), mats["wall"], true)
	for x in [-115, -77]:
		box(Vector3(0.45, 4.4, 28), Vector3(x, 2.2, 7), mats["wall"], true)
	box(Vector3(27.5, 4.4, 0.45), Vector3(-101.25, 2.2, 21), mats["wall"], true)
	box(Vector3(5, 4.4, 0.45), Vector3(-79.5, 2.2, 21), mats["wall"], true)
	box(Vector3(5.5, 1.2, 0.45), Vector3(-85, 3.8, 21), mats["wall"], true)
	box(Vector3(0.3, 4.2, 20), Vector3(-89, 2.1, 3), mats["wall"], true)
	box(Vector3(38, 0.3, 28), Vector3(-96, 4.5, 7), mats["stone"], true)
	label3d("明理楼 · 101 教室 / 教务门厅", Vector3(-96, 3.2, 21.3), 30)
	for x in [-110, -104, -98]:
		_window(Vector3(x, 2.2, 21.26), Vector3(3, 1.9, 0.14))
	for z in [-1, 4, 9]:
		for x in [-110, -104, -98]:
			box(Vector3(1.35, 0.09, 0.65), Vector3(x, 0.78, z), mats["wood"], true)
			for dx in [-0.55, 0.55]:
				box(Vector3(0.055, 0.72, 0.5), Vector3(x + dx, 0.38, z), mats["metal"])
			box(Vector3(0.42, 0.05, 0.42), Vector3(x, 0.44, z + 0.8), mats["wood"])
			box(Vector3(0.42, 0.6, 0.06), Vector3(x, 0.7, z + 1), mats["wood"])
	box(Vector3(12, 1.5, 0.08), Vector3(-103, 2, -6.7), mats["dark"])
	label3d("101 · 城市与日常生活\n课程资料接收处", Vector3(-103, 2, -6.6), 24)
	box(Vector3(2.6, 0.9, 0.85), Vector3(-103, 0.45, -3), mats["wood"], true)

func _window(pos: Vector3, size: Vector3) -> void:
	box(size + Vector3(0.22, 0.22, -0.04), pos, mats["stone"])
	box(size, pos + Vector3(0, 0, 0.05), mats["dark"])
	box(size * Vector3(0.92, 0.88, 0.25), pos + Vector3(0, 0, 0.14), mats["glass"])
	box(Vector3(0.055, size.y, 0.13), pos + Vector3(0, 0, 0.22), mats["metal"])
	box(Vector3(size.x, 0.055, 0.13), pos + Vector3(0, 0, 0.22), mats["metal"])
	box(Vector3(size.x, 0.08, 0.7), pos + Vector3(0, -size.y * 0.52, 0.1), mats["stone"])

func _build_shops() -> void:
	for index in range(5):
		var x: float = 105.0 + index * 24.0
		var name_text: String = ["自行车维修", "南街便利", "旧书新读", "街角咖啡", "社区洗衣"][index]
		box(Vector3(21, 7.6, 25), Vector3(x, 3.8, 44), mats["brick"], true)
		box(Vector3(20.7, 2.5, 0.22), Vector3(x, 1.8, 56.7), mats["dark"])
		for dx in [-6, 0, 6]:
			_window(Vector3(x + dx, 5.2, 56.6), Vector3(3.2, 1.8, 0.1))
		box(Vector3(20, 0.75, 0.28), Vector3(x, 3.45, 56.9), mats["wood"])
		label3d(name_text, Vector3(x, 3.45, 57.1), 30)
		box(Vector3(20, 0.15, 2.6), Vector3(x, 3.1, 57.5), mats["metal"])
		for dx in [-6, 5]:
			box(Vector3(4.3, 1.8, 0.15), Vector3(x + dx, 1.65, 56.9), mats["glass"])
		box(Vector3(1.8, 0.25, 1), Vector3(x + 7, 0.125, 59), mats["wood"], true)
		label3d("营业中", Vector3(x, 1.7, 57.15), 16)
	box(Vector3(4.2, 2.6, 3.4), Vector3(263, 1.3, 83), mats["stone"], true)
	label3d("街区警务 · 志愿服务", Vector3(263, 2.1, 84.8), 20)
	label3d("安静内院", Vector3(173, 1.9, 22), 20)

func _build_parking() -> void:
	box(Vector3(58, 0.04, 62), Vector3(232, 0.02, 143), mats["asphalt"])
	for slot in range(7):
		for z in [128, 157]:
			var x: float = 210 + slot * 6
			box(Vector3(0.12, 0.02, 6), Vector3(x, 0.05, z), mats["stripe"])
	label3d("南街公共停车场 · 限速 20", Vector3(220, 3, 108), 30)
	for x in [207, 253]:
		cylinder(0.1, 1, Vector3(x, 0.5, 109), mats["metal"])

func _build_life() -> void:
	for i in range(13):
		var x: float = 90 + i * 13
		cylinder(0.12, 5.4, Vector3(x, 2.7, 68), mats["metal"])
		box(Vector3(1.4, 0.14, 0.5), Vector3(x - 0.5, 5.3, 68), mats["paper"])
		if i % 2 == 0:
			var light := OmniLight3D.new()
			light.position = Vector3(x, 4.7, 68)
			light.light_color = Color("ffd5a0")
			light.light_energy = 1.2
			light.omni_range = 13
			light.shadow_enabled = false
			lamps.append(light)
			add_child(light)
	for pos in [Vector3(12, 0, 151), Vector3(-17, 0, 106), Vector3(95, 0, 64), Vector3(190, 0, 65), Vector3(163, 0, 20)]:
		box(Vector3(2.2, 0.12, 0.55), pos + Vector3(0, 0.48, 0), mats["wood"], true)
		box(Vector3(2.2, 0.62, 0.09), pos + Vector3(0, 0.83, -0.25), mats["wood"])
		for dx in [-0.8, 0.8]:
			box(Vector3(0.12, 0.48, 0.45), pos + Vector3(dx, 0.24, 0), mats["metal"])
		box(Vector3(0.6, 0.85, 0.6), pos + Vector3(2.3, 0.425, 0), mats["metal"], true)
	for i in range(16):
		var pos := Vector3(-20 if i % 2 == 0 else 20, 0, 15 + i * 9)
		cylinder(0.18, 4.5, pos + Vector3(0, 2.25, 0), mats["wood"])
		var canopy := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 2.4
		sphere.height = 4.5
		sphere.radial_segments = 12
		sphere.rings = 6
		if visuals_enabled:
			canopy.mesh = sphere
			canopy.material_override = mats["leaf"]
		canopy.position = pos + Vector3(0, 5.2, 0)
		add_child(canopy)
	for key in Data.LOCATIONS:
		var pos: Vector3 = Data.location(key)
		var marker := cylinder(0.65, 0.025, pos + Vector3(0, 0.08, 0), _material(Color("879b89"), 0.8))
		markers[key] = marker
		var marker_label := label3d(Data.LOCATIONS[key]["name"], pos + Vector3(0, 2.3, 0), 21)
		marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker_label.no_depth_test = false

func _build_npcs() -> void:
	var paths := [
		[Vector3(-7, 0, 170), Vector3(-7, 0, 97), Vector3(-42, 0, 97), Vector3(-42, 0, 60)],
		[Vector3(104, 0, 64), Vector3(201, 0, 64), Vector3(201, 0, 70), Vector3(104, 0, 70)],
		[Vector3(-73, 0, 24), Vector3(-73, 0, 66), Vector3(-34, 0, 66)],
		[Vector3(142, 0, 64), Vector3(160, 0, 64)],
		[Vector3(262, 0, 73), Vector3(230, 0, 73)]
	]
	for i in range(paths.size()):
		var npc := Node3D.new()
		add_child(npc)
		npc.position = paths[i][0]
		var mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.24
		capsule.height = 1.7
		if visuals_enabled:
			mesh.mesh = capsule
			mesh.material_override = _material([Color("536272"), Color("746455"), Color("586859"), Color("795f5e"), Color("354657")][i], 0.9)
		mesh.position.y = 0.85
		npc.add_child(mesh)
		var role: String = ["学生 · 占位角色", "店员 · 占位角色", "教职工 · 占位角色", "争执双方 · 非暴力", "巡逻员 · 占位角色"][i]
		var tag := label3d(role, Vector3(0, 2, 0), 14, npc)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		npcs.append({"node": npc, "path": paths[i], "next": 1, "wait": 0.0, "role": i})

func tick_npcs(delta: float, player_position: Vector3) -> void:
	npc_clock += delta
	for npc in npcs:
		var node: Node3D = npc["node"]
		if int(npc["role"]) == 3 and not dispute_resolved:
			continue
		if float(npc["wait"]) > 0:
			npc["wait"] = float(npc["wait"]) - delta
			continue
		var path: Array = npc["path"]
		var target: Vector3 = path[int(npc["next"]) ]
		var difference := target - node.position
		if difference.length() < 0.5:
			npc["next"] = (int(npc["next"]) + 1) % path.size()
			npc["wait"] = 2.0 + int(npc["role"])
			continue
		if node.position.distance_to(player_position) < 1.4:
			continue
		node.position += difference.normalized() * delta * (0.9 if time_index == 3 else 1.2)
		node.rotation.y = atan2(-difference.x, -difference.z)

func police_position() -> Vector3:
	return (npcs[4]["node"] as Node3D).global_position
