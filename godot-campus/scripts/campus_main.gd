extends Node3D

## Languang Middle School · CS2-Grade Flagship Native Forward+ Campus Engine (v4.0.0)
## Orchestrates: CameraRig (B feel modes + P photo mode), AudioManager, CampusInteractions (E doors/basketball/bell/discovery),
## AerialSync (F 5143-frame tracking + O real-footage wipe overlay), RadarHud, Rain + Wet SSR, Autumn Ginkgo & Evening Self-Study Night Mode.

const SPAWNS := [
	{"id": "plaza", "name": "1. 主楼广场与可进门厅", "px": Vector2(781, 828), "look": Vector2(781.5, 645), "pitch": 0.06},
	{"id": "gate", "name": "2. 东南张拉膜校门与校名墙", "px": Vector2(1558, 1106), "look": Vector2(1485, 1106), "pitch": 0.03},
	{"id": "avenue", "name": "3. 林荫彩旗大道", "px": Vector2(1040, 1106), "look": Vector2(790, 1106), "pitch": 0.02},
	{"id": "classroom", "name": "4. 西翼 101 实景可进教室", "px": Vector2(506, 816), "look": Vector2(506, 776), "pitch": 0.03},
	{"id": "east_wing", "name": "5. 东翼教学区与连廊", "px": Vector2(950, 692), "look": Vector2(1030, 645), "pitch": 0.03},
	{"id": "west_wing", "name": "6. 西翼教学区与连廊", "px": Vector2(617, 692), "look": Vector2(540, 640), "pitch": 0.03},
	{"id": "dining", "name": "7. 师生食府", "px": Vector2(506, 418), "look": Vector2(506, 305), "pitch": 0.05},
	{"id": "red_hall", "name": "8. 红色长廊楼", "px": Vector2(488, 545), "look": Vector2(488, 480), "pitch": 0.04},
	{"id": "arch_hall", "name": "9. 双跨弧顶建筑", "px": Vector2(948, 558), "look": Vector2(1068, 535), "pitch": 0.03},
	{"id": "track", "name": "10. 田径场与足球场", "px": Vector2(1222, 440), "look": Vector2(1353, 440), "pitch": 0.01},
	{"id": "courts", "name": "11. 南侧篮球互动场", "px": Vector2(1365, 838), "look": Vector2(1365, 768), "pitch": 0.04},
	{"id": "garden", "name": "12. 后园中轴", "px": Vector2(789, 200), "look": Vector2(789, 534), "pitch": 0.01},
]

var layout_data: Dictionary = {}
var reg_data: Dictionary = {}
var trees_data: Array = []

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
var player_hero: CharacterVisual
var companion_hero: CharacterVisual
var companion_enabled: bool = true
var companion_pos := Vector3(2.2, 0.12, 59.5)
var companion_yaw: float = 0.0
var is_mobile: bool = false
var campus_root: Node3D
var rain_particles: GPUParticles3D
var leaf_particles: GPUParticles3D
var night_lights: Array[OmniLight3D] = []
var night_light_base: Array[float] = []
var lamp_glows: Array[Sprite3D] = []
var dusk_sky_mat: ShaderMaterial
var sky_res: Sky
# v5.0.3: Android BaseMaterial3D glass/lamp/window materials whose warm
# emission is driven by the lighting preset (desktop uses shader globals).
var glow_mats: Array[BaseMaterial3D] = []
var glow_base: Array[float] = []

var rig: CameraRig
var audio: AudioManager
var interactions: CampusInteractions
var aerial: AerialSync
var hud: RadarHud
var perf: PerfMonitor
var vehicles: VehicleSystem
var npcs: CampusNPCs
var missions: GtaMissions
var touch_hud: MobileTouchHud
var rpg: GtaRpgSystem
var radio: GtaRadio
var gta_menu: GtaMenuOverlay

var pbr_shader: Shader
var foliage_shader: Shader
var interior_tex: Texture2D
var mat_cache: Dictionary = {}

# Lighting & Weather state
var lighting_idx: int = 2      # 0=Overcast, 1=CS2 Sun, 2=Pink-Violet Dusk (v5.0.3 default), 3=Evening Self-Study Night
var quality_idx: int = 0       # 0=dGPU 60+ CS2 High, 1=Ultra Photo (SSIL+VolFog), 2=Esports Fast
var wet_rain: bool = false
var autumn_season: bool = false
var wet_val: float = 0.0
var night_val: float = 0.0
var autumn_val: float = 0.0
var mouse_captured: bool = false
var user_settings: Dictionary = {}  # v5.0.3: ui_scale + volumes, see game_settings.gd


func _ready() -> void:
	# v5.0.3: restore persisted UI scale / volumes before any audio starts.
	user_settings = GameSettings.load_all()
	GameSettings.apply_volumes(
		float(user_settings["master_volume"]),
		float(user_settings["music_volume"]),
		float(user_settings["sfx_volume"]))
	_load_json_data()
	_build_colliders()

	pbr_shader = load("res://shaders/campus_pbr_wet.gdshader")
	foliage_shader = load("res://shaders/foliage_wind.gdshader")
	if ResourceLoader.exists("res://assets/interior_room_atlas.png"):
		interior_tex = load("res://assets/interior_room_atlas.png")

	_setup_environment()
	_load_campus_and_trees()
	_setup_night_lights_and_rain()
	_setup_dusk_streetscape()

	is_mobile = OS.has_feature("android") or OS.get_name() == "Android"

	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.14
	camera.far = 3500.0
	camera.current = true
	add_child(camera)

	player_hero = CharacterVisual.new()
	player_hero.setup_hero(0, false)
	add_child(player_hero)

	companion_hero = CharacterVisual.new()
	companion_hero.setup_hero(1, true)
	add_child(companion_hero)

	rig = CameraRig.new()
	if is_mobile:
		rig.perspective = "3p"
	add_child(rig)

	audio = AudioManager.new()
	add_child(audio)
	audio.setup(origin_px, m_per_px)
	rig.step_triggered.connect(func(pos: Vector3, sp: bool, imp: float): audio.play_footstep(pos, sp, imp))

	interactions = CampusInteractions.new()
	add_child(interactions)
	interactions.setup(campus_root, SPAWNS, origin_px, m_per_px, uniform_scale, audio)

	vehicles = VehicleSystem.new()
	add_child(vehicles)
	vehicles.setup_vehicles(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"))
	vehicles.horn_honked.connect(func(_pos: Vector3) -> void:
		audio.play_sfx("bell", -1.0, 1.38)
		if rpg: rpg.add_heat(28.0, "广场鸣笛扰民")
	)
	vehicles.nitro_started.connect(func() -> void: audio.play_sfx("nitro_whoosh", -2.0, 1.0))
	vehicles.drift_points_earned.connect(func(pts: int, combo: int) -> void:
		missions.add_drift_score(pts)
		if rpg:
			rpg.driving_skill = minf(100.0, rpg.driving_skill + 0.15)
			if combo >= 3: rpg.add_cash(10, false)
	)
	vehicles.speeding_alert.connect(func(kmh: int) -> void:
		if rpg: rpg.add_heat(55.0, "校内飙车 %d KM/H" % kmh)
	)

	rpg = GtaRpgSystem.new()
	add_child(rpg)
	rpg.setup_rpg(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"), audio)
	rpg.status_toast.connect(func(txt: String) -> void: hud.show_toast(txt))

	radio = GtaRadio.new()
	add_child(radio)
	radio.station_changed.connect(func(st_name: String) -> void: hud.show_toast("车载广播: " + st_name))

	npcs = CampusNPCs.new()
	add_child(npcs)
	npcs.spawn_npcs(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"), is_mobile)

	missions = GtaMissions.new()
	add_child(missions)
	missions.setup_missions(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"))
	missions.mission_event.connect(func(txt: String, win: bool, rew: int) -> void:
		hud.show_toast(txt)
		if win:
			audio.play_sfx("discover_chime", -2.0, 1.0)
		if rew > 0 and rpg:
			rpg.add_cash(rew, true)
			rpg.respect += 15
	)

	aerial = AerialSync.new()
	add_child(aerial)
	aerial.setup(_load_aerial_shots(), uniform_scale)

	hud = RadarHud.new()
	add_child(hud)
	hud.setup(SPAWNS, layout_data.get("blocks", {}), origin_px, m_per_px)
	hud.spawn_selected.connect(func(idx: int): _teleport_to(idx))
	interactions.discovery_updated.connect(func(_c: int, _t: int, msg: String) -> void:
		hud.show_toast(msg)
		if rpg: rpg.add_cash(50, true)
	)

	gta_menu = GtaMenuOverlay.new()
	add_child(gta_menu)
	gta_menu.setup_menu(layout_data.get("blocks", {}), origin_px, m_per_px)
	gta_menu.close_requested.connect(func() -> void: _set_mouse_capture(not is_mobile and not touch_hud.active_enabled))
	gta_menu.gps_waypoint_set.connect(func(wp: Vector3) -> void:
		wp.y = _analytic_ground(wp.x, wp.z)
		missions.set_custom_gps(wp)
	)
	gta_menu.spawn_vehicle_requested.connect(func(idx: int) -> void:
		var vn: String = vehicles.spawn_vehicle_near(idx, rig.player_pos, rig.char_yaw, Callable(self, "_analytic_ground"))
		hud.show_toast("已为您召唤载具: " + vn)
	)
	gta_menu.select_hero_requested.connect(func(hidx: int) -> void:
		player_hero.set_variant(hidx)
		if rig.perspective == "1p" and not vehicles.is_driving():
			rig.perspective = "3p"
		rpg.clear_wanted()
		hud.show_toast("角色切换为: " + player_hero.get_variant_name())
	)
	gta_menu.toggle_companion_requested.connect(Callable(self, "_toggle_companion"))
	gta_menu.toggle_quality_requested.connect(func(qi: int) -> void:
		_apply_quality(qi)
		hud.show_toast("性能画质档案已切换至档位 " + str(qi))
	)
	gta_menu.toggle_lighting_requested.connect(func(_li: int) -> void: _apply_lighting(lighting_idx + 1))
	gta_menu.cheat_action_requested.connect(Callable(self, "_handle_cheat"))

	touch_hud = MobileTouchHud.new()
	add_child(touch_hud)
	touch_hud.interact_pressed.connect(Callable(self, "_handle_interact"))
	touch_hud.horn_pressed.connect(func() -> void: vehicles.trigger_horn())
	touch_hud.outfit_pressed.connect(Callable(self, "_cycle_outfit"))
	touch_hud.companion_pressed.connect(Callable(self, "_toggle_companion"))
	touch_hud.perspective_pressed.connect(Callable(self, "_toggle_perspective"))
	touch_hud.mission_pressed.connect(Callable(self, "_cycle_mission"))
	touch_hud.lighting_pressed.connect(func() -> void: _apply_lighting(lighting_idx + 1))
	touch_hud.aerial_pressed.connect(Callable(self, "_toggle_aerial"))
	touch_hud.menu_pressed.connect(Callable(self, "_toggle_gta_menu"))
	touch_hud.radio_pressed.connect(func() -> void: radio.cycle_station())
	# v5.0.3: settings sliders live in the GTA menu; apply + persist live.
	touch_hud.apply_ui_scale(float(user_settings["ui_scale"]))
	gta_menu.set_settings_values(user_settings)
	gta_menu.settings_changed.connect(Callable(self, "_on_settings_changed"))

	perf = PerfMonitor.new()
	add_child(perf)

	_apply_lighting(2)  # v5.0.3 default: low-poly pink-violet dusk
	_apply_quality(2 if is_mobile else 0)
	_teleport_to(0)
	_set_mouse_capture(not is_mobile)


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


func _load_aerial_shots() -> Array:
	var shots: Array = []
	var tracks_raw = _read_json("res://data/aerial_tracks.json", [])
	if tracks_raw is Array:
		for video_part in tracks_raw:
			if video_part is Array:
				for sh in video_part:
					shots.append(sh)
	return shots


func _read_json(path: String, fallback):
	if not FileAccess.file_exists(path):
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

	_add_px_collider(774, 790, 761, 777, 0.72)     # Flag plinth
	_add_px_collider(776, 804, 1109, 1137, 6.4)    # South plaza sculpture
	_add_px_collider(1482, 1487, 1079, 1133, 2.75) # Gate name wall
	_add_px_collider(1511, 1523, 1098, 1114, 2.6)  # Curved '蓝光中学' stone island
	_add_px_collider(751, 828, 131, 136, 3.72)     # Rear garden wall


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	env_res = Environment.new()
	sky_res = Sky.new()
	var sky := sky_res
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	var dusk_shader: Shader = load("res://shaders/dusk_sky.gdshader")
	if dusk_shader:
		dusk_sky_mat = ShaderMaterial.new()
		dusk_sky_mat.shader = dusk_shader
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.ssao_enabled = true
	env_res.ssao_radius = 1.4
	env_res.ssao_intensity = 1.65
	env_res.ssao_power = 1.35
	env_res.ssil_enabled = false
	env_res.ssil_radius = 5.0
	env_res.ssil_intensity = 0.75
	env_res.ssr_enabled = false
	env_res.ssr_max_steps = 36
	env_res.glow_enabled = true
	env_res.glow_intensity = 0.55
	env_res.glow_bloom = 0.16
	env_res.glow_hdr_threshold = 0.92
	env_res.volumetric_fog_enabled = false
	env_res.volumetric_fog_density = 0.0018
	env_res.volumetric_fog_length = 380.0
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_density = 0.00035
	env_res.adjustment_enabled = true

	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _load_campus_and_trees() -> void:
	# v5.0.1: campus buildings were invisible on Android (trees/cars/characters fine).
	# Add to tree BEFORE material upgrade, force cull/LOD safety, and fall back to
	# procedural layout boxes if the GLB fails to load, so the scene is never empty.
	var campus_ok := false
	if ResourceLoader.exists("res://assets/campus_hq.glb"):
		var packed: PackedScene = load("res://assets/campus_hq.glb")
		if packed:
			campus_root = packed.instantiate()
			campus_root.name = "CampusHQ"
			add_child(campus_root)
			_upgrade_materials(campus_root, false)
			_force_campus_visibility(campus_root)
			campus_ok = _count_mesh_instances(campus_root) > 0
			print("[Campus] campus_hq loaded, mesh instances: ", _count_mesh_instances(campus_root))
	if not campus_ok:
		push_warning("[Campus] campus_hq.glb failed to load; using procedural layout fallback")
		_build_layout_fallback()

	# GPU Wind-Fluttering Main Plaza National Flag
	var flag_mesh := PlaneMesh.new()
	flag_mesh.size = Vector2(3.6, 2.2)
	flag_mesh.subdivide_width = 14
	flag_mesh.subdivide_depth = 6
	var flag_mi := MeshInstance3D.new()
	flag_mi.mesh = flag_mesh
	var wp := _px_to_world(782.0, 769.0)
	flag_mi.position = Vector3(wp.x + 1.85, 13.85, wp.z + 0.08)
	flag_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	if foliage_shader:
		var fm := ShaderMaterial.new()
		fm.shader = foliage_shader
		fm.set_shader_parameter("is_foliage", false)
		fm.set_shader_parameter("is_flag", true)
		fm.set_shader_parameter("albedo_tint", Color(0.84, 0.14, 0.12))
		fm.set_shader_parameter("roughness_val", 0.78)
		flag_mi.material_override = fm
	add_child(flag_mi)

	# Horizon natural apron (converted to wet PBR shader so rain puddles extend seamlessly)
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600.0, 3600.0)
	apron.mesh = pm
	apron.position = Vector3(0.0, -0.32, 0.0)
	if pbr_shader:
		var sm := ShaderMaterial.new()
		sm.shader = pbr_shader
		sm.set_shader_parameter("albedo_tint", Color(0.36, 0.34, 0.44))
		sm.set_shader_parameter("roughness_val", 0.55)
		sm.set_shader_parameter("is_ground", true)
		sm.set_shader_parameter("ao_strength", 0.0)
		apron.material_override = sm
	add_child(apron)

	# 4x4 Frustum-Culled 698 Scanned Trees via MultiMeshInstance3D + GPU Wind Shader
	if trees_data.is_empty():
		return
	var tree_parts: Array[Mesh] = []
	if ResourceLoader.exists("res://assets/campus_tree_hq.glb"):
		var tp: PackedScene = load("res://assets/campus_tree_hq.glb")
		if tp:
			var tmp := tp.instantiate()
			_upgrade_materials(tmp, true)
			_collect_meshes(tmp, tree_parts)
			tmp.queue_free()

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
		Color(0.52, 0.92, 0.50), Color(0.40, 0.84, 0.46),
		Color(0.66, 0.94, 0.42), Color(0.36, 0.78, 0.52),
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
				var b := Basis(Vector3.UP, fmod(float(idx) * 2.39996, TAU))
				b = b.scaled(Vector3(float(td[3]) * 2.05, float(td[2]) + float(td[3]) * 0.82, float(td[3]) * 2.05))
				mm.set_instance_transform(j, Transform3D(b, Vector3(float(td[0]), -0.05, float(td[1]))))
				mm.set_instance_color(j, palette[idx % palette.size()])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			var is_leaf: bool = part_mesh.resource_name.contains("Lush")
			if not is_leaf and part_mesh.get_surface_count() > 0:
				var sm_chk := part_mesh.surface_get_material(0) as ShaderMaterial
				if sm_chk != null:
					is_leaf = bool(sm_chk.get_shader_parameter("is_foliage"))
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_leaf else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 180.0 if (OS.has_feature("android") or OS.get_name() == "Android") else 275.0
			add_child(mmi)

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
			var sc := clampf(float(td[3]) / 3.4, 0.85, 1.25)
			white_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(float(td[0]), 0.575, float(td[1]))))
			red_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(float(td[0]), 1.18, float(td[1]))))
		var w_mmi := MultiMeshInstance3D.new()
		w_mmi.multimesh = white_mm
		w_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w_mmi.visibility_range_end = 190.0
		var r_mmi := MultiMeshInstance3D.new()
		r_mmi.multimesh = red_mm
		r_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r_mmi.visibility_range_end = 190.0
		add_child(w_mmi)
		add_child(r_mmi)


func _count_mesh_instances(node: Node) -> int:
	var n := 0
	if node is MeshInstance3D and node.mesh != null:
		n += 1
	for c in node.get_children():
		n += _count_mesh_instances(c)
	return n


func _force_campus_visibility(node: Node) -> void:
	# Defeat frustum/LOD culling surprises on mobile GPUs for the huge campus meshes.
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visible = true
		mi.extra_cull_margin = 1200.0
		mi.lod_bias = 8.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			mi.custom_aabb = aabb.grow(600.0)
	elif node is Node3D:
		(node as Node3D).visible = true
	for c in node.get_children():
		_force_campus_visibility(c)


func _build_layout_fallback() -> void:
	# Procedural buildings from layout.json blocks (only if campus_hq.glb is missing).
	var root := Node3D.new()
	root.name = "CampusFallback"
	add_child(root)
	campus_root = root
	var palette := {
		"A": Color(0.82, 0.62, 0.52), "W": Color(0.78, 0.66, 0.55),
		"E": Color(0.78, 0.66, 0.55), "B": Color(0.72, 0.60, 0.52),
		"F": Color(0.65, 0.62, 0.58), "R": Color(0.70, 0.45, 0.40),
		"H": Color(0.45, 0.62, 0.70), "L": Color(0.75, 0.70, 0.62),
	}
	var blocks: Dictionary = layout_data.get("blocks", {})
	for key in blocks.keys():
		var blk: Dictionary = blocks[key]
		var rc: Array = blk.get("rect", [])
		if rc.size() < 4:
			continue
		var p0 := _px_to_world(float(rc[0]), float(rc[2]))
		var p1 := _px_to_world(float(rc[1]), float(rc[3]))
		var h := float(blk.get("height", 12.0)) * uniform_scale
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(maxf(1.0, absf(p1.x - p0.x)), h, maxf(1.0, absf(p1.z - p0.z)))
		mi.mesh = bm
		mi.position = Vector3((p0.x + p1.x) * 0.5, h * 0.5, (p0.z + p1.z) * 0.5)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = palette.get(String(blk.get("group", "")), Color(0.75, 0.68, 0.60))
		mat.roughness = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
	# Plaza/ground slab so the spawn area is never bare apron.
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(560.0, 460.0)
	ground.mesh = gm
	ground.position = Vector3(10.0, 0.02, 10.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.62, 0.64, 0.58)
	gmat.roughness = 0.95
	ground.material_override = gmat
	root.add_child(ground)


func _upgrade_materials(node: Node, is_tree: bool) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mesh: Mesh = node.mesh
		for s in range(mesh.get_surface_count()):
			var mat := mesh.surface_get_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var bm := mat as BaseMaterial3D
			var nm := node.name + "|" + bm.resource_name
			var cache_key := str(bm.get_instance_id()) + ("_T" if is_tree else "_B")
			if mat_cache.has(cache_key):
				mesh.surface_set_material(s, mat_cache[cache_key])
				continue

			if is_tree and foliage_shader:
				var fm := ShaderMaterial.new()
				fm.shader = foliage_shader
				fm.set_shader_parameter("is_foliage", nm.contains("Leaves") or nm.contains("Branches"))
				fm.set_shader_parameter("has_albedo", bm.albedo_texture != null)
				if bm.albedo_texture: fm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				fm.set_shader_parameter("albedo_tint", bm.albedo_color)
				fm.set_shader_parameter("sway_amp", 0.08 if nm.contains("Leaves") else 0.03)
				mat_cache[cache_key] = fm
				mesh.surface_set_material(s, fm)
				continue

			if nm.contains("Bunting") and foliage_shader:
				var fm := ShaderMaterial.new()
				fm.shader = foliage_shader
				fm.set_shader_parameter("is_foliage", false)
				fm.set_shader_parameter("is_bunting", true)
				fm.set_shader_parameter("albedo_tint", bm.albedo_color)
				mat_cache[cache_key] = fm
				mesh.surface_set_material(s, fm)
				continue

			if nm.contains("Sign_") or nm.contains("Banner_") or nm.contains("Board_") or nm.contains("Mural_") or nm.contains("Classroom_") or nm.contains("Lobby_Ethos") or nm.contains("Door_") or nm.contains("Vending_Front_") or nm.contains("Bulletin_Face_"):
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[cache_key] = bm
				continue

			if OS.has_feature("android") or OS.get_name() == "Android":
				# v5.0.1 Android: keep the imported BaseMaterial3D for campus meshes.
				# The custom wet-PBR ShaderMaterial replacement is the layer that
				# rendered buildings invisible on the Mobile renderer; the apron
				# (same shader, no textures/vertex-color) still uses it.
				# v5.0.3: restyle that BaseMaterial3D into flat low-poly colour
				# blocks instead (no shader swap, so the v5.0.1 fix holds).
				_stylize_flat_material(bm, nm)
				mat_cache[cache_key] = bm
				continue

			if pbr_shader:
				var sm := ShaderMaterial.new()
				sm.shader = pbr_shader
				sm.set_shader_parameter("has_albedo", bm.albedo_texture != null)
				if bm.albedo_texture: sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				sm.set_shader_parameter("has_normal", bm.normal_texture != null)
				if bm.normal_texture:
					sm.set_shader_parameter("normal_tex", bm.normal_texture)
					sm.set_shader_parameter("normal_scale", bm.normal_scale)
				sm.set_shader_parameter("has_rough", bm.roughness_texture != null)
				if bm.roughness_texture: sm.set_shader_parameter("rough_tex", bm.roughness_texture)
				sm.set_shader_parameter("albedo_tint", bm.albedo_color)
				sm.set_shader_parameter("roughness_val", bm.roughness)
				sm.set_shader_parameter("metallic_val", bm.metallic)
				if bm.emission_enabled:
					sm.set_shader_parameter("base_emission", bm.emission_energy_multiplier)
					sm.set_shader_parameter("emission_color", Vector3(bm.emission.r, bm.emission.g, bm.emission.b))
				# Strict match: ONLY 'glass' (fixes Bug #3 where painted blue pillars & aqua sports roof glowed at night!)
				var is_glass_mat := nm.to_lower().contains("glass")
				sm.set_shader_parameter("is_glass", is_glass_mat)
				sm.set_shader_parameter("is_lamp_bulb", nm.contains("LampBulb") or nm.contains("InteriorLight"))
				if is_glass_mat and interior_tex:
					sm.set_shader_parameter("has_interior", true)
					sm.set_shader_parameter("interior_tex", interior_tex)
				mat_cache[cache_key] = sm
				mesh.surface_set_material(s, sm)
	for child in node.get_children():
		_upgrade_materials(child, is_tree)


## v5.0.3 low-poly restyle for imported BaseMaterial3D (Android path):
## drop photographic PBR maps, snap known surfaces to a saturated flat
## palette, per-vertex lighting for faceted blocks, warm emissive windows,
## and damp reflective ground. Signs/banners keep their textures (handled
## earlier in _upgrade_materials and never reach here).
func _stylize_flat_material(bm: BaseMaterial3D, nm: String) -> void:
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.vertex_color_use_as_albedo = true
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and bm.albedo_color.a >= 0.99:
		bm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var low := nm.to_lower()
	var flat := Color(-1, -1, -1)
	var rough := 0.92
	var metal := 0.0
	# Light plaster facades stay light (v5.0.2), tinted per building family.
	if low.contains("brick"): flat = Color(0.96, 0.90, 0.84)
	elif low.contains("warm"): flat = Color(0.97, 0.91, 0.82)
	elif low.contains("peach"): flat = Color(0.98, 0.89, 0.80)
	elif low.contains("rust"): flat = Color(0.94, 0.85, 0.78)
	elif low.contains("wine"): flat = Color(0.93, 0.83, 0.80)
	elif low.contains("pink"): flat = Color(0.97, 0.89, 0.86)
	elif low.contains("rose"): flat = Color(0.96, 0.87, 0.84)
	elif low.contains("lawn") or low.contains("pitch") or low.contains("stripe"): flat = Color(0.16, 0.55, 0.24)
	elif low.contains("green") or low.contains("fern") or low.contains("hedge") or low.contains("planter"): flat = Color(0.10, 0.46, 0.20)
	elif low.contains("road") or low.contains("soil"): flat = Color(0.30, 0.30, 0.42); rough = 0.22; metal = 0.35
	elif low.contains("pave") or low.contains("terrace") or low.contains("slab"): flat = Color(0.52, 0.48, 0.60); rough = 0.28; metal = 0.30
	elif low.contains("roof"): flat = Color(0.42, 0.38, 0.52); rough = 0.55; metal = 0.10
	elif low.contains("track"): flat = Color(0.78, 0.30, 0.26)
	elif low.contains("court"): flat = Color(0.82, 0.46, 0.30)
	elif low.contains("surf"): flat = Color(0.20, 0.62, 0.66)
	if flat.r >= 0.0:
		bm.albedo_texture = null
		bm.albedo_color = flat
	else:
		# Unknown surface: keep its colour, push saturation, drop detail maps.
		var c := bm.albedo_color
		var lum := (c.r + c.g + c.b) / 3.0
		bm.albedo_color = Color(
			clampf(lum + (c.r - lum) * 1.35, 0.0, 1.0),
			clampf(lum + (c.g - lum) * 1.35, 0.0, 1.0),
			clampf(lum + (c.b - lum) * 1.35, 0.0, 1.0), c.a)
		# Unknown textured surfaces are image planes (signs/posters): keep
		# their texture; only known architectural surfaces go flat above.
	bm.normal_enabled = false
	bm.roughness_texture = null
	bm.metallic_texture = null
	bm.roughness = rough
	bm.metallic = metal
	bm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED if metal < 0.05 else BaseMaterial3D.SPECULAR_SCHLICK_GGX
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	# Warm lit windows / lamps at dusk (energy driven by _apply_lighting).
	if low.contains("glass") or low.contains("lampbulb") or low.contains("interiorlight") or low.contains("lantern"):
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.72, 0.38) if not low.contains("lantern") else Color(1.0, 0.30, 0.18)
		bm.emission_energy_multiplier = 0.25
		if low.contains("glass"):
			bm.albedo_color = Color(0.16, 0.20, 0.34)
			bm.roughness = 0.18
			bm.metallic = 0.30
			bm.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		glow_mats.append(bm)
		glow_base.append(2.6 if low.contains("lampbulb") else 1.5)

func _collect_meshes(node: Node, out_list: Array[Mesh]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		out_list.append(node.mesh)
	for child in node.get_children():
		_collect_meshes(child, out_list)


func _setup_night_lights_and_rain() -> void:
	# 12 non-shadow-casting warm OmniLight3Ds along Avenue, Gate, Plaza, Lobby & Classroom (zero shadow cost!)
	var light_pts := [
		[781.5, 4.0, 646.0, 26.0, 2.8], # Main Lobby
		[781.5, 4.2, 666.0, 32.0, 3.2], # Main Portico
		[496.0, 3.1, 774.5, 24.0, 2.8], # Classroom 101
		[455.0, 5.5, 788.0, 36.0, 2.4], # West Wing night fill
		[1110.0, 5.5, 798.0, 36.0, 2.4],# East Wing night fill
		[781.5, 7.5, 860.0, 48.0, 1.8], # Central Plaza
		[1505.0, 6.2, 1106.0, 38.0, 2.6],# Southeast Gate tensile plaza
		[1320.0, 6.0, 1106.0, 38.0, 2.0],# Avenue East
		[1120.0, 6.0, 1106.0, 38.0, 2.0],# Avenue Mid
		[900.0, 6.0, 1106.0, 38.0, 2.0], # Avenue West
	]
	for lp in light_pts:
		var ol := OmniLight3D.new()
		var p := _px_to_world(float(lp[0]), float(lp[2]))
		ol.position = Vector3(p.x, float(lp[1]), p.z)
		ol.omni_range = float(lp[3])
		ol.light_energy = float(lp[4])
		ol.light_color = Color(1.0, 0.72, 0.42)
		ol.shadow_enabled = false
		ol.visible = false
		add_child(ol)
		night_lights.append(ol)
		night_light_base.append(float(lp[4]))
		_add_lamp_glow(Vector3(p.x, float(lp[1]) + 0.4, p.z), 3.2)

	# Lightweight Rain GPUParticles3D centered around camera
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 1400
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.5
	rain_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 4.0, 26.0)
	pm.direction = Vector3(-0.08, -1.0, -0.04)
	pm.spread = 3.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 24.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	rain_particles.process_material = pm

	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.42, 0.015)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.76, 0.84, 0.92, 0.35)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dmat
	rain_particles.draw_pass_1 = drop
	add_child(rain_particles)

	# v5.0.3: drifting yellow leaves around the camera (reference stills).
	leaf_particles = GPUParticles3D.new()
	leaf_particles.amount = 150 if (OS.has_feature("android") or OS.get_name() == "Android") else 260
	leaf_particles.lifetime = 7.0
	leaf_particles.preprocess = 7.0
	leaf_particles.emitting = true
	var lpm := ParticleProcessMaterial.new()
	lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lpm.emission_box_extents = Vector3(24.0, 6.0, 24.0)
	lpm.direction = Vector3(0.35, -1.0, 0.15)
	lpm.spread = 38.0
	lpm.initial_velocity_min = 0.5
	lpm.initial_velocity_max = 1.3
	lpm.gravity = Vector3(0.25, -0.55, 0.10)
	lpm.damping_min = 0.4
	lpm.damping_max = 0.9
	lpm.angular_velocity_min = -160.0
	lpm.angular_velocity_max = 160.0
	lpm.scale_min = 0.7
	lpm.scale_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.98, 0.80, 0.25, 0.0))
	ramp.set_color(1, Color(0.92, 0.45, 0.18, 0.0))
	ramp.add_point(0.18, Color(0.98, 0.80, 0.25, 0.95))
	ramp.add_point(0.75, Color(0.95, 0.58, 0.20, 0.95))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	lpm.color_ramp = ramp_tex
	leaf_particles.process_material = lpm
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.16, 0.11)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1, 1, 1, 1)
	lmat.vertex_color_use_as_albedo = true
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.material = lmat
	leaf_particles.draw_pass_1 = leaf
	add_child(leaf_particles)


## Warm halo sprite for street lamps / lit entrances (dusk & night only).
func _add_lamp_glow(pos: Vector3, size_m: float) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.78, 0.45, 0.85))
	grad.set_color(1, Color(1.0, 0.62, 0.30, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = size_m / 128.0
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = false
	sp.position = pos
	sp.visible = false
	add_child(sp)
	lamp_glows.append(sp)


## Append a thin square-section beam between two points into vertex arrays.
func _beam(verts: PackedVector3Array, norms: PackedVector3Array, a: Vector3, b: Vector3, r: float) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.05:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized() * r
	var up := dir.cross(side).normalized() * r
	var c := [a - side - up, a + side - up, a + side + up, a - side + up,
		b - side - up, b + side - up, b + side + up, b - side + up]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	for f in faces:
		var n: Vector3 = (c[f[1]] - c[f[0]]).cross(c[f[2]] - c[f[0]]).normalized()
		for idx in [f[0], f[1], f[2], f[0], f[2], f[3]]:
			verts.append(c[idx])
			norms.append(n)


## Append a flat quad (a,b,c,d counter-clockwise) into vertex arrays.
func _quad(verts: PackedVector3Array, norms: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v in [a, b, c, a, c, d]:
		verts.append(v)
		norms.append(n)

func _merged_mesh(verts: PackedVector3Array, norms: PackedVector3Array, mat: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 800.0
	return mi


## v5.0.3 dusk streetscape around the campus: utility poles with sagging
## wires, two transmission-tower silhouettes, avenue street lamps, and a
## low residential row with a small shop + warm windows south of the avenue.
## All original procedural geometry, merged into a handful of draw calls.
func _setup_dusk_streetscape() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.10, 0.09, 0.16)
	dark.roughness = 0.9
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var pole_tops: Array[Vector3] = []
	# Utility poles along the south side of the avenue.
	for i in range(9):
		var px := 180.0 + float(i) * 165.0
		var base := _px_to_world(px, 1152.0)
		var top := Vector3(base.x, 9.5, base.z)
		_beam(verts, norms, Vector3(base.x, 0.0, base.z), top, 0.14)
		for arm_y in [8.2, 9.0]:
			_beam(verts, norms, Vector3(base.x, arm_y, base.z - 1.5), Vector3(base.x, arm_y, base.z + 1.5), 0.07)
		pole_tops.append(top)
	# Sagging wires between consecutive poles (3 lines, catenary-ish).
	for i in range(pole_tops.size() - 1):
		for off in [-1.4, 0.0, 1.4]:
			var a := pole_tops[i] + Vector3(0, -0.5, off)
			var b := pole_tops[i + 1] + Vector3(0, -0.5, off)
			var prev := a
			for seg in range(1, 9):
				var t := float(seg) / 8.0
				var pt := a.lerp(b, t)
				pt.y -= sin(t * PI) * 1.1
				_beam(verts, norms, prev, pt, 0.022)
				prev = pt
	# Transmission towers: east beyond the gate + far northwest silhouette.
	var tower_bases := [_px_to_world(1880.0, 980.0), _px_to_world(-160.0, 60.0)]
	var tower_tops: Array[Vector3] = []
	for tb in tower_bases:
		var hgt := 44.0
		var half := 5.5
		var corners := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
		for lvl in range(6):
			var t0 := float(lvl) / 6.0
			var t1 := float(lvl + 1) / 6.0
			var w0 := lerpf(1.0, 0.22, t0)
			var w1 := lerpf(1.0, 0.22, t1)
			for ci in range(4):
				var c0: Vector2 = corners[ci]
				var c1: Vector2 = corners[(ci + 1) % 4]
				_beam(verts, norms, Vector3(tb.x + c0.x * w0, hgt * t0, tb.z + c0.y * w0),
					Vector3(tb.x + c0.x * w1, hgt * t1, tb.z + c0.y * w1), 0.16)
				_beam(verts, norms, Vector3(tb.x + c0.x * w0, hgt * t0, tb.z + c0.y * w0),
					Vector3(tb.x + c1.x * w0, hgt * t0, tb.z + c1.y * w0), 0.09)
				_beam(verts, norms, Vector3(tb.x + c0.x * w0, hgt * t0, tb.z + c0.y * w0),
					Vector3(tb.x + c1.x * w1, hgt * t1, tb.z + c1.y * w1), 0.07)
		for arm_i in range(3):
			var ay := hgt * (0.72 + 0.13 * float(arm_i))
			var aw := 7.5 - float(arm_i) * 1.2
			_beam(verts, norms, Vector3(tb.x - aw, ay, tb.z), Vector3(tb.x + aw, ay, tb.z), 0.14)
		tower_tops.append(Vector3(tb.x, hgt, tb.z))
	# Long diagonal high-voltage lines from the east tower toward the avenue.
	if pole_tops.size() > 2:
		for off in [-6.0, 0.0, 6.0]:
			var a := tower_tops[0] + Vector3(off, -6.0, 0)
			var b := pole_tops[pole_tops.size() - 1] + Vector3(0, 0.5, off * 0.2)
			var prev2 := a
			for seg in range(1, 13):
				var t := float(seg) / 12.0
				var pt := a.lerp(b, t)
				pt.y -= sin(t * PI) * 3.2
				_beam(verts, norms, prev2, pt, 0.03)
				prev2 = pt
	add_child(_merged_mesh(verts, norms, dark))

	# Avenue street lamps (north edge): pole + arm + warm bulb + halo.
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.80, 0.50)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.38)
	lamp_mat.emission_energy_multiplier = 0.25
	glow_mats.append(lamp_mat)
	glow_base.append(3.2)
	var lverts := PackedVector3Array()
	var lnorms := PackedVector3Array()
	for i in range(8):
		var px2 := 260.0 + float(i) * 170.0
		var lb := _px_to_world(px2, 1062.0)
		_beam(lverts, lnorms, Vector3(lb.x, 0, lb.z), Vector3(lb.x, 6.4, lb.z), 0.09)
		_beam(lverts, lnorms, Vector3(lb.x, 6.4, lb.z), Vector3(lb.x, 6.7, lb.z + 1.6), 0.06)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		sm.radial_segments = 10
		sm.rings = 6
		bulb.mesh = sm
		bulb.material_override = lamp_mat
		bulb.position = Vector3(lb.x, 6.6, lb.z + 1.7)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bulb)
		_add_lamp_glow(bulb.position, 4.2)
	add_child(_merged_mesh(lverts, lnorms, dark))

	# Low residential row + small shop south of the avenue, warm windows.
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.78, 0.48)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.72, 0.38)
	win_mat.emission_energy_multiplier = 0.25
	glow_mats.append(win_mat)
	glow_base.append(2.0)
	var wverts := PackedVector3Array()
	var wnorms := PackedVector3Array()
	var house_cols := [Color(0.55, 0.52, 0.66), Color(0.66, 0.56, 0.62), Color(0.48, 0.52, 0.68),
		Color(0.70, 0.62, 0.60), Color(0.52, 0.58, 0.64), Color(0.62, 0.54, 0.70)]
	for i in range(6):
		var hx := 240.0 + float(i) * 215.0
		var hb := _px_to_world(hx, 1235.0)
		var hw := 34.0 + float(i % 3) * 7.0
		var hh := 9.0 + float(i % 2) * 4.5
		var house := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(hw, hh, 16.0)
		house.mesh = bm2
		house.position = Vector3(hb.x, hh * 0.5, hb.z)
		var hm := StandardMaterial3D.new()
		hm.albedo_color = house_cols[i]
		hm.roughness = 0.92
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		house.material_override = hm
		house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(house)
		# Flat roof slab + lit windows on the avenue-facing side.
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(hw + 1.2, 0.5, 17.2)
		roof.mesh = rm
		roof.position = Vector3(hb.x, hh + 0.25, hb.z)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.30, 0.26, 0.40)
		rmat.roughness = 0.9
		roof.material_override = rmat
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(roof)
		for fx in range(4):
			for fy in range(2):
				if (i * 7 + fx * 3 + fy) % 3 == 0:
					continue
				var wx := hb.x - hw * 0.36 + float(fx) * hw * 0.24
				var wy := 2.6 + float(fy) * 3.6
				if wy > hh - 1.2:
					continue
				var wz := hb.z - 8.06
				_quad(wverts, wnorms, Vector3(wx - 1.0, wy - 0.8, wz), Vector3(wx + 1.0, wy - 0.8, wz),
					Vector3(wx + 1.0, wy + 0.8, wz), Vector3(wx - 1.0, wy + 0.8, wz))
	# Small shop with awning + teal sign board near the gate approach.
	var sb := _px_to_world(1330.0, 1218.0)
	var shop := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(26.0, 5.2, 13.0)
	shop.mesh = sbm
	shop.position = Vector3(sb.x, 2.6, sb.z)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.72, 0.66, 0.62)
	smat.roughness = 0.9
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	shop.material_override = smat
	shop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shop)
	var awning := MeshInstance3D.new()
	var awm := BoxMesh.new()
	awm.size = Vector3(27.0, 0.25, 4.2)
	awning.mesh = awm
	awning.position = Vector3(sb.x, 4.1, sb.z - 8.2)
	awning.rotation_degrees = Vector3(-14.0, 0, 0)
	var awmat := StandardMaterial3D.new()
	awmat.albedo_color = Color(0.85, 0.30, 0.32)
	awmat.roughness = 0.85
	awning.material_override = awmat
	awning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(awning)
	var sign := MeshInstance3D.new()
	var sgm := BoxMesh.new()
	sgm.size = Vector3(16.0, 1.7, 0.3)
	sign.mesh = sgm
	sign.position = Vector3(sb.x, 5.9, sb.z - 6.4)
	var sgmat := StandardMaterial3D.new()
	sgmat.albedo_color = Color(0.05, 0.42, 0.48)
	sgmat.emission_enabled = true
	sgmat.emission = Color(0.10, 0.65, 0.70)
	sgmat.emission_energy_multiplier = 0.25
	glow_mats.append(sgmat)
	glow_base.append(1.1)
	sign.material_override = sgmat
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)
	# Shopfront warm glass strip.
	_quad(wverts, wnorms, Vector3(sb.x - 10.0, 0.5, sb.z - 6.56), Vector3(sb.x + 10.0, 0.5, sb.z - 6.56),
		Vector3(sb.x + 10.0, 3.3, sb.z - 6.56), Vector3(sb.x - 10.0, 3.3, sb.z - 6.56))
	add_child(_merged_mesh(wverts, wnorms, win_mat))


func _apply_lighting(idx: int) -> void:
	lighting_idx = idx % 4
	var is_dusk := (lighting_idx == 2)
	var is_night := (lighting_idx == 3)
	# Street lamps, halos and warm windows come on at dusk, full at night.
	var glow_amt := 1.0 if is_night else (0.72 if is_dusk else 0.06)
	for i in range(night_lights.size()):
		night_lights[i].visible = is_dusk or is_night
		night_lights[i].light_energy = night_light_base[i] * (1.0 if is_night else 0.75)
	for sp in lamp_glows:
		sp.visible = is_dusk or is_night
		sp.modulate.a = 0.85 if is_night else 0.62
	for i in range(glow_mats.size()):
		glow_mats[i].emission_energy_multiplier = 0.12 + glow_base[i] * glow_amt
	RenderingServer.global_shader_parameter_set("campus_dusk", 1.0 if is_dusk else (0.75 if is_night else 0.25))

	if lighting_idx == 0:
		# 0: Documentary Overcast Soft Daylight (low-poly grade stays mild)
		sky_res.sky_material = sky_mat
		sky_mat.sky_top_color = Color(0.55, 0.65, 0.80)
		sky_mat.sky_horizon_color = Color(0.85, 0.87, 0.90)
		sky_mat.ground_horizon_color = Color(0.70, 0.72, 0.76)
		sky_mat.ground_bottom_color = Color(0.42, 0.44, 0.48)
		sky_mat.sky_curve = 0.22
		env_res.ambient_light_sky_contribution = 0.92
		env_res.ambient_light_energy = 1.02
		env_res.tonemap_exposure = 0.98
		env_res.fog_light_color = Color(0.80, 0.83, 0.88)
		env_res.fog_density = 0.00036
		env_res.adjustment_contrast = 1.05
		env_res.adjustment_saturation = 1.12
		sun.light_color = Color(1.0, 0.97, 0.93)
		sun.light_energy = 1.25
		sun.rotation_degrees = Vector3(-44.0, -35.0, 0.0)
	elif lighting_idx == 1:
		# 1: Crisp Sunlight, saturated low-poly grade
		sky_res.sky_material = sky_mat
		sky_mat.sky_top_color = Color(0.20, 0.48, 0.88)
		sky_mat.sky_horizon_color = Color(0.72, 0.86, 0.96)
		sky_mat.ground_horizon_color = Color(0.62, 0.70, 0.74)
		sky_mat.ground_bottom_color = Color(0.36, 0.42, 0.40)
		sky_mat.sky_curve = 0.14
		env_res.ambient_light_sky_contribution = 0.85
		env_res.ambient_light_energy = 0.92
		env_res.tonemap_exposure = 0.96
		env_res.fog_light_color = Color(0.74, 0.84, 0.94)
		env_res.fog_density = 0.00026
		env_res.adjustment_contrast = 1.08
		env_res.adjustment_saturation = 1.22
		sun.light_color = Color(1.0, 0.98, 0.94)
		sun.light_energy = 2.30
		sun.rotation_degrees = Vector3(-46.0, -42.0, 0.0)
	elif lighting_idx == 2:
		# 2: v5.0.3 default — pink-violet sunset, deep-blue star band above,
		# warm lamps/windows against the cool sky, damp pink ground sheen.
		if dusk_sky_mat:
			sky_res.sky_material = dusk_sky_mat
			dusk_sky_mat.set_shader_parameter("horizon_color", Color(0.99, 0.46, 0.54))
			dusk_sky_mat.set_shader_parameter("mid_color", Color(0.47, 0.31, 0.64))
			dusk_sky_mat.set_shader_parameter("zenith_color", Color(0.035, 0.065, 0.24))
			dusk_sky_mat.set_shader_parameter("ground_color", Color(0.18, 0.13, 0.26))
			dusk_sky_mat.set_shader_parameter("cloud_lit_color", Color(1.0, 0.53, 0.58))
			dusk_sky_mat.set_shader_parameter("cloud_shadow_color", Color(0.32, 0.21, 0.50))
			dusk_sky_mat.set_shader_parameter("star_strength", 0.9)
			dusk_sky_mat.set_shader_parameter("cloud_amount", 0.62)
		env_res.ambient_light_sky_contribution = 0.88
		env_res.ambient_light_energy = 0.82
		env_res.tonemap_exposure = 1.04
		env_res.fog_light_color = Color(0.72, 0.48, 0.62)
		env_res.fog_density = 0.00042
		env_res.adjustment_contrast = 1.06
		env_res.adjustment_saturation = 1.28
		sun.light_color = Color(1.0, 0.62, 0.50)
		sun.light_energy = 1.55
		sun.rotation_degrees = Vector3(-13.0, -78.0, 0.0)
	else:
		# 3: Evening self-study night — deep blue star sky, pink remnant at
		# the horizon, windows and street lamps fully lit.
		if dusk_sky_mat:
			sky_res.sky_material = dusk_sky_mat
			dusk_sky_mat.set_shader_parameter("horizon_color", Color(0.55, 0.28, 0.48))
			dusk_sky_mat.set_shader_parameter("mid_color", Color(0.16, 0.14, 0.38))
			dusk_sky_mat.set_shader_parameter("zenith_color", Color(0.012, 0.025, 0.10))
			dusk_sky_mat.set_shader_parameter("ground_color", Color(0.05, 0.04, 0.10))
			dusk_sky_mat.set_shader_parameter("cloud_lit_color", Color(0.62, 0.34, 0.52))
			dusk_sky_mat.set_shader_parameter("cloud_shadow_color", Color(0.10, 0.08, 0.26))
			dusk_sky_mat.set_shader_parameter("star_strength", 1.5)
			dusk_sky_mat.set_shader_parameter("cloud_amount", 0.45)
		env_res.ambient_light_sky_contribution = 0.72
		env_res.ambient_light_energy = 0.34
		env_res.tonemap_exposure = 1.10
		env_res.fog_light_color = Color(0.16, 0.13, 0.30)
		env_res.fog_density = 0.00055
		env_res.adjustment_contrast = 1.10
		env_res.adjustment_saturation = 1.18
		sun.light_color = Color(0.55, 0.65, 0.95)
		sun.light_energy = 0.22
		sun.rotation_degrees = Vector3(-52.0, -30.0, 0.0)

	audio.set_environment_targets(1.0 if wet_rain else 0.0, 1.0 if is_night else (0.55 if is_dusk else 0.0))


func _apply_quality(idx: int) -> void:
	quality_idx = idx % 3
	var vp := get_viewport()
	if quality_idx == 0:
		# GTX 980M Steady 60+ FPS CS2 Default: half-res SSAO + baked Ray-AO + 2-split 2048 CSM + dynamic FSR 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.use_taa = true
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 165.0
		env_res.ssao_enabled = true
		env_res.ssil_enabled = false
		env_res.ssr_enabled = wet_rain
		env_res.volumetric_fog_enabled = false
		sun.shadow_enabled = true
	elif quality_idx == 1:
		# Ultra Photo / Cinematic (100% Native + 2x MSAA + 4096 4-split + SSIL + SSR + VolFog)
		vp.msaa_3d = Viewport.MSAA_2X
		vp.use_taa = true
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 300.0
		env_res.ssao_enabled = true
		env_res.ssil_enabled = true
		env_res.ssr_enabled = true
		env_res.volumetric_fog_enabled = true
		sun.shadow_enabled = true
	else:
		# Esports 120+ FPS
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.use_taa = false
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 100.0
		env_res.ssao_enabled = false
		env_res.ssil_enabled = false
		env_res.ssr_enabled = false
		env_res.volumetric_fog_enabled = false
		sun.shadow_enabled = true

	if perf:
		perf.set_quality_mode(quality_idx)


func _set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _teleport_to(idx: int) -> void:
	if idx < 0 or idx >= SPAWNS.size():
		return
	var s: Dictionary = SPAWNS[idx]
	hud.spawn_opt.select(idx)
	var p := _px_to_world(s["px"].x, s["px"].y)
	var lk := _px_to_world(s["look"].x, s["look"].y)
	var gy := _analytic_ground(p.x, p.z)
	if rig.app_mode == "fly":
		gy = maxf(gy + 24.0, 26.0)
	var nyaw := atan2(-(lk.x - p.x), -(lk.z - p.z))
	var npitch := -0.18 if rig.perspective == "3p" else float(s["pitch"])
	rig.reset_pose(Vector3(p.x, gy, p.z), nyaw, npitch)
	rig.on_ground = (rig.app_mode == "walk")
	if rig.app_mode == "aerial" or rig.app_mode == "photo":
		rig.exit_photo_mode(camera, world_env)
		rig.app_mode = "walk"
		aerial.set_wipe_visible(false)
		hud.aerial_label.visible = false
	companion_pos = rig.player_pos + Vector3(1.8, 0.0, 1.4)


func _handle_interact() -> void:
	if rig.app_mode != "walk" and rig.app_mode != "fly":
		return
	if vehicles.is_driving():
		var res := vehicles.enter_or_exit(rig.player_pos)
		if str(res.get("action", "")) == "exit":
			var ex: Vector3 = res["pos"]
			ex.y = _analytic_ground(ex.x, ex.z)
			rig.player_pos = ex
			hud.show_toast("已离开载具: " + str(res.get("name", "")))
		return
	if vehicles.find_nearest_vehicle(rig.player_pos, 3.8) >= 0:
		var res := vehicles.enter_or_exit(rig.player_pos)
		if str(res.get("action", "")) == "enter":
			rig.app_mode = "walk"
			radio.auto_tune_on_enter_vehicle()
			hud.show_toast("已驾乘: %s [WASD驾驶 | Shift氮气 | Space漂移 | Q鸣笛 | E下车]" % str(res.get("name", "")))
			return
	if rpg and rpg.is_near_tuck_shop(rig.player_pos):
		rpg.buy_tuck_snack()
		return
	interactions.trigger_interact(rig.player_pos, camera)


func _on_settings_changed(key: String, value: float) -> void:
	user_settings[key] = value
	GameSettings.save_value(key, value)
	if key == "ui_scale":
		touch_hud.apply_ui_scale(value)
	else:
		GameSettings.apply_volumes(
			float(user_settings["master_volume"]),
			float(user_settings["music_volume"]),
			float(user_settings["sfx_volume"]))


func _toggle_gta_menu() -> void:
	var op: bool = gta_menu.toggle_open()
	if op:
		_set_mouse_capture(false)
		gta_menu.update_stats_text(rpg, rig.player_pos, vehicles.get_radar_points())
	else:
		_set_mouse_capture(not is_mobile and not touch_hud.active_enabled)


func _handle_cheat(cid: String) -> void:
	if not rpg:
		return
	match cid:
		"hesoyam":
			rpg.health = 100.0
			rpg.stamina = 100.0
			rpg.add_cash(1000, true)
			hud.show_toast("作弊码生效 HESOYAM: 生命体能全满 + ¥1000!")
		"clear_wanted":
			rpg.clear_wanted()
		"inf_nitro":
			rpg.inf_nitro_cheat = not rpg.inf_nitro_cheat
			hud.show_toast("无限氮气耐力: " + ("开启" if rpg.inf_nitro_cheat else "关闭"))
		"super_jump":
			rpg.super_jump_cheat = not rpg.super_jump_cheat
			rig.jump_power = 11.4 if rpg.super_jump_cheat else 5.4
			hud.show_toast("超级跳跃模式: " + ("开启" if rpg.super_jump_cheat else "关闭"))
		"clock_flow":
			rpg.clock_flowing = not rpg.clock_flowing
			hud.show_toast("24小时昼夜流动: " + ("开启" if rpg.clock_flowing else "暂停"))


func _cycle_outfit() -> void:
	var idx := player_hero.cycle_variant()
	if rig.perspective == "1p" and not vehicles.is_driving():
		rig.perspective = "3p"
		if rig.target_pitch > -0.05:
			rig.target_pitch = -0.18
	if rpg:
		rpg.clear_wanted()
	hud.show_toast("角色换装 (%d/%d): %s" % [idx + 1, CharacterVisual.HERO_NAMES.size(), player_hero.get_variant_name()])


func _toggle_companion() -> void:
	companion_enabled = not companion_enabled
	companion_hero.visible = companion_enabled
	if companion_enabled:
		companion_pos = rig.player_pos + Vector3(1.8, 0.0, 1.4)
		companion_hero.cycle_variant()
	var msg: String = ("已召唤 (%s)" % companion_hero.get_variant_name()) if companion_enabled else "已解散"
	hud.show_toast("校园同伴: " + msg)


func _cycle_mission() -> void:
	missions.cycle_mission(interactions.baskets_scored, interactions.landmarks, rpg)


func _toggle_perspective() -> void:
	if rig.app_mode == "aerial" or rig.app_mode == "photo":
		rig.exit_photo_mode(camera, world_env)
		rig.app_mode = "walk"
	rig.perspective = "3p" if rig.perspective == "1p" else "1p"
	if rig.perspective == "3p" and rig.target_pitch > -0.05:
		rig.target_pitch = -0.18


func _toggle_aerial() -> void:
	if rig.app_mode == "aerial":
		rig.app_mode = "walk"
		camera.fov = 62.0
		aerial.playing = false
		aerial.set_wipe_visible(false)
		hud.aerial_label.visible = false
	elif not aerial.aerial_shots.is_empty():
		rig.app_mode = "aerial"
		aerial.playing = true
		aerial.frame_idx = 0
		hud.aerial_label.visible = true
		hud.aerial_label.text = aerial.apply_frame(camera)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured and rig.app_mode != "aerial":
		rig.apply_mouse_delta(event.relative)

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if rig.app_mode == "photo":
				rig.adjust_photo_focal(4.0, camera)
			elif rig.perspective == "3p":
				rig.tp_distance = clampf(rig.tp_distance - 0.45, 2.2, 9.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if rig.app_mode == "photo":
				rig.adjust_photo_focal(-4.0, camera)
			elif rig.perspective == "3p":
				rig.tp_distance = clampf(rig.tp_distance + 0.45, 2.2, 9.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not touch_hud.active_enabled and not mouse_captured and event.position.y > 64:
				_set_mouse_capture(true)
			elif mouse_captured and rig.app_mode == "walk" and not vehicles.is_driving():
				interactions.try_shoot_held_ball(camera)

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if gta_menu and gta_menu.menu_open:
					gta_menu.set_open(false)
				else:
					_set_mouse_capture(not mouse_captured)
			KEY_F1, KEY_I:
				_toggle_gta_menu()
			KEY_F5:
				radio.cycle_station()
			KEY_U:
				_cycle_outfit()
			KEY_N:
				_toggle_companion()
			KEY_J:
				_cycle_mission()
			KEY_Q:
				vehicles.trigger_horn()
			KEY_F4:
				var th := touch_hud.toggle_enabled()
				_set_mouse_capture(not th)
				hud.show_toast("虚拟触控手柄HUD: " + ("开启" if th else "关闭"))
			KEY_B:
				rig.cycle_feel()
				hud.show_toast("视角手感已切至: " + rig.get_feel_label())
			KEY_F3:
				var pvis := hud.toggle_perf_panel()
				hud.show_toast("GPU/CPU 实时负载面板: " + ("显示" if pvis else "隐藏"))
			KEY_BACKSPACE:
				interactions.reset_basketball()
				hud.show_toast("篮球已复位至南侧球场")
			KEY_P:
				if rig.app_mode == "photo":
					rig.exit_photo_mode(camera, world_env)
					hud.show_toast("已退出专业拍照模式")
				else:
					aerial.set_wipe_visible(false)
					hud.aerial_label.visible = false
					rig.enter_photo_mode(camera, world_env)
					hud.show_toast("拍照模式 [滚轮调焦距 | [/]景深 | Z/X倾角 | F12无UI截图]")
			KEY_R:
				wet_rain = not wet_rain
				rain_particles.emitting = wet_rain
				if quality_idx == 0:
					env_res.ssr_enabled = wet_rain
				audio.set_environment_targets(1.0 if wet_rain else 0.0, 1.0 if lighting_idx == 3 else 0.0)
				hud.show_toast("天气切换: " + ("细雨湿润积水反光" if wet_rain else "干爽晴阴地面"))
			KEY_K:
				autumn_season = not autumn_season
				hud.show_toast("校园季节: " + ("金秋银杏黄叶" if autumn_season else "盛夏苍翠绿冠"))
			KEY_E:
				_handle_interact()
			KEY_M:
				var m := audio.toggle_mute()
				hud.show_toast("校园声景: " + ("已静音" if m else "已开启"))
			KEY_C:
				_toggle_perspective()
			KEY_V:
				if rig.app_mode == "photo":
					rig.exit_photo_mode(camera, world_env)
				if rig.app_mode == "fly":
					rig.app_mode = "walk"
					rig.player_pos.y = _analytic_ground(rig.player_pos.x, rig.player_pos.z)
					rig.on_ground = true
				else:
					rig.app_mode = "fly"
					camera.fov = 62.0
					rig.player_pos.y = maxf(rig.player_pos.y + 14.0, 16.0)
					rig.on_ground = false
				aerial.set_wipe_visible(false)
				hud.aerial_label.visible = false
			KEY_F:
				_toggle_aerial()
			KEY_O:
				if rig.app_mode != "aerial" and not aerial.aerial_shots.is_empty():
					rig.app_mode = "aerial"
					hud.aerial_label.visible = true
					aerial.set_wipe_visible(true)
					hud.aerial_label.text = aerial.snap_to_wipe_keyframe(camera)
				else:
					var w := aerial.toggle_wipe()
					if w:
						hud.aerial_label.text = aerial.snap_to_wipe_keyframe(camera)
			KEY_COMMA:
				if aerial.wipe_enabled: aerial.adjust_wipe(-0.06)
			KEY_PERIOD:
				if aerial.wipe_enabled: aerial.adjust_wipe(0.06)
			KEY_T:
				_apply_lighting(lighting_idx + 1)
			KEY_G:
				_apply_quality(quality_idx + 1)
				hud.show_toast("画质档位已切换")
			KEY_TAB:
				rig.cycle_speed()
			KEY_H:
				hud.visible = not hud.visible
			KEY_F11:
				var mode := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(
					DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN
					else DisplayServer.WINDOW_MODE_FULLSCREEN
				)
			KEY_F12:
				_save_clean_screenshot()
			KEY_SPACE:
				if rig.app_mode == "aerial":
					aerial.playing = not aerial.playing
			KEY_BRACKETLEFT:
				if rig.app_mode == "photo":
					var d := rig.toggle_photo_dof(camera, world_env)
					hud.show_toast("拍照景深虚化: " + ("开启" if d else "关闭"))
				elif rig.app_mode == "aerial" and not aerial.aerial_shots.is_empty():
					aerial.shot_idx = (aerial.shot_idx - 1 + aerial.aerial_shots.size()) % aerial.aerial_shots.size()
					aerial.frame_idx = 0
					hud.aerial_label.text = aerial.apply_frame(camera)
			KEY_BRACKETRIGHT:
				if rig.app_mode == "photo":
					var d := rig.toggle_photo_dof(camera, world_env)
					hud.show_toast("拍照景深虚化: " + ("开启" if d else "关闭"))
				elif rig.app_mode == "aerial" and not aerial.aerial_shots.is_empty():
					aerial.shot_idx = (aerial.shot_idx + 1) % aerial.aerial_shots.size()
					aerial.frame_idx = 0
					hud.aerial_label.text = aerial.apply_frame(camera)
			KEY_LEFT:
				if rig.app_mode == "aerial":
					aerial.playing = false
					aerial.frame_idx = maxi(0, aerial.frame_idx - 1)
					hud.aerial_label.text = aerial.apply_frame(camera)
			KEY_RIGHT:
				if rig.app_mode == "aerial" and not aerial.aerial_shots.is_empty():
					aerial.playing = false
					var sh: Dictionary = aerial.aerial_shots[aerial.shot_idx]
					aerial.frame_idx = mini(sh["pose"].size() - 1, aerial.frame_idx + 1)
					hud.aerial_label.text = aerial.apply_frame(camera)


func _save_clean_screenshot() -> void:
	var was_vis := hud.visible
	hud.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_executable_path().get_base_dir().path_join("languang_v4_%d.png" % Time.get_ticks_msec())
	img.save_png(path)
	hud.visible = was_vis
	hud.show_toast("高清截图已保存: " + path.get_file())


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)

	# Smoothly update global shaders for wetness, evening self-study glow & autumn ginkgo
	wet_val = lerpf(wet_val, 1.0 if wet_rain else (0.55 if lighting_idx >= 2 else 0.0), minf(1.0, dt * 2.2))
	night_val = lerpf(night_val, 1.0 if lighting_idx == 3 else (0.68 if lighting_idx == 2 else 0.0), minf(1.0, dt * 3.0))
	autumn_val = lerpf(autumn_val, 1.0 if autumn_season else 0.0, minf(1.0, dt * 2.2))
	RenderingServer.global_shader_parameter_set("campus_wetness", wet_val)
	RenderingServer.global_shader_parameter_set("campus_night_glow", night_val)
	RenderingServer.global_shader_parameter_set("campus_autumn", autumn_val)
	RenderingServer.global_shader_parameter_set("campus_wind", 1.8 if wet_rain else 1.0)

	if rain_particles:
		rain_particles.global_position = Vector3(camera.global_position.x, camera.global_position.y + 11.0, camera.global_position.z)
	if leaf_particles:
		leaf_particles.global_position = Vector3(camera.global_position.x, camera.global_position.y + 7.0, camera.global_position.z)

	# Forward mobile touch drag look & joystick vector cleanly
	var touch_look := touch_hud.consume_look_delta()
	if touch_look.length_squared() > 0.0 and rig.app_mode != "aerial":
		rig.apply_mouse_delta(touch_look)
	rig.virtual_move = Vector2(touch_hud.joy_vec.x, -touch_hud.joy_vec.y)
	rig.virtual_sprint = touch_hud.joy_vec.length() > 0.85
	rig.virtual_jump = touch_hud.jump_held
	vehicles.virtual_steer = touch_hud.joy_vec.x
	vehicles.virtual_throttle = -touch_hud.joy_vec.y
	vehicles.virtual_drift = touch_hud.jump_held
	vehicles.virtual_nitro = touch_hud.nitro_held

	var actual_speed := 0.0
	if rig.app_mode == "aerial":
		hud.aerial_label.text = aerial.step_playback(dt, camera)
		player_hero.visible = false
	elif vehicles.is_driving():
		var vpos := vehicles.step_driving(dt, camera, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"), Callable(self, "_is_inside_campus"), rpg.stamina > 1.0 or rpg.inf_nitro_cheat)
		rig.player_pos = vpos
		actual_speed = float(vehicles.get_speed_kmh()) / 3.6
		player_hero.visible = false
	else:
		actual_speed = rig.step(dt, camera, Callable(self, "_analytic_ground"), Callable(self, "_resolve_horizontal"), Callable(self, "_camera_clearance"))
		player_hero.position = rig.player_pos
		var hide_self := (rig.app_mode == "photo") or (rig.perspective == "1p" and rig.app_mode == "walk")
		player_hero.update_pose(dt, actual_speed, rig.on_ground, rig.char_yaw, hide_self)

	vehicles.update_night_lights(night_val)
	_step_companion(dt)
	npcs.step_npcs(dt, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"))
	missions.step_missions(dt, rig.player_pos, interactions.baskets_scored, interactions.landmarks, rpg)
	if rpg:
		var is_spr: bool = (not vehicles.is_driving()) and actual_speed > 5.0
		rpg.step_rpg(dt, rig.player_pos, is_spr, vehicles.is_nitro_active, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"), Callable(self, "_is_inside_campus"))
		if rpg.clock_flowing:
			var want_l: int = 3 if (rpg.clock_hours >= 19.5 or rpg.clock_hours < 5.5) else (2 if rpg.clock_hours >= 17.2 else 1)
			if want_l != lighting_idx:
				_apply_lighting(want_l)
		if gta_menu and gta_menu.menu_open:
			gta_menu.update_stats_text(rpg, rig.player_pos, vehicles.get_radar_points())
		hud.update_gta_status(rpg, radio.get_station_name())

	interactions.step(dt, rig.player_pos, camera, Callable(self, "_analytic_ground"))
	audio.update_ambience(dt, 0.0 if vehicles.is_driving() else actual_speed)

	var near_v: int = -1 if vehicles.is_driving() else vehicles.find_nearest_vehicle(rig.player_pos, 3.8)
	var prompt := ""
	if rig.app_mode == "photo":
		prompt = "拍照模式 · %.0fmm · 景深:%s · [滚轮调焦 | [/]景深 | F12无UI出图 | P退出]" % [
			rig.photo_focal_mm, "开" if rig.photo_dof_enabled else "关"
		]
	elif vehicles.is_driving():
		prompt = "驾驶中: %s · %d KM/H · [WASD控制 | Shift氮气 | Space漂移 | F5电台 | E下车]" % [vehicles.get_active_vehicle_name(), vehicles.get_speed_kmh()]
	elif near_v >= 0:
		prompt = "[E] 驾驶 %s | [U] 换装 (%s)" % [str(vehicles.VEHICLE_SPECS[near_v]["name"]), player_hero.get_variant_name()]
	elif rpg and rpg.is_near_tuck_shop(rig.player_pos):
		prompt = "[E] 蓝光小卖部补充体力与生命 (-¥15)"
	elif rig.app_mode == "walk":
		prompt = interactions.get_prompt(rig.player_pos)
	if prompt.is_empty() and missions.mission_id > 0:
		prompt = missions.get_hud_summary(interactions.baskets_scored, interactions.get_discovered_count(), interactions.landmarks.size(), rpg)

	touch_hud.update_state(vehicles.is_driving(), vehicles.get_active_vehicle_name(), vehicles.get_speed_kmh(), near_v >= 0 or (rpg != null and rpg.is_near_tuck_shop(rig.player_pos)), interactions.holding_ball)

	var perf_dict: Dictionary = perf.update(dt) if perf else {}
	hud.update_hud(dt, _format_telemetry(), prompt, rig.player_pos, rig.yaw,
		interactions.landmarks, interactions.get_discovered_count(),
		rig.perspective == "1p" and rig.app_mode == "walk" and not vehicles.is_driving(), perf_dict,
		vehicles.get_radar_points(), missions.has_active_target, missions.active_target)


func _step_companion(dt: float) -> void:
	if not companion_enabled or rig.app_mode == "aerial":
		companion_hero.visible = false
		return
	companion_hero.visible = true
	var desired_off := Vector3(cos(rig.char_yaw) * 1.4, 0.0, -sin(rig.char_yaw) * 1.4) + Vector3(sin(rig.char_yaw) * 1.3, 0.0, cos(rig.char_yaw) * 1.3)
	var goal := rig.player_pos + desired_off
	var diff := Vector2(goal.x - companion_pos.x, goal.z - companion_pos.z)
	var dist := diff.length()
	var spd: float = 0.0
	if dist > 28.0:
		companion_pos = goal
		companion_pos.y = _analytic_ground(companion_pos.x, companion_pos.z)
	elif dist > 1.35:
		spd = clampf((dist - 1.0) * 3.4, 2.2, 8.8)
		var dir := diff / dist
		var nx := companion_pos.x + dir.x * spd * dt
		var nz := companion_pos.z + dir.y * spd * dt
		var gy := _analytic_ground(nx, nz)
		if not _is_blocked(nx, nz, gy + 0.5) and _is_inside_campus(nx, nz):
			companion_pos.x = nx
			companion_pos.z = nz
			companion_pos.y = lerpf(companion_pos.y, gy, minf(1.0, dt * 12.0))
		companion_yaw = lerp_angle(companion_yaw, atan2(-dir.x, -dir.y), minf(1.0, dt * 8.0))
	else:
		companion_yaw = lerp_angle(companion_yaw, rig.char_yaw, minf(1.0, dt * 4.0))
	companion_hero.position = companion_pos
	companion_hero.update_pose(dt, spd, true, companion_yaw, false)


func _analytic_ground(wx: float, wz: float) -> float:
	var p := _world_to_px(wx, wz)
	var px := p.x
	var pz := p.y
	# Walkable Lobby floor height & full portico doorway threshold (fixes Bug #1 1m step drop at pz 656.5..661!)
	if px >= 763.5 and px <= 799.5 and pz >= 637.5 and pz <= 661.5:
		return 1.16
	# Walkable Classroom 101 floor height = 0.085m
	if px >= 479.5 and px <= 512.5 and pz >= 759.5 and pz <= 790.0:
		return 0.085

	var h := 0.02
	if pz >= 1078 and pz <= 1134 and px >= 60 and px <= 1551:
		h = maxf(h, 0.12)
	if px >= 1478 and px <= 1634 and pz >= 982 and pz <= 1236:
		h = maxf(h, 0.155)
	if px >= 654 and px <= 915 and pz >= 659 and pz <= 1053:
		h = maxf(h, 0.10)
	if px >= 736 and px <= 827 and pz >= 655.0 and pz <= 685:
		for j in range(6):
			if px >= 743 - j and px <= 820 + j and pz >= 655.0 and pz <= 676 + (5 - j) * 1.5:
				h = maxf(h, 0.18 * float(j + 1))
	if px >= 445 and px <= 566 and pz >= 318 and pz <= 342:
		for j in range(5):
			if px >= 456 - j * 2 and px <= 555 + j * 2 and pz >= 319 and pz <= 339 - j * 3:
				h = maxf(h, 0.22 + float(j) * 0.17)
	if px >= 1194 and px <= 1515 and pz >= 141 and pz <= 758:
		h = maxf(h, 0.09)
	return h * uniform_scale


func _is_blocked(wx: float, wz: float, fy: float) -> bool:
	var p := _world_to_px(wx, wz)
	var px := p.x
	var pz := p.y

	# Exempt carved walkable Main Building Lobby & Classroom 101 interior + open doors
	if px >= 764.8 and px <= 798.2 and pz >= 638.8 and pz <= 655.0:
		# Inside lobby: allow (desk at 790.5..796.5, 642..644.5 still blocks)
		if px >= 790.2 and px <= 796.8 and pz >= 641.6 and pz <= 644.9:
			return true
		return false
	if interactions.lobby_door_open and px >= 777.5 and px <= 785.5 and pz >= 654.2 and pz <= 657.2:
		return false

	if px >= 481.0 and px <= 511.1 and pz >= 760.8 and pz <= 785.0:
		return false
	if interactions.classroom_door_open and px >= 503.4 and px <= 508.6 and pz >= 784.6 and pz <= 790.2:
		return false

	var r := 0.36
	for b in colliders:
		if fy > float(b["max_y"]) - 0.15:
			continue
		if wx + r > float(b["x0"]) and wx - r < float(b["x1"]) and wz + r > float(b["z0"]) and wz - r < float(b["z1"]):
			return true
	return false


func _is_inside_campus(wx: float, wz: float) -> bool:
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
		var nx := rig.player_pos.x + sx
		if not _is_blocked(nx, rig.player_pos.z, rig.player_pos.y) and _is_inside_campus(nx, rig.player_pos.z):
			rig.player_pos.x = nx
		var nz := rig.player_pos.z + sz
		if not _is_blocked(rig.player_pos.x, nz, rig.player_pos.y) and _is_inside_campus(rig.player_pos.x, nz):
			rig.player_pos.z = nz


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


func _format_telemetry() -> String:
	var mode_str := "航拍校验" if rig.app_mode == "aerial" else (
		"专业拍照" if rig.app_mode == "photo" else (
			("自由飞行" if rig.app_mode == "fly" else "步行") + "·" + ("3P" if rig.perspective == "3p" else "1P")
		)
	)
	var light_names := ["阴天柔光", "晴空阳光", "粉紫晚霞", "晚自习夜景"]
	var qual_names := ["稳60帧CS2", "极致100%", "竞技极速"]
	var gpu := RenderingServer.get_video_adapter_name()
	if gpu.length() > 22:
		gpu = gpu.substr(0, 22)
	return "%s | %s | %s | %s | %s | %s | %s | %d FPS" % [
		mode_str, rig.get_feel_label(), light_names[lighting_idx],
		"细雨" if wet_rain else "干爽", "秋叶" if autumn_season else "绿冠",
		qual_names[quality_idx], gpu, Engine.get_frames_per_second()
	]
