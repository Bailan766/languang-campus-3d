extends Node3D

## Languang Middle School · CS2-Grade Native Forward+ Campus Engine (v3.0.0)
## Features:
## - Pure campus-only subject (no off-campus proxy blocks) with Blender 4.2 Cycles-calibrated PBR
## - CS2-grade Forward+ lighting: Overcast Documentary (default) / CS2 Sunlight / Golden Dusk (T)
## - SSAO + SSIL real-time indirect bounce + SSR reflections + 4-split 4096 CSM + Volumetric Fog + TAA + ACES
## - Seamless First-Person <-> Third-Person (C) with 蓝光中学 LGZX uniform student avatar & wall-safe boom arm
## - Ground Walk <-> Free Fly (V) + 12 curated landmarks + O(1) stair climbing & skybridge underpasses
## - Aerial Video 21-Shot / 5,143-Frame Exact Tracked Camera Sync Mode (F, Space play, [/] shot, Left/Right step)

const SPEED_TIERS := [
	{"label": "漫步", "walk": 2.6, "sprint": 6.2, "fly": 22.0},
	{"label": "快走", "walk": 4.8, "sprint": 9.8, "fly": 38.0},
	{"label": "巡游", "walk": 11.0, "sprint": 19.0, "fly": 68.0},
]

const SPAWNS := [
	{"id": "plaza", "name": "1. 主楼广场", "px": Vector2(764, 842), "look": Vector2(782, 635), "pitch": 0.06},
	{"id": "gate", "name": "2. 东南校门", "px": Vector2(1555, 1106), "look": Vector2(1468, 1106), "pitch": 0.02},
	{"id": "avenue", "name": "3. 林荫大道", "px": Vector2(1040, 1104), "look": Vector2(790, 1104), "pitch": 0.01},
	{"id": "east_wing", "name": "4. 东翼教学区与连廊", "px": Vector2(950, 692), "look": Vector2(1030, 645), "pitch": 0.03},
	{"id": "west_wing", "name": "5. 西翼教学区与连廊", "px": Vector2(617, 692), "look": Vector2(540, 640), "pitch": 0.03},
	{"id": "dining", "name": "6. 师生食府", "px": Vector2(506, 418), "look": Vector2(506, 305), "pitch": 0.05},
	{"id": "red_hall", "name": "7. 红色长廊楼", "px": Vector2(488, 545), "look": Vector2(488, 480), "pitch": 0.04},
	{"id": "arch_hall", "name": "8. 双跨弧顶建筑", "px": Vector2(948, 558), "look": Vector2(1068, 535), "pitch": 0.03},
	{"id": "track", "name": "9. 田径场与足球场", "px": Vector2(1222, 440), "look": Vector2(1353, 440), "pitch": 0.01},
	{"id": "courts", "name": "10. 南侧球场区", "px": Vector2(1365, 882), "look": Vector2(1365, 790), "pitch": 0.01},
	{"id": "garden", "name": "11. 后园中轴", "px": Vector2(789, 200), "look": Vector2(789, 534), "pitch": 0.01},
	{"id": "west_blocks", "name": "12. 西侧楼群主道", "px": Vector2(358, 645), "look": Vector2(230, 480), "pitch": 0.04},
]

var layout_data: Dictionary = {}
var reg_data: Dictionary = {}
var trees_data: Array = []
var aerial_shots: Array = []

var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673
var uniform_scale: float = 1.0694548813045577

var colliders: Array[Dictionary] = []
var campus_poly: PackedVector2Array = PackedVector2Array()

var world_env: WorldEnvironment
var env_res: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var camera: Camera3D
var avatar: StudentAvatar

# Player / Camera state
var app_mode: String = "walk"  # "walk" | "fly" | "aerial"
var perspective: String = "1p" # "1p" | "3p"
var tp_distance: float = 4.2
var speed_tier: int = 0
var lighting_idx: int = 0      # 0=Overcast Documentary, 1=CS2 Sun, 2=Golden Dusk
var quality_idx: int = 0       # 0=CS2 Ultra, 1=dGPU High, 2=Esports Fast

var player_pos := Vector3(0.0, 0.12, 58.0)
var vel_y: float = 0.0
var on_ground: bool = true
var yaw: float = 0.0
var pitch: float = 0.05
var char_yaw: float = 0.0
var bob_phase: float = 0.0
var mouse_captured: bool = false

# Aerial Frame-Sync Playback state (21 shots / 5,143 frames)
var aerial_shot_idx: int = 20 # Default to V3 full-campus pull-back shot
var aerial_frame_idx: int = 0
var aerial_playing: bool = false
var aerial_accum: float = 0.0

# HUD references
var hud_layer: CanvasLayer
var top_label: Label
var sub_label: Label
var aerial_label: Label
var spawn_opt: OptionButton
var pause_panel: PanelContainer
var crosshair: ColorRect


func _ready() -> void:
	_load_json_data()
	_build_colliders()
	_setup_environment()
	_load_campus_and_trees()
	_setup_camera_and_avatar()
	_build_hud()
	_apply_lighting(0)
	_apply_quality(0)
	_teleport_to(0)
	_set_mouse_capture(true)


func _load_json_data() -> void:
	layout_data = _read_json("res://data/layout.json", {})
	reg_data = _read_json("res://data/registration.json", {})
	trees_data = _read_json("res://data/r2-trees-data.json", [])

	if reg_data.has("pixel_origin"):
		origin_px = Vector2(float(reg_data["pixel_origin"][0]), float(reg_data["pixel_origin"][1]))
	if reg_data.has("metres_per_rectified_pixel"):
		m_per_px = float(reg_data["metres_per_rectified_pixel"])
	if layout_data.has("uniformScale"):
		uniform_scale = float(layout_data["uniformScale"])

	if reg_data.has("map_to_image"):
		var pts: Array = reg_data["map_to_image"]
		for i in range(mini(12, pts.size())):
			var w := _px_to_world(float(pts[i][0]), float(pts[i][1]))
			campus_poly.append(Vector2(w.x, w.z))

	var tracks_raw = _read_json("res://data/aerial_tracks.json", [])
	if tracks_raw is Array:
		for video_part in tracks_raw:
			if video_part is Array:
				for sh in video_part:
					aerial_shots.append(sh)
		if aerial_shots.size() > 0:
			aerial_shot_idx = aerial_shots.size() - 1


func _read_json(path: String, fallback):
	if not FileAccess.file_exists(path):
		push_warning("Missing data file: " + path)
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return fallback
	var parsed = JSON.parse_string(f.get_as_text())
	return fallback if parsed == null else parsed


func _px_to_world(px: float, pz: float) -> Vector3:
	return Vector3((px - origin_px.x) * m_per_px, 0.0, (pz - origin_px.y) * m_per_px)


func _world_to_px(wx: float, wz: float) -> Vector2:
	return Vector2(wx / m_per_px + origin_px.x, wz / m_per_px + origin_px.y)


func _add_px_collider(l: float, r: float, b: float, f: float, max_y: float) -> void:
	var p0 := _px_to_world(l, b)
	var p1 := _px_to_world(r, f)
	colliders.append({
		"x0": minf(p0.x, p1.x), "x1": maxf(p0.x, p1.x),
		"z0": minf(p0.z, p1.z), "z1": maxf(p0.z, p1.z),
		"max_y": max_y * uniform_scale,
	})


func _build_colliders() -> void:
	var blocks: Dictionary = layout_data.get("blocks", {})
	for key in blocks.keys():
		var blk: Dictionary = blocks[key]
		var rc: Array = blk["rect"]
		var l := float(rc[0])
		var r := float(rc[1])
		var b := float(rc[2])
		var f := float(rc[3])
		var h := float(blk["height"])
		if String(blk.get("group", "")) == "L":
			# Elevated skybridges: ground passage open, only collide with columns
			var along := (f - b) > (r - l)
			var span := maxf(r - l, f - b)
			var count := 1 + int(ceil(span / 16.0))
			for i in range(count):
				var t := 0.5 if count == 1 else (0.025 + 0.95 * float(i) / float(count - 1))
				for s in [0, 1]:
					var cx := (l + 1.0 if s == 0 else r - 1.0) if along else (l + t * (r - l))
					var cz := (b + t * (f - b)) if along else (b + 1.0 if s == 0 else f - 1.0)
					_add_px_collider(cx - 0.65, cx + 0.65, cz - 0.65, cz + 0.65, h)
			continue
		_add_px_collider(l, r, b, f, h)

	# Ground landmark obstacles
	_add_px_collider(774, 790, 761, 777, 0.72)   # Flag plinth
	_add_px_collider(776, 804, 1109, 1137, 6.4)  # South plaza sculpture
	_add_px_collider(1482, 1487, 1079, 1133, 2.75) # Gate name wall
	_add_px_collider(751, 828, 131, 136, 3.72)   # Rear garden wall


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	env_res = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# CS2-style Forward+ post-processing & GI pipeline
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.ssao_enabled = true
	env_res.ssao_radius = 1.6
	env_res.ssao_intensity = 1.85
	env_res.ssao_power = 1.4
	env_res.ssil_enabled = true
	env_res.ssil_radius = 6.0
	env_res.ssil_intensity = 0.85
	env_res.ssr_enabled = true
	env_res.ssr_max_steps = 48
	env_res.glow_enabled = true
	env_res.glow_intensity = 0.32
	env_res.glow_bloom = 0.08
	env_res.glow_hdr_threshold = 1.15
	env_res.volumetric_fog_enabled = true
	env_res.volumetric_fog_density = 0.0022
	env_res.volumetric_fog_length = 420.0
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_density = 0.00085
	env_res.adjustment_enabled = true

	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 340.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _apply_lighting(idx: int) -> void:
	lighting_idx = idx % 3
	if lighting_idx == 0:
		# 0: Documentary Overcast Soft Daylight (strictly matches V1/V2/V3 drone videos & 82 real photos!)
		sky_mat.sky_top_color = Color(0.62, 0.67, 0.72)
		sky_mat.sky_horizon_color = Color(0.80, 0.82, 0.84)
		sky_mat.ground_horizon_color = Color(0.72, 0.74, 0.75)
		sky_mat.ground_bottom_color = Color(0.45, 0.47, 0.48)
		sky_mat.sky_curve = 0.22
		sky_mat.sun_angle_max = 16.0
		env_res.ambient_light_sky_contribution = 0.92
		env_res.ambient_light_energy = 1.05
		env_res.tonemap_exposure = 0.98
		env_res.fog_light_color = Color(0.79, 0.81, 0.83)
		env_res.fog_density = 0.00095
		env_res.volumetric_fog_albedo = Color(0.82, 0.84, 0.86)
		env_res.volumetric_fog_density = 0.0020
		env_res.adjustment_contrast = 1.06
		env_res.adjustment_saturation = 0.88
		sun.light_color = Color(1.0, 0.97, 0.93)
		sun.light_energy = 1.25
		sun.light_angular_distance = 4.5
		sun.rotation_degrees = Vector3(-44.0, -35.0, 0.0)
	elif lighting_idx == 1:
		# 1: CS2 Crisp Daylight (high-contrast Source 2 sunlight + cool sky fill)
		sky_mat.sky_top_color = Color(0.28, 0.52, 0.82)
		sky_mat.sky_horizon_color = Color(0.76, 0.85, 0.93)
		sky_mat.ground_horizon_color = Color(0.68, 0.72, 0.74)
		sky_mat.ground_bottom_color = Color(0.38, 0.42, 0.40)
		sky_mat.sky_curve = 0.14
		sky_mat.sun_angle_max = 6.0
		env_res.ambient_light_sky_contribution = 0.85
		env_res.ambient_light_energy = 0.92
		env_res.tonemap_exposure = 0.94
		env_res.fog_light_color = Color(0.78, 0.85, 0.92)
		env_res.fog_density = 0.00055
		env_res.volumetric_fog_albedo = Color(0.84, 0.89, 0.95)
		env_res.volumetric_fog_density = 0.0014
		env_res.adjustment_contrast = 1.12
		env_res.adjustment_saturation = 0.96
		sun.light_color = Color(1.0, 0.95, 0.86)
		sun.light_energy = 2.45
		sun.light_angular_distance = 1.2
		sun.rotation_degrees = Vector3(-46.0, -42.0, 0.0)
	else:
		# 2: Golden Hour Dusk
		sky_mat.sky_top_color = Color(0.24, 0.34, 0.54)
		sky_mat.sky_horizon_color = Color(0.92, 0.62, 0.42)
		sky_mat.ground_horizon_color = Color(0.58, 0.45, 0.38)
		sky_mat.ground_bottom_color = Color(0.25, 0.22, 0.22)
		sky_mat.sky_curve = 0.16
		sky_mat.sun_angle_max = 10.0
		env_res.ambient_light_sky_contribution = 0.78
		env_res.ambient_light_energy = 0.75
		env_res.tonemap_exposure = 1.02
		env_res.fog_light_color = Color(0.86, 0.65, 0.50)
		env_res.fog_density = 0.00085
		env_res.volumetric_fog_albedo = Color(0.92, 0.70, 0.52)
		env_res.volumetric_fog_density = 0.0024
		env_res.adjustment_contrast = 1.10
		env_res.adjustment_saturation = 1.02
		sun.light_color = Color(1.0, 0.72, 0.44)
		sun.light_energy = 2.10
		sun.light_angular_distance = 2.0
		sun.rotation_degrees = Vector3(-16.0, -78.0, 0.0)


func _apply_quality(idx: int) -> void:
	quality_idx = idx % 3
	if quality_idx == 0:
		# CS2 Ultra (GTX 980M full Forward+ features)
		env_res.ssao_enabled = true
		env_res.ssil_enabled = true
		env_res.ssr_enabled = true
		env_res.volumetric_fog_enabled = true
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 340.0
	elif quality_idx == 1:
		# dGPU High (Balanced high FPS + crisp shadows & SSAO)
		env_res.ssao_enabled = true
		env_res.ssil_enabled = false
		env_res.ssr_enabled = false
		env_res.volumetric_fog_enabled = false
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 240.0
	else:
		# Esports Fast (Max FPS)
		env_res.ssao_enabled = false
		env_res.ssil_enabled = false
		env_res.ssr_enabled = false
		env_res.volumetric_fog_enabled = false
		sun.shadow_enabled = false


func _load_campus_and_trees() -> void:
	# 1. Load Blender-refined pure campus-only HQ GLB
	if ResourceLoader.exists("res://assets/campus_hq.glb"):
		var packed: PackedScene = load("res://assets/campus_hq.glb")
		if packed:
			var inst := packed.instantiate()
			inst.name = "CampusHQ"
			_polish_imported_materials(inst, false)
			add_child(inst)

	# 2. Subtle infinite natural ground apron beyond campus fence (smooth horizon blend, NO fake buildings!)
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600.0, 3600.0)
	apron.mesh = pm
	apron.position = Vector3(0.0, -0.32, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.46, 0.49, 0.44)
	amat.roughness = 0.96
	apron.material_override = amat
	add_child(apron)

	# 3. Instanced scanned 3D trees across all 698 exact R2 positions in a 4x4 frustum-culled spatial grid!
	if trees_data.is_empty():
		return
	var tree_parts: Array[Mesh] = []
	if ResourceLoader.exists("res://assets/campus_tree_hq.glb"):
		var tp: PackedScene = load("res://assets/campus_tree_hq.glb")
		if tp:
			var tmp := tp.instantiate()
			_polish_imported_materials(tmp, true)
			_collect_meshes(tmp, tree_parts)
			tmp.queue_free()

	# Bucket trees into 4x4 spatial chunks so Vulkan Forward+ automatically frustum-culls ~75% of off-screen trees
	var buckets: Dictionary = {}
	for i in range(trees_data.size()):
		var td: Array = trees_data[i]
		var cx := clampi(int((float(td[0]) + 280.0) / 140.0), 0, 3)
		var cz := clampi(int((float(td[1]) + 220.0) / 110.0), 0, 3)
		var key := cx * 4 + cz
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append([i, td])

	var palette := [
		Color(0.86, 0.92, 0.80), Color(0.78, 0.88, 0.74),
		Color(0.92, 0.89, 0.74), Color(0.76, 0.85, 0.72),
	]

	var w_cyl := CylinderMesh.new()
	w_cyl.top_radius = 0.18
	w_cyl.bottom_radius = 0.22
	w_cyl.height = 1.15
	w_cyl.radial_segments = 8
	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.92, 0.93, 0.91)
	w_mat.roughness = 0.92
	w_cyl.material = w_mat

	var r_cyl := CylinderMesh.new()
	r_cyl.top_radius = 0.186
	r_cyl.bottom_radius = 0.186
	r_cyl.height = 0.095
	r_cyl.radial_segments = 8
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.72, 0.15, 0.15)
	r_mat.roughness = 0.80
	r_cyl.material = r_mat

	for key in buckets.keys():
		var entries: Array = buckets[key]
		var b_count := entries.size()
		for part_mesh in tree_parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = part_mesh
			mm.instance_count = b_count
			for j in range(b_count):
				var idx: int = entries[j][0]
				var td: Array = entries[j][1]
				var tx := float(td[0])
				var tz := float(td[1])
				var th := float(td[2])
				var tr := float(td[3])
				var b := Basis(Vector3.UP, fmod(float(idx) * 2.39996, TAU))
				b = b.scaled(Vector3(tr * 2.05, th + tr * 0.82, tr * 2.05))
				mm.set_instance_transform(j, Transform3D(b, Vector3(tx, -0.05, tz)))
				mm.set_instance_color(j, palette[idx % palette.size()])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(mmi)

		# 4. Signature 蓝光中学 whitewashed lower trunks + crimson painted ring (chunked MultiMesh)
		var white_mm := MultiMesh.new()
		white_mm.transform_format = MultiMesh.TRANSFORM_3D
		white_mm.mesh = w_cyl
		white_mm.instance_count = b_count

		var red_mm := MultiMesh.new()
		red_mm.transform_format = MultiMesh.TRANSFORM_3D
		red_mm.mesh = r_cyl
		red_mm.instance_count = b_count

		for j in range(b_count):
			var td: Array = entries[j][1]
			var tx := float(td[0])
			var tz := float(td[1])
			var sc := clampf(float(td[3]) / 3.4, 0.85, 1.25)
			white_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(tx, 0.575, tz)))
			red_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(tx, 1.18, tz)))

		var w_mmi := MultiMeshInstance3D.new()
		w_mmi.multimesh = white_mm
		var r_mmi := MultiMeshInstance3D.new()
		r_mmi.multimesh = red_mm
		add_child(w_mmi)
		add_child(r_mmi)


func _polish_imported_materials(node: Node, is_tree: bool) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mesh: Mesh = node.mesh
		for s in range(mesh.get_surface_count()):
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				var nm := node.name + "|" + mat.resource_name
				if nm.contains("Sign_") or nm.contains("Banner_") or nm.contains("Board_") or nm.contains("Mural_") or nm.contains("Bunting") or nm.contains("Leaves"):
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				if is_tree and nm.contains("Leaves"):
					mat.vertex_color_use_as_albedo = true
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for child in node.get_children():
		_polish_imported_materials(child, is_tree)


func _collect_meshes(node: Node, out_list: Array[Mesh]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		out_list.append(node.mesh)
	for child in node.get_children():
		_collect_meshes(child, out_list)


func _setup_camera_and_avatar() -> void:
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.15
	camera.far = 3500.0
	camera.current = true
	add_child(camera)

	avatar = StudentAvatar.new()
	avatar.visible = false
	add_child(avatar)


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	# Native CJK SystemFont so Chinese HUD labels render crisply on Windows without missing glyphs
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	var ui_theme := Theme.new()
	ui_theme.default_font = cjk_font
	ui_theme.default_font_size = 14

	# Center crosshair (1P mode)
	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.72)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-2, -2)
	hud_layer.add_child(crosshair)

	# Sleek top HUD bar
	var bar := PanelContainer.new()
	bar.theme = ui_theme
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 14
	bar.offset_right = -14
	bar.offset_top = 12
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.14, 0.19, 0.74)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	bar.add_child(hbox)

	spawn_opt = OptionButton.new()
	for s in SPAWNS:
		spawn_opt.add_item(s["name"])
	spawn_opt.item_selected.connect(func(idx: int): _teleport_to(idx))
	hbox.add_child(spawn_opt)

	top_label = Label.new()
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(top_label)

	# Bottom hint & aerial frame-sync readout
	var bot := PanelContainer.new()
	bot.theme = ui_theme
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 14
	bot.offset_right = -14
	bot.offset_bottom = -12
	bot.offset_top = -54
	bot.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(bot)

	var bv := HBoxContainer.new()
	bot.add_child(bv)
	sub_label = Label.new()
	sub_label.text = "WASD移动 · Shift奔跑 · Space跳跃 · C切换第一/第三人称 · V行走/飞行 · F航拍5143帧逐帧对齐 · T切光影 · G切画质 · Esc解锁鼠标"
	sub_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(sub_label)

	aerial_label = Label.new()
	aerial_label.visible = false
	bv.add_child(aerial_label)


func _set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _teleport_to(idx: int) -> void:
	if idx < 0 or idx >= SPAWNS.size():
		return
	var s: Dictionary = SPAWNS[idx]
	spawn_opt.select(idx)
	var p := _px_to_world(s["px"].x, s["px"].y)
	var lk := _px_to_world(s["look"].x, s["look"].y)
	player_pos = Vector3(p.x, _analytic_ground(p.x, p.z), p.z)
	if app_mode == "fly":
		player_pos.y = maxf(player_pos.y + 24.0, 26.0)
	yaw = atan2(-(lk.x - p.x), -(lk.z - p.z))
	char_yaw = yaw
	pitch = -0.18 if perspective == "3p" else float(s["pitch"])
	vel_y = 0.0
	on_ground = (app_mode == "walk")
	if app_mode == "aerial":
		app_mode = "walk"
		camera.fov = 62.0
		aerial_label.visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured and app_mode != "aerial":
		yaw -= event.relative.x * 0.0022
		var min_p := -0.95 if perspective == "3p" else -1.35
		var max_p := 0.55 if perspective == "3p" else 1.35
		pitch = clampf(pitch - event.relative.y * 0.0022, min_p, max_p)

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and perspective == "3p":
			tp_distance = clampf(tp_distance - 0.45, 2.2, 9.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and perspective == "3p":
			tp_distance = clampf(tp_distance + 0.45, 2.2, 9.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not mouse_captured:
			if event.position.y > 64:
				_set_mouse_capture(true)

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_set_mouse_capture(not mouse_captured)
			KEY_C:
				if app_mode == "aerial":
					app_mode = "walk"
					camera.fov = 62.0
				perspective = "3p" if perspective == "1p" else "1p"
				avatar.visible = (perspective == "3p")
				crosshair.visible = (perspective == "1p")
				if perspective == "3p" and pitch > -0.05:
					pitch = -0.18
			KEY_V:
				if app_mode == "fly":
					app_mode = "walk"
					player_pos.y = _analytic_ground(player_pos.x, player_pos.z)
					on_ground = true
				else:
					app_mode = "fly"
					camera.fov = 62.0
					player_pos.y = maxf(player_pos.y + 14.0, 16.0)
					on_ground = false
				aerial_label.visible = false
			KEY_F:
				if app_mode == "aerial":
					app_mode = "walk"
					camera.fov = 62.0
					aerial_playing = false
					aerial_label.visible = false
					avatar.visible = (perspective == "3p")
					crosshair.visible = (perspective == "1p")
				elif not aerial_shots.is_empty():
					app_mode = "aerial"
					aerial_playing = true
					aerial_frame_idx = 0
					avatar.visible = false
					crosshair.visible = false
					aerial_label.visible = true
					_apply_aerial_frame()
			KEY_T:
				_apply_lighting(lighting_idx + 1)
			KEY_G:
				_apply_quality(quality_idx + 1)
			KEY_TAB:
				speed_tier = (speed_tier + 1) % SPEED_TIERS.size()
			KEY_H:
				hud_layer.visible = not hud_layer.visible
			KEY_F11:
				var mode := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(
					DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN
					else DisplayServer.WINDOW_MODE_FULLSCREEN
				)
			KEY_F12:
				var img := get_viewport().get_texture().get_image()
				var path := OS.get_executable_path().get_base_dir().path_join("screenshot_%d.png" % Time.get_ticks_msec())
				img.save_png(path)
			KEY_SPACE:
				if app_mode == "aerial":
					aerial_playing = not aerial_playing
			KEY_BRACKETLEFT:
				if app_mode == "aerial" and not aerial_shots.is_empty():
					aerial_shot_idx = (aerial_shot_idx - 1 + aerial_shots.size()) % aerial_shots.size()
					aerial_frame_idx = 0
					_apply_aerial_frame()
			KEY_BRACKETRIGHT:
				if app_mode == "aerial" and not aerial_shots.is_empty():
					aerial_shot_idx = (aerial_shot_idx + 1) % aerial_shots.size()
					aerial_frame_idx = 0
					_apply_aerial_frame()
			KEY_LEFT:
				if app_mode == "aerial":
					aerial_playing = false
					aerial_frame_idx = maxi(0, aerial_frame_idx - 1)
					_apply_aerial_frame()
			KEY_RIGHT:
				if app_mode == "aerial" and not aerial_shots.is_empty():
					aerial_playing = false
					var sh: Dictionary = aerial_shots[aerial_shot_idx]
					aerial_frame_idx = mini(sh["pose"].size() - 1, aerial_frame_idx + 1)
					_apply_aerial_frame()


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	if app_mode == "aerial":
		_step_aerial(dt)
	else:
		_step_player(dt)
	_update_hud_text()


func _step_aerial(dt: float) -> void:
	if aerial_shots.is_empty():
		return
	if aerial_playing:
		var sh: Dictionary = aerial_shots[aerial_shot_idx]
		var poses: Array = sh["pose"]
		aerial_accum += dt * 30.0
		if aerial_accum >= 1.0:
			var adv := int(aerial_accum)
			aerial_accum -= float(adv)
			aerial_frame_idx += adv
			if aerial_frame_idx >= poses.size():
				aerial_shot_idx = (aerial_shot_idx + 1) % aerial_shots.size()
				aerial_frame_idx = 0
			_apply_aerial_frame()


func _apply_aerial_frame() -> void:
	if aerial_shots.is_empty():
		return
	var sh: Dictionary = aerial_shots[aerial_shot_idx]
	var poses: Array = sh["pose"]
	aerial_frame_idx = clampi(aerial_frame_idx, 0, poses.size() - 1)
	var q: Array = poses[aerial_frame_idx]

	# Exact pixel-locked camera pose from lab/flight.js (right-handed Y-up matches Godot 4 natively!)
	var axis := Vector3(float(q[0]), float(q[1]), float(q[2]))
	var ang := axis.length()
	var R := Basis.IDENTITY if ang < 1e-8 else Basis(axis / ang, ang)
	var t_vec := Vector3(float(q[3]) * uniform_scale, float(q[4]) * uniform_scale, float(q[5]) * uniform_scale)
	var m_inv := Transform3D(R, t_vec).affine_inverse()
	var flip := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))

	camera.global_transform = Transform3D(m_inv.basis * flip, m_inv.origin)
	camera.fov = rad_to_deg(2.0 * atan(225.0 / float(q[6])))
	var pts: Array = sh["pts"]
	aerial_label.text = "航拍逐帧校验 V%d · %s · %.2fs (帧 %d/%d) · [Space播停  [/]切镜头  ←/→单步]" % [
		int(sh["source"]), String(sh["label"]), float(pts[aerial_frame_idx]), aerial_frame_idx + 1, poses.size()
	]


func _step_player(dt: float) -> void:
	var move_x := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var move_z := (1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0)
	var key_turn := (1.0 if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT) else 0.0) \
		- (1.0 if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_RIGHT) else 0.0)
	yaw += key_turn * 1.6 * dt

	var mv := Vector2(move_x, move_z)
	if mv.length() > 1.0:
		mv = mv.normalized()

	var sprint := Input.is_key_pressed(KEY_SHIFT)
	var tier: Dictionary = SPEED_TIERS[speed_tier]
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var rgt := Vector3(cos(yaw), 0.0, -sin(yaw))
	var move_dir := fwd * mv.y + rgt * mv.x
	var actual_speed := 0.0
	var bob := 0.0

	if app_mode == "fly":
		var spd := float(tier["fly"]) * (1.85 if sprint else 1.0)
		var vert := (1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - (1.0 if Input.is_key_pressed(KEY_CTRL) else 0.0)
		player_pos.x = clampf(player_pos.x + move_dir.x * spd * dt, -340.0, 340.0)
		player_pos.z = clampf(player_pos.z + move_dir.z * spd * dt, -280.0, 280.0)
		player_pos.y = clampf(player_pos.y + vert * spd * 0.65 * dt, _analytic_ground(player_pos.x, player_pos.z) + 2.0, 260.0)
		actual_speed = mv.length() * spd
		if mv.length() > 0.08:
			char_yaw = atan2(-move_dir.x, -move_dir.z)
	else:
		var spd := float(tier["sprint"]) if sprint else float(tier["walk"])
		var dx := move_dir.x * spd * dt
		var dz := move_dir.z * spd * dt
		if Vector2(dx, dz).length() > 1e-5:
			var old := player_pos
			_resolve_horizontal(dx, dz)
			actual_speed = Vector2(player_pos.x - old.x, player_pos.z - old.z).length() / dt
			char_yaw = atan2(-move_dir.x, -move_dir.z)

		var gy := _analytic_ground(player_pos.x, player_pos.z)
		if Input.is_key_pressed(KEY_SPACE) and on_ground:
			vel_y = 5.4
			on_ground = false

		if not on_ground:
			vel_y -= 14.5 * dt
			player_pos.y += vel_y * dt
			if player_pos.y <= gy:
				player_pos.y = gy
				vel_y = 0.0
				on_ground = true
		else:
			player_pos.y = lerpf(player_pos.y, gy, minf(1.0, dt * 18.0))

		if perspective == "1p" and on_ground and mv.length() > 0.08:
			bob_phase += dt * (11.2 if sprint else 7.6) * mv.length()
			bob = sin(bob_phase) * (0.048 if sprint else 0.026)

	avatar.update_pose(dt, player_pos, char_yaw, actual_speed, sprint, on_ground, app_mode == "fly")
	_sync_camera(bob)


func _sync_camera(bob: float) -> void:
	if perspective == "1p":
		var ey := player_pos.y if app_mode == "fly" else (player_pos.y + 1.70 + bob)
		camera.global_position = Vector3(player_pos.x, ey, player_pos.z)
		camera.rotation = Vector3(pitch, yaw, 0.0)
		return

	var pivot := Vector3(player_pos.x, player_pos.y if app_mode == "fly" else (player_pos.y + 1.56), player_pos.z)
	var cp := cos(pitch)
	var dir := Vector3(sin(yaw) * cp, -sin(pitch), cos(yaw) * cp)
	var dist := tp_distance if app_mode == "fly" else _camera_clearance(pivot, dir, tp_distance)
	var cpos := pivot + dir * dist
	cpos.y = maxf(_analytic_ground(cpos.x, cpos.z) + 0.38, cpos.y)
	camera.global_position = cpos
	camera.look_at(pivot + Vector3(0.0, 0.08, 0.0), Vector3.UP)


func _analytic_ground(wx: float, wz: float) -> float:
	var p := _world_to_px(wx, wz)
	var px := p.x
	var pz := p.y
	var h := 0.02
	if pz >= 1078 and pz <= 1134 and px >= 60 and px <= 1551:
		h = maxf(h, 0.12)
	if px >= 1478 and px <= 1634 and pz >= 982 and pz <= 1236:
		h = maxf(h, 0.155)
	if px >= 654 and px <= 915 and pz >= 659 and pz <= 1053:
		h = maxf(h, 0.10)
	if px >= 736 and px <= 827 and pz >= 660 and pz <= 685:
		for j in range(6):
			if px >= 743 - j and px <= 820 + j and pz >= 661 and pz <= 676 + (5 - j) * 1.5:
				h = maxf(h, 0.18 * float(j + 1))
	if px >= 445 and px <= 566 and pz >= 318 and pz <= 342:
		for j in range(5):
			if px >= 456 - j * 2 and px <= 555 + j * 2 and pz >= 319 and pz <= 339 - j * 3:
				h = maxf(h, 0.22 + float(j) * 0.17)
	if px >= 1194 and px <= 1515 and pz >= 141 and pz <= 758:
		h = maxf(h, 0.09)
	return h * uniform_scale


func _is_blocked(wx: float, wz: float, fy: float) -> bool:
	var r := 0.36
	for b in colliders:
		if fy > float(b["max_y"]) - 0.15:
			continue
		if wx + r > float(b["x0"]) and wx - r < float(b["x1"]) and wz + r > float(b["z0"]) and wz - r < float(b["z1"]):
			return true
	return false


func _is_inside_campus(wx: float, wz: float) -> bool:
	# Allow Southeast Gate observation apron outside wall
	var p := _world_to_px(wx, wz)
	if p.x >= 1435 and p.x <= 1620 and p.y >= 1020 and p.y <= 1200:
		return true
	if campus_poly.size() < 3:
		return true
	return Geometry2D.is_point_in_polygon(Vector2(wx, wz), campus_poly)


func _resolve_horizontal(dx: float, dz: float) -> void:
	var steps := maxi(1, int(ceil(Vector2(dx, dz).length() / 0.16)))
	var sx := dx / float(steps)
	var sz := dz / float(steps)
	for _i in range(steps):
		var nx := player_pos.x + sx
		if not _is_blocked(nx, player_pos.z, player_pos.y) and _is_inside_campus(nx, player_pos.z):
			player_pos.x = nx
		var nz := player_pos.z + sz
		if not _is_blocked(player_pos.x, nz, player_pos.y) and _is_inside_campus(player_pos.x, nz):
			player_pos.z = nz


func _camera_clearance(origin: Vector3, dir: Vector3, max_dist: float) -> float:
	var best := max_dist
	var inv_x := 1.0 / dir.x if absf(dir.x) > 1e-6 else 1e9
	var inv_y := 1.0 / dir.y if absf(dir.y) > 1e-6 else 1e9
	var inv_z := 1.0 / dir.z if absf(dir.z) > 1e-6 else 1e9
	for b in colliders:
		var t1 := (float(b["x0"]) - 0.15 - origin.x) * inv_x
		var t2 := (float(b["x1"]) + 0.15 - origin.x) * inv_x
		var tmin := minf(t1, t2)
		var tmax := maxf(t1, t2)
		t1 = (-0.2 - origin.y) * inv_y
		t2 = (float(b["max_y"]) + 0.1 - origin.y) * inv_y
		tmin = maxf(tmin, minf(t1, t2))
		tmax = minf(tmax, maxf(t1, t2))
		t1 = (float(b["z0"]) - 0.15 - origin.z) * inv_z
		t2 = (float(b["z1"]) + 0.15 - origin.z) * inv_z
		tmin = maxf(tmin, minf(t1, t2))
		tmax = minf(tmax, maxf(t1, t2))
		if tmax >= maxf(0.05, tmin) and tmin > 0.05 and tmin < best:
			best = maxf(0.55, tmin - 0.28)
	return best


func _update_hud_text() -> void:
	var mode_str := "航拍逐帧校验" if app_mode == "aerial" else (
		("自由飞行" if app_mode == "fly" else "地面行走") + " · " + ("第三人称" if perspective == "3p" else "第一人称")
	)
	var light_names := ["实景阴天柔光", "CS2 晴朗阳光", "金色黄昏"]
	var qual_names := ["极致 CS2 (SSIL+SSR+雾)", "独显高精", "极速竞技"]
	var gpu := RenderingServer.get_video_adapter_name()
	if gpu.length() > 28:
		gpu = gpu.substr(0, 28)
	top_label.text = "%s  |  %s  |  %s  |  步速:%s  |  GPU: %s  |  %d FPS" % [
		mode_str, light_names[lighting_idx], qual_names[quality_idx],
		SPEED_TIERS[speed_tier]["label"], gpu, Engine.get_frames_per_second()
	]
