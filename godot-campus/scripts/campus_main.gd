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

var journal := preload("res://scripts/campus_journal.gd").new()
var exploration := preload("res://scripts/campus_exploration.gd").new()
var title_screen := preload("res://scripts/campus_title.gd").new()
var _capturing := false
var _session_started := false
var _drawer_was_open := false
var _photo_was_open := false
var _last_summary := ""
var layout_data: Dictionary = {}
var reg_data: Dictionary = {}
var trees_data: Array = []

var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673
var uniform_scale: float = 1.0694548813045577

var teaching := preload("res://scripts/teaching_wings.gd").new()
var commons := preload("res://scripts/campus_commons.gd").new()
var colliders: Array[Dictionary] = []
const WALL_GRID := 8.0
var wall_cells := {}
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
var leaf_litter := Node3D.new()
var autumn_tree_positions := PackedVector3Array()
var next_leaf_check := 0.0
var _wind_clock := 0.0
var _wind_sample := 0.0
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
var input_binder: InputBinder
var vice: ViceCitySystem
var layout_editor: UiLayoutEditor

var classroom_finish: Shader
var pbr_shader: Shader
var foliage_shader: Shader
var facade_pane_shader: Shader
var interior_tex: Texture2D
var detail_tex: Texture2D
var sky_panoramas: Dictionary = {}
var sky_textures: Dictionary = {}
var mat_cache: Dictionary = {}
var _classroom_fill_light: OmniLight3D
var _base_fog_density: float = 0.00056
var _base_ambient_color := Color(0.68, 0.76, 0.90)
var _base_ambient_energy: float = 0.58
var _base_ambient_sky_contrib: float = 0.36
var _indoor_mix: float = 0.0
var _prev_cam_pos := Vector3.ZERO

# Lighting & Weather state (v8.3: 6 Makoto Shinkai / Film-Grade presets, default 0 = Vivid Cobalt Sunny)
var lighting_idx: int = 0
var quality_idx: int = 0       # 0=Sweet-Spot High (60FPS), 1=Ultra Photo, 2=Fast Esports
var photo_filter_idx: int = 0  # 0=Shinkai Clear, 1=Cinema Dusk, 2=Warm Film, 3=Vice 80s, 4=B&W
var wet_rain: bool = false
const TOUR_STOPS := [1, 2, 0, 3]
const TOUR_TITLES := ["校门 · 蓝光中学", "林荫大道", "主楼广场", "西翼 · 101 教室"]
var tour_index := -1
var autumn_season: bool = false
var wet_val: float = 0.0
var night_val: float = 0.0
var dusk_val: float = 0.0
var autumn_val: float = 0.0
var mouse_captured: bool = false
var user_settings: Dictionary = {}  # v5.0.3: ui_scale + volumes, see game_settings.gd


func _ready() -> void:
	user_settings = GameSettings.load_all()
	GameSettings.apply_volumes(
		float(user_settings["master_volume"]),
		float(user_settings["music_volume"]),
		float(user_settings["sfx_volume"]))
	_load_json_data()
	commons.configure(self, _read_json("res://data/commons.json", {}))
	_build_colliders()
	teaching.metres = m_per_px
	teaching.configure(self, _read_json("res://data/teaching.json", {}))

	classroom_finish = load("res://shaders/classroom_finish.gdshader")
	pbr_shader = load("res://shaders/campus_pbr_wet.gdshader")
	foliage_shader = load("res://shaders/foliage_wind.gdshader")
	if ResourceLoader.exists("res://shaders/facade_pane_glass.gdshader"):
		facade_pane_shader = load("res://shaders/facade_pane_glass.gdshader")
	if ResourceLoader.exists("res://assets/interior_room_atlas.png"):
		interior_tex = load("res://assets/interior_room_atlas.png")
	if ResourceLoader.exists("res://assets/detail_noise.png"):
		detail_tex = load("res://assets/detail_noise.png")

	is_mobile = OS.has_feature("android") or OS.get_name() == "Android"
	_setup_environment()
	_load_campus_and_trees()
	_setup_night_lights_and_rain()
	_setup_dusk_streetscape()
	if is_mobile and leaf_particles:
		leaf_particles.emitting = false

	input_binder = InputBinder.new()
	add_child(input_binder)

	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.14
	camera.far = 3500.0
	camera.current = true
	add_child(camera)

	player_hero = CharacterVisual.new()
	player_hero.allow_local_portrait = true
	player_hero.setup_hero(CharacterVisual.DEFAULT_PLAYER_VARIANT, false)
	add_child(player_hero)

	companion_hero = CharacterVisual.new()
	companion_hero.setup_hero(2, true)
	add_child(companion_hero)

	rig = CameraRig.new()
	rig.motion_scale = float(user_settings.motion_scale)
	rig.binder_ref = input_binder
	rig.perspective = "3p"
	add_child(rig)

	audio = AudioManager.new()
	add_child(audio)
	audio.setup(origin_px, m_per_px)
	rig.step_triggered.connect(func(pos: Vector3, sp: bool, imp: float): audio.play_footstep(pos, sp, imp))

	interactions = CampusInteractions.new()
	add_child(interactions)
	interactions.setup(campus_root, SPAWNS, origin_px, m_per_px, uniform_scale, audio)
	if campus_root and campus_root.name != "CampusFallback":
		teaching.register_doors(campus_root, interactions)

	vehicles = VehicleSystem.new()
	add_child(vehicles)
	vehicles.setup_vehicles(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"), input_binder)
	vehicles.horn_honked.connect(func(_pos: Vector3) -> void:
		audio.play_sfx("bell", -1.0, 1.38)
		if rpg: rpg.add_heat(28.0, "广场鸣笛扰民")
	)
	vehicles.nitro_started.connect(func() -> void: audio.play_sfx("nitro_whoosh", -2.0, 1.0))
	vehicles.launch_boost_triggered.connect(func() -> void: hud.show_toast("LAUNCH CONTROL! 弹射起步成功!"))
	vehicles.time_attack_update.connect(func(msg: String) -> void: hud.show_toast(msg))
	vehicles.drift_points_earned.connect(func(pts: int, combo: int) -> void:
		missions.add_drift_score(pts)
		if rpg:
			rpg.driving_skill = minf(100.0, rpg.driving_skill + 0.15)
			if combo >= 3: rpg.add_cash(15, false)
	)
	vehicles.speeding_alert.connect(func(kmh: int) -> void:
		if rpg: rpg.add_heat(55.0, "校内飙车 %d KM/H" % kmh)
	)

	rpg = GtaRpgSystem.new()
	add_child(rpg)
	rpg.setup_rpg(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"), audio)
	rpg.status_toast.connect(func(txt: String) -> void: hud.show_toast(txt))

	vice = ViceCitySystem.new()
	add_child(vice)
	vice.setup_vice_city(Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"))
	vice.status_toast.connect(func(txt: String) -> void: hud.show_toast(txt))
	vice.lighting_override_requested.connect(func(li: int) -> void:
		_apply_lighting(li)
		if vice.vice_mode_enabled and radio.station_idx == 0:
			radio.set_station(5)
	)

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
			if not hud.walk_mode: vice.show_classic_banner("挑战完成", txt, Color("f7c469"), 3.0)
		if rew > 0 and rpg:
			rpg.respect += 15 if win else 0
			rpg.add_cash(rew, true)
		if win: journal.save(self)
	)

	aerial = AerialSync.new()
	add_child(aerial)
	aerial.setup(_load_aerial_shots(), uniform_scale)

	perf = PerfMonitor.new()
	add_child(perf)
	perf.set_fps_cap(1)

	hud = RadarHud.new()
	add_child(hud)
	hud.setup(SPAWNS, layout_data.get("blocks", {}), origin_px, m_per_px)
	hud.spawn_selected.connect(func(idx: int): _journal_action("travel",idx))
	hud.menu_requested.connect(Callable(self, "_toggle_gta_menu"))
	hud.quick_action_triggered.connect(Callable(self, "_handle_quick_action"))
	teaching.build_directory(self)
	interactions.discovery_updated.connect(func(_c: int, _t: int, msg: String) -> void:
		hud.show_toast(msg)
	)
	interactions.landmark_found.connect(func(_id: String) -> void:
		if rpg: rpg.add_cash(50, true)
		journal.save(self)
	)
	missions.walk_progress_changed.connect(func(): journal.save(self))

	gta_menu = GtaMenuOverlay.new()
	add_child(gta_menu)
	gta_menu.setup_menu(layout_data.get("blocks", {}), origin_px, m_per_px, input_binder, vice, perf)
	gta_menu.pedal_mode_enabled = input_binder.driving_pedal_mode
	gta_menu.close_requested.connect(_sync_controls)
	gta_menu.journal_action.connect(_journal_action)
	gta_menu.gps_waypoint_set.connect(func(wp: Vector3) -> void:
		_mark_destination(wp)
	)
	gta_menu.spawn_vehicle_requested.connect(func(idx: int) -> void:
		var vn: String = vehicles.spawn_vehicle_near(idx, rig.player_pos, rig.char_yaw, Callable(self, "_analytic_ground"))
		hud.show_toast("已为您召唤载具: " + vn)
	)
	gta_menu.repaint_vehicle_requested.connect(func(pi: int) -> void: vice.repaint_from_menu(pi, vehicles))
	gta_menu.select_hero_requested.connect(func(hidx: int) -> void:
		player_hero.set_variant(hidx)
		if rig.perspective == "1p" and not vehicles.is_driving():
			rig.perspective = "3p"
		rpg.clear_wanted()
		hud.show_toast("角色切换为: " + player_hero.get_variant_name())
	)
	gta_menu.toggle_companion_requested.connect(Callable(self, "_toggle_companion"))
	gta_menu.toggle_vice_mode_requested.connect(func() -> void: vice.set_vice_mode(not vice.vice_mode_enabled, true))
	gta_menu.toggle_quality_requested.connect(func(qi: int) -> void:
		_apply_quality(qi)
		hud.show_toast("画质档案已切换至档位 " + str(qi))
	)
	gta_menu.toggle_lighting_requested.connect(func(li: int) -> void:
		_apply_lighting(lighting_idx + 1 if li < 0 else li)
	)
	gta_menu.cheat_action_requested.connect(Callable(self, "_handle_cheat"))
	gta_menu.open_touch_editor_requested.connect(Callable(self, "_open_touch_layout_editor"))
	gta_menu.compat_mode_toggled.connect(func(on: bool) -> void:
		perf.compat_fast_mode = on
		_apply_quality(quality_idx)
		hud.show_toast("极速兼容降载模式: " + ("开启" if on else "关闭"))
	)
	gta_menu.fps_cap_changed.connect(func(cidx: int) -> void:
		perf.set_fps_cap(cidx)
		hud.show_toast("目标帧率上限已调整为 %d FPS" % Engine.max_fps)
	)
	gta_menu.pedal_mode_toggled.connect(func(on: bool) -> void:
		touch_hud.driving_pedal_mode = on
		input_binder.set_touch_layout(input_binder.touch_layout, on)
		hud.show_toast("Veloce 驾车双踏板模式: " + ("开启" if on else "关闭"))
	)

	touch_hud = MobileTouchHud.new()
	add_child(touch_hud)
	touch_hud.interact_pressed.connect(Callable(self, "_handle_interact"))
	touch_hud.horn_pressed.connect(func() -> void: vehicles.trigger_horn())
	touch_hud.perspective_pressed.connect(Callable(self, "_toggle_perspective"))
	touch_hud.vehicle_cam_pressed.connect(func() -> void:
		var cname: String = vehicles.cycle_cam_mode()
		hud.show_toast("车载机位: " + cname)
	)
	touch_hud.apply_ui_scale(float(user_settings["ui_scale"]))
	_apply_saved_touch_layout()
	gta_menu.set_settings_values(user_settings)
	gta_menu.settings_changed.connect(Callable(self, "_on_settings_changed"))

	layout_editor = UiLayoutEditor.new()
	add_child(layout_editor)
	layout_editor.setup_editor()
	layout_editor.editor_saved.connect(func(ld: Dictionary, ped: bool) -> void:
		input_binder.set_touch_layout(ld, ped)
		if gta_menu: gta_menu.pedal_mode_enabled = ped
		_apply_saved_touch_layout()
		hud.show_toast("自定义键位布局已保存并生效!")
	)
	layout_editor.editor_closed.connect(_sync_controls)

	_apply_lighting(4 if vice.vice_mode_enabled else 0)
	_apply_quality(2 if (is_mobile and (perf.soc_family == "dimensity" or perf.soc_family == "kirin")) else 0)
	_teleport_to(0)
	hud.set_walk_mode(true)
	hud.set_touch_ui(touch_hud.active_enabled)
	exploration.setup(self)
	journal.restore(self)
	add_child(title_screen)
	title_screen.play_requested.connect(_enter_campus)
	title_screen.settings_requested.connect(func(): _open_book(7))
	title_screen.route_requested.connect(func():
		_enter_campus()
		_journal_action("mission",8)
	)
	_show_title()


func _show_title() -> void:
	if gta_menu.menu_open: gta_menu.set_open(false)
	if hud.quick_open: hud.toggle_quick_drawer(0)
	if rig.app_mode == "photo": _leave_camera()
	if rig.app_mode == "aerial": _toggle_aerial()
	title_screen.refresh(interactions.get_discovered_count(),interactions.landmarks.size(),journal.has_save or _session_started,missions.mission_id == 8)
	camera.global_position = _px_to_world(851,917) + Vector3.UP * 6.4
	camera.look_at(_px_to_world(735,642) + Vector3.UP * 8.5)
	player_hero.hide()
	companion_hero.hide()
	missions.hide()
	_sync_controls()


func _enter_campus() -> void:
	_session_started = true
	title_screen.hide()
	missions.show()
	companion_hero.visible = companion_enabled
	rig.tp_initialized = false
	_sync_controls()


func _sync_controls() -> void:
	var blocked := title_screen.visible or gta_menu.menu_open or layout_editor.editor_open or teaching.panel.visible
	if title_screen.visible and not (gta_menu.menu_open or layout_editor.editor_open):
		title_screen.resume_button.grab_focus()
	hud.visible = not (title_screen.visible or gta_menu.menu_open) and not _capturing
	vice.banner_layer.visible = not blocked and not _capturing
	if blocked or hud.quick_open: rig.cancel_jump()
	touch_hud.set_modal(blocked or hud.quick_open)
	_set_mouse_capture(not (blocked or hud.quick_open or is_mobile or touch_hud.active_enabled or Input.is_key_pressed(KEY_ALT)))


func _summary() -> String:
	return missions.get_hud_summary(interactions.baskets_scored,interactions.get_discovered_count(),interactions.landmarks.size(),rpg)


func _refresh_book() -> void:
	gta_menu.set_journal({"from_title":title_screen.visible,"bounds":campus_poly,"walk_done":missions.walk_done,
		"exploration":exploration,
		"mission":missions.mission_id,"summary":_summary(),"gps":missions.custom_gps_active,
		"waypoint":missions.custom_gps_target,"discoveries":interactions.get_discovered_count(),
		"total":interactions.landmarks.size(),"places":interactions.landmarks,"save_status":journal.status,
		"hero":player_hero.variant_idx,"companion":companion_enabled,"quality":quality_idx,"lighting":lighting_idx})
	gta_menu.update_stats_text(rpg,rig.player_pos,vehicles.get_radar_points())


func _open_book(tab: int) -> void:
	if hud.quick_open: hud.toggle_quick_drawer(0)
	_refresh_book()
	gta_menu.current_tab = tab
	gta_menu.set_open(true)
	_refresh_book()
	_sync_controls()


func _save_session() -> bool:
	if not _session_started: return false
	var progress_ok := rpg.save_progress()
	var extras_ok := vice.save_v6_state()
	var ok := journal.save(self) and progress_ok and extras_ok
	if not ok: journal.status = "部分进度未能保存，请检查可用空间"
	return ok


func _notification(what: int) -> void:
	if not _session_started or not is_node_ready(): return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST]: _save_session()


func _mark_destination(pos: Vector3) -> void:
	if not pos.is_finite() or not _is_inside_campus(pos.x,pos.z):
		journal.status = "请在校内选择目的地"
		_refresh_book()
		return
	# Map taps on a solid wall snap to nearby pavement instead of an unreachable target.
	if _is_blocked(pos.x,pos.z,_analytic_ground(pos.x,pos.z)):
		var found := false
		for radius in range(1,21):
			for ray in 24:
				var point := pos + Vector3.RIGHT.rotated(Vector3.UP,ray*TAU/24.0)*radius
				if _safe_exit(point):
					pos = point
					found = true
					break
			if found: break
		if not found:
			journal.status = "附近没有可步行的路面，请换个位置"
			_refresh_book()
			return
	if missions.mission_id != 0: missions.select_mission(0,interactions.baskets_scored,interactions.landmarks,rpg)
	pos.y = _analytic_ground(pos.x,pos.z)
	missions.set_custom_gps(pos)
	missions.active_target = pos
	missions.has_active_target = true
	if _session_started: journal.save(self)
	_refresh_book()


func _journal_action(action: String, index: int) -> void:
	if action == "title":
		if _session_started and not _save_session():
			_refresh_book()
			return
		_show_title()
		return
	if title_screen.visible and action != "save": _enter_campus()
	match action:
		"explore":
			if not exploration.choose(self, index): return
		"mission":
			if index < 0 or index > 8: return
			if index > 0: missions.clear_marker()
			missions.select_mission(index,interactions.baskets_scored,interactions.landmarks,rpg)
			journal.save(self)
		"clear_gps":
			missions.clear_marker()
			journal.save(self)
			_refresh_book()
			return
		"navigate", "travel", "home":
			if action == "home": index = 0
			if index < 0 or index >= interactions.landmarks.size(): return
			var place: Dictionary = interactions.landmarks[index]
			if action == "navigate":
				_mark_destination(place.pos)
			elif vehicles.is_driving() or (action != "home" and not place.found):
				journal.status = "请先下车" if vehicles.is_driving() else "请先到这里走一走"
				_refresh_book()
				hud.show_toast(journal.status)
				return
			else:
				_teleport_to(index)
				journal.save(self)
		"save":
			if not _session_started: journal.status = "进入校园后可以保存"
			else: _save_session()
			_refresh_book()
			return
		_: return
	if gta_menu.menu_open: gta_menu.set_open(false)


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
	# Register every touched tile, including the walking capsule at tile seams.
	var rect: Dictionary = colliders.back()
	for x in range(floori((rect.x0-.36)/WALL_GRID),floori((rect.x1+.36)/WALL_GRID)+1):
		for z in range(floori((rect.z0-.36)/WALL_GRID),floori((rect.z1+.36)/WALL_GRID)+1):
			var cell := Vector2i(x,z)
			if not wall_cells.has(cell):
				wall_cells[cell] = []
			wall_cells[cell].append(rect)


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
		if String(blk.get("group", "")) in ["W", "E"]:
			continue # Classroom walls and lift cores come from the shared plan.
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
		if key == "A3":
			# The lobby door sits behind the canopy. No whole-building box in front of it.
			_add_px_collider(l,764.3,b,f,h)
			_add_px_collider(798.7,r,b,f,h)
			_add_px_collider(764.3,798.7,b,638.3,h)
			_add_px_collider(764.3,777.0,655.3,656.1,h)
			_add_px_collider(786.0,798.7,655.3,656.1,h)
			_add_px_collider(790.2,796.8,641.6,644.9,2.1)
			_add_px_collider(764.3,765.9,645,649.5,3.0)
			for col in [747,767,796,816]:
				_add_px_collider(col-1.15,col+1.15,664.05,666.35,4.6)
			continue
		if commons.cut_block(self,str(key),Rect2(l,b,r-l,f-b),h):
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
	for variant in ["day", "sunset", "night"]:
		var spath: String = "res://assets/sky_%s_2k.jpg" % variant
		if ResourceLoader.exists(spath):
			var tex: Texture2D = load(spath)
			if tex:
				sky_textures[variant] = tex
				var pm := PanoramaSkyMaterial.new()
				pm.panorama = tex
				sky_panoramas[variant] = pm
	if ResourceLoader.exists("res://shaders/dusk_sky.gdshader"):
		var sky_sh: Shader = load("res://shaders/dusk_sky.gdshader")
		if sky_sh:
			dusk_sky_mat = ShaderMaterial.new()
			dusk_sky_mat.shader = sky_sh
			sky.sky_material = dusk_sky_mat
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_white = 4.6
	env_res.ssao_enabled = not is_mobile and RenderingServer.get_rendering_device() != null
	env_res.ssao_radius = 1.05
	env_res.ssao_intensity = 1.65
	env_res.ssao_power = 1.45
	env_res.ssil_enabled = false
	env_res.ssil_radius = 5.0
	env_res.ssil_intensity = 0.75
	env_res.ssr_enabled = false
	env_res.ssr_max_steps = 40
	env_res.glow_enabled = not is_mobile
	env_res.glow_intensity = 0.50
	env_res.glow_bloom = 0.045
	env_res.glow_hdr_threshold = 1.18
	env_res.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env_res.volumetric_fog_enabled = false
	env_res.volumetric_fog_density = 0.0012
	env_res.volumetric_fog_length = 420.0
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_density = 0.00062
	env_res.fog_aerial_perspective = 0.68
	env_res.adjustment_enabled = true

	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if is_mobile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 165.0 if is_mobile else 230.0
	sun.directional_shadow_blend_splits = not is_mobile
	sun.shadow_bias = 0.024
	sun.shadow_normal_bias = 0.96
	sun.shadow_opacity = 0.92
	sun.shadow_blur = 1.38
	add_child(sun)


# Spatially interleave evergreen and deciduous trees on both sides of the avenue.
# Use this same decision for foliage colour, particles and ground litter.
func _deciduous(td: Array) -> bool:
	var x := roundi(float(td[0]) * 10.0)
	var z := roundi(float(td[1]) * 10.0)
	return posmod(x * 13 + z * 7, 17) < 11


func _register_furniture() -> void:
	# Use the bounds of each tabletop in the exported geometry. The combined
	# street-detail mesh also includes bikes and bottles, so its AABB is too broad.
	var street := campus_root.find_child("Campus_StreetDetails", true, false) as MeshInstance3D
	if not street or not street.mesh:
		return
	for surface in street.mesh.get_surface_count():
		var material := street.mesh.surface_get_material(surface)
		if material == null or material.resource_name not in ["Mat_StudyGranite", "Mat_StreetTableBlue"]:
			continue
		var data := street.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var boxes: Array[Rect2] = []
		for vertex in vertices:
			var pos := street.global_transform * vertex
			if pos.y < .74: continue
			# Group corners by tabletop dimensions in metres, independent of the
			# ordering chosen by Godot during mesh optimisation and LOD creation.
			var point := Vector2(pos.x, pos.z)
			var found := false
			for i in boxes.size():
				var expanded := boxes[i].expand(point)
				if expanded.size.x <= 1.56 and expanded.size.y <= 2.77:
					boxes[i] = expanded
					found = true
					break
			if not found:
				boxes.append(Rect2(point, Vector2.ZERO))
		for rect: Rect2 in boxes:
			var start := _world_to_px(rect.position.x, rect.position.y)
			var end := _world_to_px(rect.end.x, rect.end.y)
			_add_px_collider(start.x, end.x, start.y, end.y, .90 / uniform_scale)


func _register_trackside() -> void:
	var plan: Dictionary = _read_json("res://data/trackside.json", {})
	var fence_runs: Array = plan.get("fence_runs", [])
	var post := 0.035 / m_per_px
	for i in range(fence_runs.size()):
		if not campus_root.find_child("Arch_T_Fence_%d" % i, true, false):
			continue
		var run: Array = fence_runs[i]
		_add_px_collider(minf(run[0], run[2]) - post, maxf(run[0], run[2]) + post,
				minf(run[1], run[3]) - post, maxf(run[1], run[3]) + post,
				(float(plan.height_m) + 0.02) / uniform_scale)
	if campus_root.find_child("Arch_T_Flags", true, false):
		var base: Array = plan.flag_base
		_add_px_collider(base[0], base[1], base[2], base[3], 0.55 / uniform_scale)
		for x in plan.poles:
			var z := (float(base[2]) + float(base[3])) * 0.5
			_add_px_collider(x - 0.25, x + 0.25, z - 0.25, z + 0.25, 12.0 / uniform_scale)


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
			_register_furniture()
			_upgrade_materials(campus_root, false)
			_force_campus_visibility(campus_root)
			campus_ok = _count_mesh_instances(campus_root) > 0
			if campus_ok:
				_register_trackside()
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

	# Horizon natural apron
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600.0, 3600.0)
	apron.mesh = pm
	apron.position = Vector3(0.0, -0.32, 0.0)
	if not is_mobile and pbr_shader:
		var sm := ShaderMaterial.new()
		sm.shader = pbr_shader
		sm.set_shader_parameter("has_albedo", false)
		sm.set_shader_parameter("has_detail", detail_tex != null)
		if detail_tex: sm.set_shader_parameter("detail_tex", detail_tex)
		sm.set_shader_parameter("tint_color", Color(0.24, 0.30, 0.24))
		sm.set_shader_parameter("rough_val", 0.90)
		sm.set_shader_parameter("wet_susceptibility", 0.75)
		apron.material_override = sm
	else:
		var am := StandardMaterial3D.new()
		am.albedo_color = Color(0.24, 0.30, 0.24)
		am.roughness = 0.92
		apron.material_override = am
	add_child(apron)

	# Keep full crowns at distance; tiny shoots have their own visibility range.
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
	var broad: Dictionary = {}
	for i in range(trees_data.size()):
		var td: Array = trees_data[i]
		var cx := floori((float(td[0]) + 280.0) / 70.0)
		var cz := floori((float(td[1]) + 220.0) / 55.0)
		var fine_key := cx * 32 + cz
		var coarse_key := clampi(cx >> 1, 0, 3) * 4 + clampi(cz >> 1, 0, 3)
		if not buckets.has(fine_key):
			buckets[fine_key] = []
		if not broad.has(coarse_key):
			broad[coarse_key] = []
		var item := [i, td]
		buckets[fine_key].append(item)
		broad[coarse_key].append(item)

	var palette := [
		Color(0.87, 0.96, 0.81), Color(0.73, 0.85, 0.76),
		Color(1.0, 0.95, 0.72), Color(0.84, 0.89, 0.76),
	]
	for part_index in range(tree_parts.size()):
		var part_mesh: Mesh = tree_parts[part_index]
		var is_leaf := false
		var is_twig := false
		for surface in range(part_mesh.get_surface_count()):
			var material := part_mesh.surface_get_material(surface) as ShaderMaterial
			if material and material.resource_name == "Tree_Branches":
				is_twig = true
			if material and bool(material.get_shader_parameter("is_foliage")):
				is_leaf = true
		var cells := buckets if is_twig else broad
		var source_bounds := part_mesh.get_aabb()
		for key in cells:
			var entries: Array = cells[key]
			var b_count := entries.size()
			var bounds := AABB()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = part_mesh
			mm.instance_count = b_count
			for j in range(b_count):
				var idx: int = entries[j][0]
				var td: Array = entries[j][1]
				var avenue := absf(absf(float(td[1]) - 144.7) - 11.55) < 0.2
				var width := float(td[3]) * (2.16 if avenue else 1.72)
				var height := (float(td[2]) + float(td[3]) * 0.82) * (1.40 if avenue else 1.06)
				var aspect := 0.88 + 0.22 * absf(sin(float(td[0]) * 1.17 + float(td[1]) * 2.31))
				# Use the same shear for trunk, twigs and canopy, anchored at the root.
				var b := Basis(Vector3.UP, fmod(float(idx) * 2.39996, TAU))
				var lean := 0.016 if avenue else 0.038
				b.y += Vector3(sin(float(idx)*2.34),0.0,cos(float(idx)*1.52))*lean
				b = b * Basis.from_scale(Vector3(width * aspect, height, width))
				var placement := Transform3D(b, Vector3(float(td[0]), -0.05, float(td[1])))
				var instance_bounds := placement * source_bounds
				bounds = instance_bounds if j == 0 else bounds.merge(instance_bounds)
				mm.set_instance_transform(j, placement)
				mm.set_instance_color(j, palette[idx % palette.size()] if is_leaf else Color.WHITE)
				# A deterministic visual mix, not a claim of botanical identification.
				mm.set_instance_custom_data(j, Color(1.0 if _deciduous(td) else 0.0, float((idx * 17) % 31) / 31.0, 0, 1))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "R2Trees_%s_%d" % [str(key), part_index]
			mmi.multimesh = mm
			mmi.custom_aabb = bounds.grow(.30) # Include wind displacement.
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mmi.visibility_range_end = 180.0 if is_mobile else 275.0
			mmi.visibility_range_end_margin = 6.0
			if is_twig:
				# Half a grid diagonal is 44.5 m; even an edge tree retains close detail.
				mmi.visibility_range_end = 83.0 if is_mobile else 118.0
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	for i in range(trees_data.size()):
		if _deciduous(trees_data[i]):
			var td: Array = trees_data[i]
			var avenue := absf(absf(float(td[1]) - 144.7) - 11.55) < 0.2
			var height := (float(td[2]) + float(td[3])*0.82)*(1.40 if avenue else 1.06)
			autumn_tree_positions.append(Vector3(float(td[0]),height*0.76,float(td[1])))
	_setup_leaf_litter(buckets)
	print("[Campus] R2 tree instances: ", trees_data.size(), "; mesh parts: ", tree_parts.size())


func _fallen_leaf_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(0, 0, -0.5), Vector3(-0.26, 0, -0.16),
		Vector3(-0.22, 0, 0.25), Vector3(0, 0, 0.5),
		Vector3(0.22, 0, 0.25), Vector3(0.26, 0, -0.16), Vector3(0, 0.07, 0),
	])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 6, 1, 2, 6, 2, 3, 6, 3, 4, 6, 4, 5, 6, 5, 0, 6])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	return mesh


func _setup_leaf_litter(buckets: Dictionary) -> void:
	leaf_litter.name = "R2AutumnLitter"
	leaf_litter.visible = false
	add_child(leaf_litter)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42073
	var mesh := _fallen_leaf_mesh()
	var colors := [Color("82713c"), Color("ad913f"), Color("754f32"), Color("9f6740"), Color("77744b")]
	for key in buckets.keys():
		var positions: Array[Vector3] = []
		for entry in buckets[key]:
			var td: Array = entry[1]
			if not _deciduous(td):
				continue
			var x := float(td[0])
			var z := float(td[1])
			for _leaf in range(12 if is_mobile else 24):
				var px := x + rng.randfn(0, 1.9)
				var pz := z + rng.randfn(0, 1.8)
				var ground := -1.0
				# Original R2 mesh top faces, not the broader movement-height approximation.
				if x >= -228 and x <= 214 and absf(z - 133.15) < 0.2:
					pz = rng.randf_range(135.8, 138.4)
					ground = 0.0995
				elif x >= -228 and x <= 214 and absf(z - 156.25) < 0.2:
					pz = rng.randf_range(150.8, 153.5)
					ground = 0.0995
				elif absf(x + 45.4) < 0.2 and z > 14 and z < 125:
					px = rng.randf_range(-40.7, -39.6)
					ground = 0.10695
				elif absf(x - 47.64) < 0.2 and z > 14 and z < 125:
					px = rng.randf_range(41.5, 42.5)
					ground = 0.10695
				elif absf(x + 54.38) < 0.2 and z > -180 and z < 126:
					px = rng.randf_range(-55.6, -54.5)
					ground = 0.0657
				if ground >= 0:
					positions.append(Vector3(px, ground + rng.randf_range(0.004, 0.009), pz))
		if positions.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = positions.size()
		for i in range(positions.size()):
			var length := rng.randf_range(0.09, 0.18)
			var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(length, length, length))
			mm.set_instance_transform(i, Transform3D(basis, positions[i]))
			mm.set_instance_color(i, colors[i % colors.size()])
		var instance := MultiMeshInstance3D.new()
		instance.name = "R2Litter_%s" % str(key)
		instance.multimesh = mm
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = 32.0 if is_mobile else 58.0
		leaf_litter.add_child(instance)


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
		if mi.name.begins_with("Arch"):
			mi.extra_cull_margin = 0.6
			mi.lod_bias = 1.0
			var mid_detail := mi.name.begins_with("ArchMid_")
			var near_detail := mi.name.begins_with("ArchNear_")
			var interior := mi.name.begins_with("ArchRoom_")
			if mid_detail or near_detail or interior:
				# Visibility uses the AABB centre. Never cull a long row at its near end.
				var reach := (17.0 if is_mobile else 27.0) if near_detail else (46.0 if is_mobile else 76.0)
				mi.visibility_range_end = reach + mi.get_aabb().size.length()*.5
				mi.visibility_range_end_margin = 5.0
				if is_mobile or near_detail:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return
		if mi.name.begins_with("Classroom_"):
			mi.extra_cull_margin = 0.5
			mi.visibility_range_end = 22.0 if is_mobile else 37.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return
		if mi.name.begins_with("TeachingShell_") or mi.name.begins_with("TeachingDoor_") or mi.name.begins_with("TeachingWing_"):
			mi.extra_cull_margin = 0.5
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			return
		if mi.name.begins_with("District_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return
		if mi.name.begins_with("Campus_Garden"):
			mi.extra_cull_margin = 1.0
			mi.visibility_range_end = 95.0 if is_mobile else 195.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			return
		mi.extra_cull_margin = 1200.0 if is_mobile else 3.0
		mi.lod_bias = 8.0 if is_mobile else 1.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if is_mobile and mi.mesh != null:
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

			if nm.contains("Mat_TeachingNumber"):
				bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				bm.vertex_color_use_as_albedo = false
				mat_cache[cache_key] = bm
				continue
			if nm.contains("Mat_TrackWire"):
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.36
				bm.texture_repeat = true
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[cache_key] = bm
				continue
			if nm.contains("Mat_Botanical"):
				bm.vertex_color_use_as_albedo = true
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.39
				bm.roughness = 0.78
				bm.backlight_enabled = true
				bm.backlight = Color(0.42, 0.58, 0.18)
				mat_cache[cache_key] = bm
				continue
			var is_android := OS.has_feature("android") or OS.get_name() == "Android"
			if nm.contains("Mat_Mountain"):
				bm.vertex_color_use_as_albedo = true
				bm.texture_repeat = true
				bm.roughness = 0.88
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[cache_key] = bm
				continue
			if nm.contains("Mat_Residential"):
				if not is_android and pbr_shader:
					var rm := ShaderMaterial.new()
					rm.shader = pbr_shader
					rm.set_shader_parameter("is_residential", true)
					rm.set_shader_parameter("is_architecture", false)
					rm.set_shader_parameter("is_glass", false)
					rm.set_shader_parameter("is_grass", false)
					rm.set_shader_parameter("is_pitch", false)
					rm.set_shader_parameter("has_rooms", false)
					rm.set_shader_parameter("is_lamp_bulb", false)
					rm.set_shader_parameter("has_albedo", bm.albedo_texture != null)
					if bm.albedo_texture:
						rm.set_shader_parameter("albedo_tex", bm.albedo_texture)
					rm.set_shader_parameter("has_detail", detail_tex != null)
					if detail_tex:
						rm.set_shader_parameter("detail_tex", detail_tex)
					rm.set_shader_parameter("tint_color", bm.albedo_color)
					rm.set_shader_parameter("rough_val", 0.84)
					rm.set_shader_parameter("metal_val", 0.0)
					rm.set_shader_parameter("wet_susceptibility", 0.05)
					rm.set_shader_parameter("detail_strength", 0.16)
					mat_cache[cache_key] = rm
					mesh.surface_set_material(s, rm)
				else:
					bm.vertex_color_use_as_albedo = true
					bm.texture_repeat = true
					bm.roughness = 0.88
					mat_cache[cache_key] = bm
				continue
			if is_tree and foliage_shader:
				var fm := ShaderMaterial.new()
				fm.shader = foliage_shader
				fm.resource_name = bm.resource_name
				fm.set_shader_parameter("is_foliage", nm.contains("Leaves"))
				fm.set_shader_parameter("alpha_cutout", nm.contains("Leaves"))
				fm.set_shader_parameter("is_wood", nm.contains("Bark") or nm.contains("Whitewash"))
				if detail_tex:
					fm.set_shader_parameter("grain_tex", detail_tex)
				fm.set_shader_parameter("has_albedo", bm.albedo_texture != null)
				if bm.albedo_texture: fm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				fm.set_shader_parameter("albedo_tint", bm.albedo_color)
				fm.set_shader_parameter("sway_amp", 0.032 if nm.contains("Leaves") else 0.03)
				mat_cache[cache_key] = fm
				mesh.surface_set_material(s, fm)
				continue

			if bm.resource_name.begins_with("Mat_FacadePane"):
				if not is_android and facade_pane_shader:
					var fp := ShaderMaterial.new()
					fp.shader = facade_pane_shader
					fp.resource_name = "Mat_FacadePane"
					fp.set_shader_parameter("tint_color", Color(0.32, 0.47, 0.58, 1.0))
					fp.set_shader_parameter("base_alpha", 0.46)
					fp.set_shader_parameter("rough_val", 0.08)
					mat_cache[cache_key] = fp
					mesh.surface_set_material(s, fp)
				else:
					bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					bm.albedo_color = Color(0.32, 0.47, 0.58, 0.46)
					bm.cull_mode = BaseMaterial3D.CULL_BACK
					mat_cache[cache_key] = bm
				continue

			if bm.resource_name.begins_with("Mat_CyclesBaked_Classroom101") and bm.albedo_texture and detail_tex and not is_mobile:
				var surface := ShaderMaterial.new()
				surface.shader = classroom_finish
				surface.set_shader_parameter("irradiance", bm.albedo_texture)
				surface.set_shader_parameter("grain", detail_tex)
				surface.set_shader_parameter("plan_origin", origin_px)
				surface.set_shader_parameter("metres", m_per_px)
				mat_cache[cache_key] = surface
				mesh.surface_set_material(s, surface)
				continue

			if bm.resource_name.begins_with("Mat_CyclesBaked_"):
				# Cycles has already shaded the walls and desks. Multiplying
				# the per-vertex architectural AO again darkens the room.
				bm.vertex_color_use_as_albedo = false
				bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				bm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mat_cache[cache_key] = bm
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

			if (bm.resource_name.begins_with("Mat_Classroom_") or bm.resource_name.begins_with("Mat_Classroom_Bag_")) and not bm.albedo_texture:
				bm.vertex_color_use_as_albedo = true
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				bm.metallic_specular = 0.14
				bm.metallic = minf(bm.metallic, 0.12)
				bm.roughness = clampf(maxf(bm.roughness, 0.72), 0.72, 0.90)
				bm.albedo_color = bm.albedo_color * Color(1.03, 1.00, 0.95)
				if bm.resource_name.contains("Laminate") or bm.resource_name.contains("Enamel"):
					bm.roughness = 0.74
					bm.metallic_specular = 0.14
				mat_cache[cache_key] = bm
				continue

			if nm.contains("Classroom_") and bm.albedo_texture:
				# The wall posters and boards lie outside the baked room mesh.
				bm.vertex_color_use_as_albedo = false
				bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[cache_key] = bm
				continue

			if nm.contains("Sign_") or nm.contains("Banner_") or nm.contains("Board_") or nm.contains("Mural_") or nm.contains("Classroom_") or nm.contains("Lobby_Ethos") or nm.contains("Door_") or nm.contains("Vending_Front_") or nm.contains("Bulletin_Face_"):
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[cache_key] = bm
				continue

			if OS.has_feature("android") or OS.get_name() == "Android":
				# v5.0.1 Android protection: NEVER swap campus BaseMaterial3D for custom shader!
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
					sm.set_shader_parameter("normal_strength", clampf(bm.normal_scale * 0.55, 0.15, 0.85))
				sm.set_shader_parameter("has_rough", bm.roughness_texture != null)
				if bm.roughness_texture: sm.set_shader_parameter("rough_tex", bm.roughness_texture)
				sm.set_shader_parameter("has_detail", detail_tex != null)
				if detail_tex: sm.set_shader_parameter("detail_tex", detail_tex)
				sm.set_shader_parameter("tint_color", bm.albedo_color)
				sm.set_shader_parameter("rough_val", bm.roughness)
				sm.set_shader_parameter("metal_val", bm.metallic)
				var low_nm := nm.to_lower()
				var wet_s: float = 0.90 if (low_nm.contains("road") or low_nm.contains("pave") or low_nm.contains("terrace") or low_nm.contains("court")) else 0.12
				sm.set_shader_parameter("wet_susceptibility", wet_s)
				sm.set_shader_parameter("detail_strength", 0.26 if wet_s > 0.5 else 0.18)
				if bm.emission_enabled:
					sm.set_shader_parameter("base_emission", bm.emission_energy_multiplier)
					sm.set_shader_parameter("emission_color", Vector3(bm.emission.r, bm.emission.g, bm.emission.b))
				var is_side_wing_glass := bm.resource_name.begins_with("Mat_InsetGlass")
				var is_glass_mat := (low_nm.contains("glass") or bm.resource_name == "blue" or is_side_wing_glass) and not bm.resource_name.contains("Backboard")
				var is_grass_mat := bm.resource_name in ["pitch", "stripe", "lawn", "green", "fern"]
				var is_lamp_mat := nm.contains("LampBulb") or nm.contains("InteriorLight")
				var is_track_mat := bm.resource_name in ["court", "red", "rubber", "track"]
				var is_paving_mat := low_nm.contains("road") or low_nm.contains("pave") or low_nm.contains("terrace") or low_nm.contains("court") or low_nm.contains("track") or low_nm.contains("soil")
				var is_arch_mat := not is_glass_mat and not is_grass_mat and not is_lamp_mat and not is_track_mat and not is_paving_mat and not bm.resource_name.contains("Backboard")
				sm.set_shader_parameter("is_residential", false)
				sm.set_shader_parameter("is_architecture", is_arch_mat)
				sm.set_shader_parameter("is_glass", is_glass_mat)
				sm.set_shader_parameter("is_side_wing_glass", is_side_wing_glass)
				sm.set_shader_parameter("is_grass", is_grass_mat)
				sm.set_shader_parameter("is_pitch", bm.resource_name in ["pitch", "stripe"])
				sm.set_shader_parameter("is_track", bm.resource_name == "track")
				if is_track_mat:
					sm.set_shader_parameter("tint_color", bm.albedo_color * Color(0.86, 0.86, 0.86))
				elif is_grass_mat:
					sm.set_shader_parameter("tint_color", bm.albedo_color * Color(0.96, 1.04, 0.90))
				if is_glass_mat and interior_tex:
					sm.set_shader_parameter("room_atlas", interior_tex)
					sm.set_shader_parameter("has_rooms", true)
				sm.set_shader_parameter("is_lamp_bulb", is_lamp_mat)
				mat_cache[cache_key] = sm
				mesh.surface_set_material(s, sm)
	for child in node.get_children():
		_upgrade_materials(child, is_tree)


## v8.3: High-saturation Makoto Shinkai BaseMaterial3D tuning for Android Mobile (preserves v5.0.1 visibility!).
func _stylize_flat_material(bm: BaseMaterial3D, nm: String) -> void:
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.vertex_color_use_as_albedo = true
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and bm.albedo_color.a >= 0.99:
		bm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var low := nm.to_lower()
	if low.contains("road") or low.contains("soil"):
		bm.roughness = 0.86
		bm.metallic = 0.0
	elif low.contains("pave") or low.contains("terrace") or low.contains("slab"):
		bm.roughness = 0.80
		bm.metallic = 0.0
	elif bm.resource_name in ["pitch", "stripe", "lawn", "green", "fern"]:
		bm.albedo_color = bm.albedo_color * Color(0.94, 1.08, 0.88)
		bm.roughness = 0.84
	elif low.contains("glass") or bm.resource_name == "blue" or bm.resource_name.begins_with("Mat_MainFacadeGlass"):
		bm.roughness = 0.12
		bm.metallic = 0.48
		if bm.resource_name.begins_with("Mat_InsetGlass"):
			bm.albedo_color = Color(.48,.58,.66)
		bm.clearcoat_enabled = true
		bm.clearcoat = 1.0
		bm.clearcoat_roughness = 0.04
	if detail_tex and not (low.contains("glass") or low.contains("lampbulb") or bm.resource_name == "blue"):
		bm.detail_enabled = true
		bm.detail_albedo = detail_tex
		bm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		bm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	if low.contains("glass") or low.contains("lampbulb") or low.contains("interiorlight") or low.contains("lantern"):
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.82, 0.56) if not low.contains("lantern") else Color(1.0, 0.30, 0.18)
		bm.emission_energy_multiplier = 0.08
		glow_mats.append(bm)
		glow_base.append(2.6 if low.contains("lampbulb") else 1.2)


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

	_classroom_fill_light = OmniLight3D.new()
	var c101 := _px_to_world(496.0, 774.5)
	_classroom_fill_light.position = Vector3(c101.x, 3.15, c101.z)
	_classroom_fill_light.omni_range = 12.0
	_classroom_fill_light.omni_attenuation = 1.4
	_classroom_fill_light.light_energy = 1.20
	_classroom_fill_light.light_color = Color(1.0, 0.97, 0.92)
	_classroom_fill_light.shadow_enabled = false
	_classroom_fill_light.visible = true
	add_child(_classroom_fill_light)

	# Lightweight Rain GPUParticles3D centered around camera
	rain_particles = GPUParticles3D.new()
	rain_particles.amount = 620 if is_mobile else 1400
	rain_particles.visibility_aabb = AABB(Vector3(-30,-30,-30),Vector3(60,40,60))
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.5
	rain_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 4.0, 26.0)
	pm.direction = Vector3(0.06, -1.0, 0.03)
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

	# v5.0.3: emit a few leaves from the closest deciduous crown, in world coordinates.
	leaf_particles = GPUParticles3D.new()
	leaf_particles.amount = 32
	leaf_particles.local_coords = false
	leaf_particles.visibility_aabb = AABB(Vector3(-12,-14,-12),Vector3(24,18,24))
	leaf_particles.lifetime = 7.0
	leaf_particles.preprocess = 7.0
	leaf_particles.emitting = false
	var lpm := ParticleProcessMaterial.new()
	lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lpm.emission_box_extents = Vector3(1.25, 0.45, 1.25)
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
	leaf.size = Vector2(0.094, 0.066)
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
		sm.radial_segments = 20
		sm.rings = 12
		bulb.mesh = sm
		bulb.material_override = lamp_mat
		bulb.position = Vector3(lb.x, 6.6, lb.z + 1.7)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bulb)
		_add_lamp_glow(bulb.position, 4.2)
	add_child(_merged_mesh(lverts, lnorms, dark))


func _configure_sky_shader(variant: String, zenith: Color, mid: Color, horizon: Color, ground: Color,
		cloud_lit: Color, cloud_shadow: Color, sun_glow: Color, sun_dir: Vector3,
		pano_mix: float, pano_sat: float, pano_con: float, pano_exp: float,
		halo_str: float, disc_str: float, cloud_amt: float, cloud_tint: float, star_str: float) -> void:
	if dusk_sky_mat == null:
		sky_res.sky_material = sky_panoramas.get(variant, sky_mat)
		return
	sky_res.sky_material = dusk_sky_mat
	var tex: Texture2D = sky_textures.get(variant, null)
	dusk_sky_mat.set_shader_parameter("has_panorama", tex != null and pano_mix > 0.01)
	if tex != null:
		dusk_sky_mat.set_shader_parameter("panorama_tex", tex)
	dusk_sky_mat.set_shader_parameter("panorama_mix", pano_mix)
	dusk_sky_mat.set_shader_parameter("panorama_sat", pano_sat)
	dusk_sky_mat.set_shader_parameter("panorama_contrast", pano_con)
	dusk_sky_mat.set_shader_parameter("panorama_exposure", pano_exp)
	dusk_sky_mat.set_shader_parameter("zenith_color", zenith)
	dusk_sky_mat.set_shader_parameter("mid_color", mid)
	dusk_sky_mat.set_shader_parameter("horizon_color", horizon)
	dusk_sky_mat.set_shader_parameter("ground_color", ground)
	dusk_sky_mat.set_shader_parameter("cloud_lit_color", cloud_lit)
	dusk_sky_mat.set_shader_parameter("cloud_shadow_color", cloud_shadow)
	dusk_sky_mat.set_shader_parameter("sun_glow_color", sun_glow)
	dusk_sky_mat.set_shader_parameter("sun_direction", sun_dir)
	dusk_sky_mat.set_shader_parameter("sun_halo_strength", halo_str)
	dusk_sky_mat.set_shader_parameter("sun_disc_strength", disc_str)
	dusk_sky_mat.set_shader_parameter("cloud_amount", cloud_amt)
	dusk_sky_mat.set_shader_parameter("cloud_tint_mix", cloud_tint)
	dusk_sky_mat.set_shader_parameter("star_strength", star_str)


func _apply_lighting(idx: int) -> void:
	lighting_idx = posmod(idx, 6)
	var is_dusk: bool = (lighting_idx == 2 or lighting_idx == 4)
	var is_night: bool = (lighting_idx == 3 or lighting_idx == 5)
	var is_vice_grade: bool = (lighting_idx == 4 or lighting_idx == 5)
	var is_compat: bool = RenderingServer.get_rendering_device() == null
	var glow_amt: float = 1.0 if is_night else (0.72 if is_dusk else 0.05)
	for i in range(night_lights.size()):
		night_lights[i].visible = is_dusk or is_night
		night_lights[i].light_energy = night_light_base[i] * (1.0 if is_night else 0.72)
	for sp in lamp_glows:
		sp.visible = is_dusk or is_night
		sp.modulate.a = 0.85 if is_night else 0.58
	for i in range(glow_mats.size()):
		glow_mats[i].emission_energy_multiplier = 0.08 + glow_base[i] * glow_amt

	var sky_tint := Vector3(0.14, 0.50, 0.98)
	var hor_tint := Vector3(0.72, 0.91, 1.0)
	var rim_color := Vector3(1.0, 0.92, 0.74)
	var rim_strength: float = 0.68
	env_res.adjustment_brightness = 1.02

	if lighting_idx == 0:
		# 0: Daylight, warm sun with a low-contrast blue skylight
		sun.rotation_degrees = Vector3(-36.0, -42.0, 0.0)
		var sun_dir := Basis.from_euler(sun.rotation).z.normalized()
		_configure_sky_shader("day",
			Color(0.17, 0.40, 0.71), Color(0.40, 0.66, 0.87), Color(0.78, 0.88, 0.93), Color(0.24, 0.30, 0.38),
			Color(1.0, 0.99, 0.96), Color(0.46, 0.66, 0.92), Color(1.0, 0.95, 0.78), sun_dir,
			0.82, 0.99, 1.03, 1.02, 0.46, 1.28, 0.23, 0.19, 0.0)
		sky_tint = Vector3(0.19, 0.42, 0.72)
		hor_tint = Vector3(0.72, 0.83, 0.90)
		rim_color = Vector3(1.0, 0.92, 0.74)
		rim_strength = 0.39
		_base_ambient_sky_contrib = 0.36
		_base_ambient_color = Color(0.68, 0.76, 0.90)
		_base_ambient_energy = 0.58
		env_res.tonemap_exposure = 0.96
		env_res.fog_light_color = Color(0.62, 0.80, 0.96)
		_base_fog_density = 0.00056
		env_res.fog_aerial_perspective = 0.74
		env_res.adjustment_contrast = 1.07
		env_res.adjustment_saturation = 1.0
		env_res.adjustment_brightness = 1.01
		sun.light_color = Color(1.0, 0.94, 0.84)
		sun.light_energy = 1.10 if is_compat else 1.52
	elif lighting_idx == 1:
		# 1: Crisp Luminous Overcast
		sun.rotation_degrees = Vector3(-44.0, -35.0, 0.0)
		var sun_dir := Basis.from_euler(sun.rotation).z.normalized()
		_configure_sky_shader("day",
			Color(0.36, 0.52, 0.76), Color(0.58, 0.70, 0.84), Color(0.84, 0.89, 0.94), Color(0.38, 0.42, 0.46),
			Color(0.95, 0.96, 0.98), Color(0.62, 0.68, 0.76), Color(0.98, 0.96, 0.92), sun_dir,
			0.35, 0.88, 1.04, 1.02, 0.35, 0.35, 0.68, 0.65, 0.0)
		sky_tint = Vector3(0.52, 0.66, 0.82)
		hor_tint = Vector3(0.84, 0.89, 0.94)
		rim_color = Vector3(0.92, 0.95, 1.0)
		rim_strength = 0.34
		_base_ambient_sky_contrib = 0.38
		_base_ambient_color = Color(0.68, 0.76, 0.90)
		_base_ambient_energy = 0.62
		env_res.tonemap_exposure = 0.98
		env_res.fog_light_color = Color(0.78, 0.84, 0.90)
		_base_fog_density = 0.00135
		env_res.fog_aerial_perspective = 0.58
		env_res.adjustment_contrast = 1.05
		env_res.adjustment_saturation = 1.04
		sun.light_color = Color(1.0, 0.97, 0.93)
		sun.light_energy = 1.12 if is_compat else 1.38
	elif lighting_idx == 2 or lighting_idx == 4:
		# 2: Makoto Shinkai / Spider-Verse Cinematic Sunset (Ref #1 / #5) | 4: Vice 1986 Neon Sunset
		sun.rotation_degrees = Vector3(-13.5, -58.0, 0.0)
		var sun_dir := Basis.from_euler(sun.rotation).z.normalized()
		if is_vice_grade:
			_configure_sky_shader("sunset",
				Color(0.08, 0.08, 0.34), Color(0.62, 0.22, 0.64), Color(1.0, 0.44, 0.56), Color(0.18, 0.12, 0.28),
				Color(1.0, 0.56, 0.68), Color(0.34, 0.20, 0.54), Color(1.0, 0.68, 0.46), sun_dir,
				0.64, 1.22, 1.12, 1.06, 1.15, 2.20, 0.52, 0.54, 0.35)
			sky_tint = Vector3(0.46, 0.26, 0.72)
			hor_tint = Vector3(1.0, 0.50, 0.62)
			rim_color = Vector3(1.0, 0.60, 0.72)
			rim_strength = 0.90
		else:
			_configure_sky_shader("sunset",
				Color(0.06, 0.15, 0.48), Color(0.44, 0.34, 0.66), Color(1.0, 0.58, 0.34), Color(0.20, 0.16, 0.28),
				Color(1.0, 0.72, 0.46), Color(0.32, 0.30, 0.60), Color(1.0, 0.84, 0.52), sun_dir,
				0.68, 1.12, 1.08, 1.06, 1.15, 2.25, 0.48, 0.46, 0.15)
			sky_tint = Vector3(0.28, 0.34, 0.76)
			hor_tint = Vector3(1.0, 0.64, 0.42)
			rim_color = Vector3(1.0, 0.70, 0.38)
			rim_strength = 0.92
		_base_ambient_sky_contrib = 0.36
		_base_ambient_color = Color(0.42, 0.48, 0.78) if not is_vice_grade else Color(0.52, 0.38, 0.88)
		_base_ambient_energy = 0.66
		env_res.tonemap_exposure = 0.98
		env_res.fog_light_color = Color(0.92, 0.52, 0.66) if is_vice_grade else Color(0.92, 0.64, 0.54)
		_base_fog_density = 0.00078
		env_res.fog_aerial_perspective = 0.78
		env_res.adjustment_contrast = 1.09
		env_res.adjustment_saturation = 1.22 if is_vice_grade else 1.12
		env_res.adjustment_brightness = 1.01
		sun.light_color = Color(1.0, 0.66, 0.58) if is_vice_grade else Color(1.0, 0.74, 0.44)
		sun.light_energy = 1.14 if is_compat else 1.76
	else:
		# 3: Starry Evening Self-Study Night | 5: Vice City 1986 Neon Night
		sun.rotation_degrees = Vector3(-52.0, -30.0, 0.0)
		var sun_dir := Basis.from_euler(sun.rotation).z.normalized()
		_configure_sky_shader("night",
			Color(0.015, 0.035, 0.14), Color(0.06, 0.10, 0.28),
			Color(0.24, 0.14, 0.36) if is_vice_grade else Color(0.12, 0.18, 0.36), Color(0.05, 0.06, 0.12),
			Color(0.26, 0.24, 0.44), Color(0.08, 0.10, 0.22), Color(0.58, 0.72, 1.0), sun_dir,
			0.55, 1.12, 1.10, 1.12, 0.22, 0.35, 0.24, 0.45, 1.35)
		sky_tint = Vector3(0.08, 0.14, 0.34)
		hor_tint = Vector3(0.26, 0.18, 0.42) if is_vice_grade else Vector3(0.16, 0.22, 0.42)
		rim_color = Vector3(0.86, 0.48, 1.0) if is_vice_grade else Vector3(0.58, 0.74, 1.0)
		rim_strength = 0.48 if is_vice_grade else 0.38
		_base_ambient_sky_contrib = 0.64
		_base_ambient_color = Color(0.24, 0.30, 0.56)
		_base_ambient_energy = 0.46 if is_vice_grade else 0.40
		env_res.tonemap_exposure = 1.12
		env_res.fog_light_color = Color(0.24, 0.14, 0.38) if is_vice_grade else Color(0.12, 0.16, 0.30)
		_base_fog_density = 0.00148
		env_res.fog_aerial_perspective = 0.60
		env_res.adjustment_contrast = 1.10
		env_res.adjustment_saturation = 1.24 if is_vice_grade else 1.12
		sun.light_color = Color(0.58, 0.70, 1.0)
		sun.light_energy = 0.28

	env_res.fog_density = _base_fog_density * (0.65 if (not is_mobile and quality_idx == 1 and env_res.volumetric_fog_enabled) else 1.0)
	_sync_indoor_ambient(true)

	# Sync shader globals immediately so instant captures & first frames match the lighting preset
	dusk_val = 1.0 if is_dusk else 0.0
	night_val = 1.0 if is_night else (0.55 if is_dusk else 0.0)
	var active_sun_dir := Basis.from_euler(sun.rotation).z.normalized()
	RenderingServer.global_shader_parameter_set("campus_dusk", dusk_val)
	RenderingServer.global_shader_parameter_set("campus_night_glow", night_val)
	RenderingServer.global_shader_parameter_set("campus_sun_dir", active_sun_dir)
	RenderingServer.global_shader_parameter_set("campus_sky_tint", sky_tint)
	RenderingServer.global_shader_parameter_set("campus_horizon_tint", hor_tint)
	RenderingServer.global_shader_parameter_set("campus_rim_color", rim_color)
	RenderingServer.global_shader_parameter_set("campus_rim_strength", rim_strength)

	audio.set_environment_targets(1.0 if wet_rain else 0.0, 1.0 if is_night else (0.55 if is_dusk else 0.0))


func _apply_quality(idx: int) -> void:
	quality_idx = posmod(idx, 3)
	var vp := get_viewport()
	var soc: String = perf.soc_family if perf else "desktop"
	var compat: bool = perf.compat_fast_mode if perf else false
	var has_rd: bool = RenderingServer.get_rendering_device() != null and not is_mobile

	if is_mobile:
		# Mobile profiles tuned specifically for Snapdragon / Dimensity / Kirin TBDR GPUs
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if vp.use_taa: vp.use_taa = false
		env_res.ssao_enabled = false
		env_res.ssil_enabled = false
		env_res.ssr_enabled = false
		env_res.volumetric_fog_enabled = false
		env_res.fog_density = _base_fog_density
		if compat:
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 110.0
			sun.shadow_enabled = false
			env_res.glow_enabled = false
			if leaf_particles: leaf_particles.emitting = false
		elif soc == "dimensity" or soc == "kirin" or quality_idx == 2:
			# Dimensity (Mali/Immortalis) & Kirin (Maleoon/Mali): cut TBDR overdraw & shadow atlas pressure
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 140.0
			sun.shadow_enabled = true
			env_res.glow_enabled = false
			if leaf_particles: leaf_particles.emitting = false
		else:
			# Snapdragon Adreno high-bandwidth mobile tier
			RenderingServer.directional_shadow_atlas_set_size(1536, true)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 170.0
			sun.shadow_enabled = true
			env_res.glow_enabled = (quality_idx == 1)
	elif quality_idx == 0:
		# Desktop v8.3 Sweet-Spot High Quality (Razor-sharp 60+ FPS default)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if has_rd: vp.use_taa = true
		RenderingServer.directional_shadow_atlas_set_size(3072, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 220.0
		sun.directional_shadow_blend_splits = true
		env_res.ssao_enabled = has_rd
		env_res.ssao_radius = 1.05
		env_res.ssao_intensity = 1.65
		env_res.ssao_power = 1.45
		env_res.ssil_enabled = false
		env_res.ssr_enabled = wet_rain and has_rd
		env_res.volumetric_fog_enabled = false
		env_res.fog_density = _base_fog_density
		env_res.glow_enabled = true
		env_res.glow_bloom = 0.045
		env_res.glow_hdr_threshold = 1.18
		sun.shadow_enabled = true
	elif quality_idx == 1:
		# Desktop Ultra Photo Showcase (Crisp native + subtle volumetric sun shafts)
		vp.msaa_3d = Viewport.MSAA_2X
		if has_rd: vp.use_taa = true
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 285.0
		sun.directional_shadow_blend_splits = true
		env_res.ssao_enabled = has_rd
		env_res.ssao_radius = 1.05
		env_res.ssao_intensity = 1.65
		env_res.ssao_power = 1.45
		env_res.ssil_enabled = false
		env_res.ssr_enabled = has_rd
		env_res.volumetric_fog_enabled = has_rd
		env_res.volumetric_fog_density = 0.00042
		env_res.volumetric_fog_length = 380.0
		env_res.fog_density = _base_fog_density * (0.65 if has_rd else 1.0)
		env_res.glow_enabled = true
		env_res.glow_bloom = 0.045
		env_res.glow_hdr_threshold = 1.18
		sun.shadow_enabled = true
	else:
		# Desktop Fast Esports (Keeps full Makoto Shinkai sky/shaders without heavy post passes)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if vp.use_taa: vp.use_taa = false
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 150.0
		sun.directional_shadow_blend_splits = false
		env_res.ssao_enabled = false
		env_res.ssil_enabled = false
		env_res.ssr_enabled = false
		env_res.volumetric_fog_enabled = false
		env_res.fog_density = _base_fog_density
		env_res.glow_enabled = false
		sun.shadow_enabled = true

	if perf:
		perf.set_quality_mode(quality_idx)


func _set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _teleport_to(idx: int) -> void:
	if idx < 0 or idx >= SPAWNS.size():
		return
	teaching.level = 0
	teaching.active_block = ""
	var s: Dictionary = SPAWNS[idx]
	hud.spawn_opt.select(idx)
	hud.stop_text = "校园漫游"
	hud.refresh_season(autumn_season)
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
		_leave_camera()
		rig.app_mode = "walk"
		aerial.set_wipe_visible(false)
		hud.aerial_label.visible = false
	companion_pos = rig.player_pos + Basis(Vector3.UP, nyaw) * Vector3(1.8, 0.0, 1.4)
	companion_pos.y = _analytic_ground(companion_pos.x, companion_pos.z)
	_sync_indoor_ambient(true, 0.0, true, rig.player_pos)


func _open_directory() -> void:
	if vehicles.is_driving() or rig.app_mode != "walk":
		hud.show_toast("步行时可选教室")
		return
	if hud.quick_open:
		hud.toggle_quick_drawer(0)
	teaching.show_directory()
	_sync_controls()


func _close_directory() -> void:
	teaching.panel.hide()
	_sync_controls()


func _visit_room(number: int) -> void:
	if not teaching.rooms.has(number) or vehicles.is_driving():
		return
	var room: Dictionary = teaching.rooms[number]
	_close_directory()
	teaching.level = int(room.floor)
	teaching.active_block = room.block
	rig.reset_pose(room.landing, 0.0 if room.side > 0 else PI, -0.09 if rig.perspective == "3p" else 0.02)
	rig.on_ground = true
	_sync_indoor_ambient(true, 0.0, true, rig.player_pos)
	hud.show_toast("%s · %d   %s" % [room.label, number, room.subject])


func _safe_exit(p: Vector3) -> bool:
	return _is_inside_campus(p.x,p.z) and not _is_blocked(p.x,p.z,_analytic_ground(p.x,p.z))


func _handle_interact() -> void:
	if rig.app_mode != "walk" and rig.app_mode != "fly":
		return
	if vehicles.is_driving():
		var res := vehicles.enter_or_exit(rig.player_pos, _safe_exit)
		if str(res.get("action", "")) == "exit":
			var ex: Vector3 = res["pos"]
			ex.y = _analytic_ground(ex.x, ex.z)
			rig.reset_pose(ex,rig.yaw,rig.pitch)
			rig.on_ground = true
			hud.show_toast("已离开载具: " + str(res.get("name", "")))
		elif res.get("action") == "blocked":
			hud.show_toast("两侧空间不足，请挪车后再下车")
		return
	if vehicles.find_nearest_vehicle(rig.player_pos, 3.8) >= 0:
		var res := vehicles.enter_or_exit(rig.player_pos, _safe_exit)
		if str(res.get("action", "")) == "enter":
			rig.app_mode = "walk"
			radio.auto_tune_on_enter_vehicle()
			hud.show_toast("已驾乘: %s [WASD驾驶 | Shift氮气 | Space漂移 | Q鸣笛 | E下车]" % str(res.get("name", "")))
			return
	if not teaching.near_lift(_world_to_px(rig.player_pos.x, rig.player_pos.z)).is_empty():
		_open_directory()
		return
	if vice and vice.try_interact(rig.player_pos, rpg, vehicles):
		return
	if rpg and rpg.is_near_tuck_shop(rig.player_pos):
		rpg.buy_tuck_snack()
		return
	if not interactions.trigger_interact(rig.player_pos, camera):
		exploration.interact(self)


func _open_touch_layout_editor() -> void:
	if not layout_editor:
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var descs: Array = touch_hud.get_layout_descriptors(vp_sz)
	descs.append_array(hud.get_layout_descriptors(vp_sz))
	_set_mouse_capture(false)
	layout_editor.open_editor(descs, input_binder.touch_layout, input_binder.driving_pedal_mode)
	_sync_controls()


func _apply_saved_touch_layout() -> void:
	if not input_binder:
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	touch_hud.apply_custom_layout(input_binder.touch_layout, input_binder.driving_pedal_mode)
	hud.apply_custom_layout(input_binder.touch_layout, vp_sz)


func _next_tour_stop() -> void:
	if vehicles.is_driving():
		hud.show_toast("请先下车，再开始校园漫游")
		return
	tour_index = (tour_index + 1) % TOUR_STOPS.size()
	rig.app_mode = "walk" if rig.app_mode == "fly" else rig.app_mode
	_teleport_to(TOUR_STOPS[tour_index])
	hud.set_walk_mode(true)
	hud.show_stop(tour_index + 1, TOUR_TITLES[tour_index], autumn_season)


func _handle_quick_action(aid: String) -> void:
	match aid:
		"map": _open_book(0)
		"journal": _open_book(8)
		"capture": _save_clean_screenshot()
		"filter": _cycle_photo_filter()
		"tour": _next_tour_stop()
		"walk_hud": hud.set_walk_mode(not hud.walk_mode)
		"season":
			autumn_season = not autumn_season
			hud.show_toast("校园季节 · " + ("金秋" if autumn_season else "盛夏"))
			hud.refresh_season(autumn_season)
		"outfit": _cycle_outfit()
		"companion": _toggle_companion()
		"mission": _cycle_mission()
		"radio": radio.cycle_station()
		"camera_mode":
			if vehicles.is_driving():
				hud.show_toast("车载机位: " + vehicles.cycle_cam_mode())
			else:
				_toggle_perspective()
		"lighting": _apply_lighting(lighting_idx + 1)
		"vice_mode": vice.set_vice_mode(not vice.vice_mode_enabled, true)
		"rain":
			wet_rain = not wet_rain
			rain_particles.emitting = wet_rain
			if not is_mobile and quality_idx == 0 and RenderingServer.get_rendering_device() != null:
				env_res.ssr_enabled = wet_rain
			audio.set_environment_targets(1.0 if wet_rain else 0.0, 1.0 if lighting_idx == 3 else 0.0)
			hud.show_toast("天气切换: " + ("细雨湿润积水反光" if wet_rain else "干爽晴空"))
		"time_attack":
			vehicles.toggle_time_attack()
		"photo":
			if vehicles.is_driving():
				hud.show_toast("请先下车再拍照")
				return
			if rig.app_mode == "photo":
				_leave_camera()
				hud.show_toast("已退出专业拍照模式")
			else:
				aerial.set_wipe_visible(false)
				hud.aerial_label.visible = false
				rig.enter_photo_mode(camera, world_env)
				hud.show_toast("拍照模式 [滚轮调焦 | [/]景深 | Z/X倾角 | F12无UI截图]")
		"aerial": _toggle_aerial()
		"edit_layout": _open_touch_layout_editor()
		"tp_classroom": _open_directory()
		"tp_lobby": _journal_action("home",0)
		"flip_car":
			vehicles.flip_active_vehicle(Callable(self, "_analytic_ground"))
			hud.show_toast("车辆已回正防卡死")


func _on_settings_changed(key: String, value: float) -> void:
	user_settings[key] = value
	GameSettings.save_value(key, value)
	if key == "motion_scale":
		rig.motion_scale = value
		if is_zero_approx(value):
			rig.landing_vel = 0.0
			rig.landing_dip = 0.0
	elif key == "ui_scale":
		touch_hud.apply_ui_scale(value)
	else:
		GameSettings.apply_volumes(
			float(user_settings["master_volume"]),
			float(user_settings["music_volume"]),
			float(user_settings["sfx_volume"]))


func _toggle_gta_menu() -> void:
	if gta_menu.menu_open: gta_menu.set_open(false)
	else: _open_book(gta_menu.current_tab)


func _handle_cheat(cid: String) -> void:
	if vice and vice.trigger_vice_cheat(cid, rpg, vehicles, rig.player_pos, rig.char_yaw):
		return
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
	_journal_action("mission",(missions.mission_id+1)%9)


func _toggle_perspective() -> void:
	if rig.app_mode == "aerial" or rig.app_mode == "photo":
		_leave_camera()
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
	if not is_node_ready() or gta_menu.menu_open: return
	if event is InputEventKey and event.keycode == KEY_ALT and not event.echo:
		_sync_controls()
		return
	if title_screen.visible and not layout_editor.editor_open: return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START,JOY_BUTTON_B]:
		if layout_editor.editor_open: layout_editor.close_editor()
		elif teaching.panel.visible: _close_directory()
		elif hud.quick_open: hud.toggle_quick_drawer(0)
		elif rig.app_mode == "photo": _handle_quick_action("photo")
		else: _toggle_gta_menu()
		get_viewport().set_input_as_handled()
		return
	if layout_editor.editor_open and not event is InputEventKey: return
	if hud.quick_open and not event is InputEventKey: return
	if teaching.panel and teaching.panel.visible:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_F8]:
			_close_directory()
		return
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
			if not touch_hud.active_enabled and not mouse_captured and not event.alt_pressed and event.position.y > 64 and get_viewport().gui_get_hovered_control() == null:
				_set_mouse_capture(true)
			elif mouse_captured and rig.app_mode == "walk" and not vehicles.is_driving():
				interactions.try_shoot_held_ball(camera)

	if event is InputEventKey and event.pressed and not event.echo:
		if layout_editor and layout_editor.editor_open:
			if event.keycode == KEY_ESCAPE:
				layout_editor.close_editor()
			return
		match event.keycode:
			KEY_ESCAPE:
				if hud.quick_open: hud.toggle_quick_drawer(0)
				elif rig.app_mode == "photo": _handle_quick_action("photo")
				elif rig.app_mode == "aerial": _toggle_aerial()
				else: _toggle_gta_menu()
				get_viewport().set_input_as_handled()
			KEY_I:
				_toggle_gta_menu()
			KEY_F4:
				var th := touch_hud.toggle_enabled()
				hud.set_touch_ui(th)
				_set_mouse_capture(not th)
				hud.show_toast("虚拟触控手柄HUD: " + ("开启" if th else "关闭"))
			KEY_B:
				rig.cycle_feel()
				hud.show_toast("视角手感已切至: " + rig.get_feel_label())
			KEY_BACKSPACE:
				interactions.reset_basketball()
				hud.show_toast("篮球已复位至南侧球场")
			KEY_K: _handle_quick_action("season")
			KEY_F6: _handle_quick_action("tour")
			KEY_F7: _handle_quick_action("walk_hud")
			KEY_F8: _open_directory()
			KEY_C:
				if rig.app_mode == "photo":
					_cycle_photo_filter()
				else:
					_toggle_perspective()
			KEY_Z:
				if rig.app_mode == "photo":
					_cycle_photo_filter()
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
			KEY_F11:
				var mode := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(
					DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN
					else DisplayServer.WINDOW_MODE_FULLSCREEN
				)
			KEY_F12:
				_save_clean_screenshot()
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
			_:
				if rig.app_mode == "aerial" and event.keycode == KEY_SPACE:
					aerial.playing = not aerial.playing
					return
				var act: String = input_binder.match_event_action(event.keycode) if input_binder else ""
				match act:
					"menu": _toggle_gta_menu()
					"map", "journal": _handle_quick_action(act)
					"quick_wheel":
						hud.toggle_quick_drawer()
						get_viewport().set_input_as_handled()
					"interact": _handle_interact()
					"outfit": _cycle_outfit()
					"companion": _toggle_companion()
					"mission": _cycle_mission()
					"radio": radio.cycle_station()
					"horn": vehicles.trigger_horn()
					"camera_mode": _handle_quick_action("camera_mode")
					"lighting": _apply_lighting(lighting_idx + 1)
					"vice_mode": _handle_quick_action("vice_mode")
					"rain": _handle_quick_action("rain")
					"photo": _handle_quick_action("photo")
					"aerial": _toggle_aerial()
					"perf_detail":
						var pvis := hud.toggle_perf_panel()
						hud.show_toast("GPU/CPU 硬件监控详情: " + ("展开" if pvis else "收起"))
					"flip_car": _handle_quick_action("flip_car")
					"time_attack": _handle_quick_action("time_attack")


func _leave_camera() -> void:
	var had_filter := rig.app_mode == "photo" and photo_filter_idx != 0
	rig.exit_photo_mode(camera,world_env)
	photo_filter_idx = 0
	if had_filter: _apply_lighting(lighting_idx)


func _cycle_photo_filter() -> void:
	photo_filter_idx = (photo_filter_idx + 1) % 5
	var fnames := ["原色", "晚霞", "清透胶片", "复古", "高反差黑白"]
	if photo_filter_idx == 0:
		_apply_lighting(lighting_idx)
	elif photo_filter_idx == 1:
		env_res.adjustment_saturation = 1.32
		env_res.adjustment_contrast = 1.13
		env_res.adjustment_brightness = 1.04
	elif photo_filter_idx == 2:
		env_res.adjustment_saturation = 1.12
		env_res.adjustment_contrast = 1.06
		env_res.adjustment_brightness = 1.00
	elif photo_filter_idx == 3:
		env_res.adjustment_saturation = 1.42
		env_res.adjustment_contrast = 1.17
		env_res.adjustment_brightness = 1.03
	else:
		env_res.adjustment_saturation = 0.04
		env_res.adjustment_contrast = 1.24
		env_res.adjustment_brightness = 1.01
	hud.show_toast("拍照滤镜: " + fnames[photo_filter_idx])


func _save_clean_screenshot() -> void:
	if _capturing or DisplayServer.get_name() == "headless": return
	_capturing = true
	var layers := [hud, touch_hud, vice.banner_layer, aerial]
	var previous: Array[bool] = []
	for layer in layers:
		previous.append(layer.visible)
		layer.hide()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	for i in layers.size(): layers[i].visible = previous[i]
	_capturing = false
	var album := ProjectSettings.globalize_path("user://photos")
	var filename := "Campus_%d_%d.png" % [int(Time.get_unix_time_from_system()),Time.get_ticks_msec()]
	var saved := DirAccess.make_dir_recursive_absolute(album) == OK and img != null and img.save_png(album.path_join(filename)) == OK
	hud.show_toast("已保存到游戏相册 · " + filename if saved else "未能保存照片，请检查可用空间")


func _process(delta: float) -> void:
	if hud.quick_open != _drawer_was_open:
		_drawer_was_open = hud.quick_open
		_sync_controls()
	if _photo_was_open != (rig.app_mode == "photo"):
		_photo_was_open = rig.app_mode == "photo"
		hud.set_photo_controls(_photo_was_open)
		touch_hud.set_photo_mode(_photo_was_open)
	if title_screen.visible or gta_menu.menu_open or layout_editor.editor_open or teaching.panel.visible or hud.quick_open:
		return
	journal.elapsed += delta
	if journal.elapsed >= 45.0:
		journal.elapsed = 0.0
		_save_session()
	var dt := minf(0.05, delta)

	# Smoothly update global shaders: true dry/rain wetness + evening interior glass glow
	wet_val = lerpf(wet_val, 1.0 if wet_rain else 0.0, minf(1.0, dt * 2.2))
	var want_night_g: float = 1.0 if (lighting_idx == 3 or lighting_idx == 5) else (0.55 if (lighting_idx == 2 or lighting_idx == 4) else 0.0)
	var want_dusk_g: float = 1.0 if (lighting_idx == 2 or lighting_idx == 4) else 0.0
	night_val = lerpf(night_val, want_night_g, minf(1.0, dt * 3.0))
	dusk_val = lerpf(dusk_val, want_dusk_g, minf(1.0, dt * 3.0))
	autumn_val = lerpf(autumn_val, 1.0 if autumn_season else 0.0, minf(1.0, dt * 2.2))
	RenderingServer.global_shader_parameter_set("campus_wetness", wet_val)
	RenderingServer.global_shader_parameter_set("campus_night_glow", night_val)
	RenderingServer.global_shader_parameter_set("campus_dusk", dusk_val)
	RenderingServer.global_shader_parameter_set("campus_autumn", autumn_val)
	# Forward mobile touch drag look & joystick / dual-pedal vector cleanly
	var touch_look := touch_hud.consume_look_delta()
	if touch_look.length_squared() > 0.0 and rig.app_mode != "aerial":
		rig.apply_mouse_delta(touch_look)
	rig.virtual_move = Vector2(touch_hud.joy_vec.x, -touch_hud.joy_vec.y)
	rig.virtual_sprint = touch_hud.joy_vec.length() > 0.85 or touch_hud.nitro_held
	rig.virtual_jump = touch_hud.jump_held
	vehicles.virtual_steer = touch_hud.get_virtual_steer()
	vehicles.virtual_throttle = touch_hud.get_virtual_throttle()
	vehicles.virtual_brake = touch_hud.get_virtual_brake()
	vehicles.virtual_drift = touch_hud.jump_held
	vehicles.virtual_nitro = touch_hud.nitro_held

	var actual_speed := 0.0
	if rig.app_mode == "aerial":
		hud.aerial_label.text = aerial.step_playback(dt, camera)
		player_hero.visible = false
	elif vehicles.is_driving():
		var vpos := vehicles.step_driving(dt, camera, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"), Callable(self, "_is_inside_campus"), rpg.stamina > 1.0 or rpg.inf_nitro_cheat, Callable(self, "_px_to_world"), rig.player_pos)
		rig.player_pos = vpos
		actual_speed = float(vehicles.get_speed_kmh()) / 3.6
		player_hero.visible = false
	else:
		actual_speed = rig.step(dt, camera, Callable(self, "_analytic_ground"), Callable(self, "_resolve_horizontal"), Callable(self, "_camera_clearance"), Callable(self, "_ceiling_at"))
		player_hero.position = rig.player_pos
		var hide_self := (rig.app_mode == "photo") or (rig.perspective == "1p" and rig.app_mode == "walk")
		player_hero.update_pose(dt, actual_speed, rig.on_ground, rig.char_yaw, hide_self)

	var cam_jump := camera.global_position.distance_squared_to(_prev_cam_pos) > 9.0
	_prev_cam_pos = camera.global_position
	_sync_indoor_ambient(cam_jump, dt)
	_update_weather(dt,cam_jump)

	vehicles.step_traffic(dt, rig.player_pos, Callable(self, "_px_to_world"), Callable(self, "_analytic_ground"))
	vehicles.update_night_lights(night_val)
	_step_companion(dt)
	npcs.step_npcs(dt, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"), camera.global_position)
	missions.step_missions(dt, rig.player_pos, interactions.baskets_scored, interactions.landmarks, rpg)
	var arcade := not hud.walk_mode or vehicles.is_driving() or missions.mission_id in [1,4,5,6,7] or vice.vice_mode_enabled or rpg.wanted_stars > 0
	if arcade != vice.arcade_visible:
		vice.set_arcade_visible(arcade)
		for i in rpg.crest_nodes.size():
			rpg.crest_nodes[i].visible = arcade and not rpg.collected_crests.has(i)
	if vice:
		vice.update_vice_city(dt, rig.player_pos, vehicles, rpg, rig)
	if rpg:
		var is_spr: bool = (not vehicles.is_driving()) and actual_speed > 5.0
		rpg.step_rpg(dt, rig.player_pos, is_spr, vehicles.is_nitro_active, Callable(self, "_analytic_ground"), Callable(self, "_is_blocked"), Callable(self, "_is_inside_campus"))
		if rpg.clock_flowing:
			var want_l: int = 3 if (rpg.clock_hours >= 19.5 or rpg.clock_hours < 5.5) else (2 if rpg.clock_hours >= 17.2 else 0)
			if want_l != lighting_idx:
				_apply_lighting(want_l)
		hud.update_gta_status(rpg, radio.get_station_name())

	interactions.step(dt, rig.player_pos, camera, Callable(self, "_analytic_ground"))
	exploration.step(self, dt)
	audio.update_ambience(dt, 0.0 if vehicles.is_driving() else actual_speed)

	var near_v: int = -1 if vehicles.is_driving() else vehicles.find_nearest_vehicle(rig.player_pos, 3.8)
	var vc_prompt: String = vice.get_nearby_prompt(rig.player_pos) if vice else ""
	var prompt := ""
	if rig.app_mode == "photo":
		prompt = "拍照模式 · %.0fmm · 景深:%s · [滚轮调焦 | [/]景深 | Z滤镜 | F12无UI截图]" % [
			rig.photo_focal_mm, "开" if rig.photo_dof_enabled else "关"
		]
	elif not teaching.near_lift(_world_to_px(rig.player_pos.x, rig.player_pos.z)).is_empty() and not vehicles.is_driving() and near_v < 0:
		prompt = "[E] 换楼层 · 教室索引"
	elif not vc_prompt.is_empty() and not vehicles.is_driving() and near_v < 0:
		prompt = vc_prompt
	elif near_v >= 0:
		prompt = "[交互] 驾驶 %s" % str(vehicles.VEHICLE_SPECS[near_v]["name"])
	elif rpg and rpg.is_near_tuck_shop(rig.player_pos):
		prompt = "[交互] 蓝光小卖部补充体力与生命 (-$15)"
	elif rig.app_mode == "walk" and not vehicles.is_driving():
		prompt = interactions.get_prompt(rig.player_pos)
		if prompt.is_empty():
			prompt = exploration.prompt(self)
	var tracking: String = _summary() if missions.mission_id > 0 else exploration.tracking(self)
	if tracking != _last_summary:
		_last_summary = tracking
		hud.set_mission_summary(tracking)

	var has_extra_prompt: bool = not prompt.is_empty() and rig.app_mode == "walk" and not prompt.begins_with("南侧球场")
	touch_hud.update_state(vehicles.is_driving(), vehicles.get_active_vehicle_name(), vehicles.get_speed_kmh(), near_v >= 0, interactions.ball_held, has_extra_prompt, vehicles.get_gear_label(), vehicles.rpm_ratio)

	hud.set_activity_controls(vehicles.is_driving() or missions.mission_id > 0 or rig.app_mode == "aerial" or rpg.wanted_stars > 0 or layout_editor.editor_open)
	var perf_dict: Dictionary = perf.update(dt) if perf else {}
	var vc_marks: Array = vice.get_radar_markers() if vice else []
	hud.update_hud(dt, _format_telemetry(), prompt, rig.player_pos, rig.yaw,
		interactions.landmarks, interactions.get_discovered_count(),
		rig.perspective == "1p" and rig.app_mode == "walk" and not vehicles.is_driving(), perf_dict,
		vehicles.get_radar_points(), missions.has_active_target, missions.active_target, vc_marks)


func _step_companion(dt: float) -> void:
	if not companion_enabled or rig.app_mode == "aerial" or vehicles.is_driving() or teaching.ground(_world_to_px(rig.player_pos.x, rig.player_pos.z)) >= 0.0:
		companion_hero.visible = false
		if vehicles.is_driving():
			companion_pos = rig.player_pos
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
	var public_height := commons.floor_at(p)
	if public_height >= 0.0:
		return public_height
	var room_height := teaching.ground(p)
	if room_height >= 0.0:
		return room_height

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
			if px >= 456 - j * 2 and px <= 555 + j * 2 and pz >= 318 and pz <= 339 - j * 3:
				h = maxf(h, 0.22 + float(j) * 0.17)
	if px >= 1194 and px <= 1515 and pz >= 141 and pz <= 758:
		h = maxf(h, 0.09)
	return h * uniform_scale


func _ceiling_at(wx: float, wz: float) -> float:
	var p := _world_to_px(wx,wz)
	for hall: Dictionary in commons.halls:
		var offset: Vector2 = p - hall.front
		var depth := offset.dot(hall.inward)
		if absf(offset.dot(hall.right)) < 5.3 and (absf(depth-.58)<2.0 or (hall.through and absf(depth-hall.d+.58)<2.0)):
			return float(hall.floor)+2.42
		if hall.box.has_point(p):
			return float(hall.floor)+float(hall.height)
	for block: Dictionary in teaching.blocks:
		if teaching.contains(block,p) and absf(p.y-block.front)<2.1:
			return teaching.ground(p)+2.4
	return INF


func _lobby_door_hit(p: Vector2, radius: float) -> bool:
	if not interactions or interactions.door_nodes.is_empty(): return false
	var angle := float(interactions.door_nodes[0].angle)
	var hinge := Vector2(777,655.7)
	var end := hinge + Vector2(2.85/m_per_px,0).rotated(-angle)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,hinge,end))*m_per_px < radius+.065


func _is_blocked(wx: float, wz: float, fy: float) -> bool:
	var p := _world_to_px(wx, wz)
	var px := p.x
	var pz := p.y

	if fy < 4.35 and px > 765 and px < 798 and absf(pz-655.7) < 11.0:
		if _lobby_door_hit(p,.36):
			return true
	if fy < 2.8 and commons.tree_hit(Vector2(wx,wz),.36):
		return true

	if teaching.blocked(p,fy):
		return true

	var r := 0.36
	var cell := Vector2i(floori(wx/WALL_GRID),floori(wz/WALL_GRID))
	for b: Dictionary in wall_cells.get(cell, []):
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
	var location := _world_to_px(origin.x, origin.z)
	best = teaching.camera_limit(location,origin,dir,best,Callable(self, "_world_to_px"))
	var hall := commons.room_at(location)
	if not hall.is_empty() and dir.y > .001:
		best = minf(best,maxf(.15,(float(hall.floor)+float(hall.height)-.22-origin.y)/dir.y))
	if location.x >= 763 and location.x <= 800 and location.y >= 637 and location.y <= 663 and dir.y > .001:
		best = minf(best,maxf(.15,(4.03-origin.y)/dir.y))
	var t := .10
	while t < best:
		var pos := origin+dir*t
		var q := _world_to_px(pos.x,pos.z)
		if (pos.y > 2.15 and pos.y + .18 >= _ceiling_at(pos.x,pos.z)) or (pos.y < 4.3 and absf(q.y-655.7)<10.0 and absf(q.x-781.5)<12.0 and _lobby_door_hit(q,.20)) or (pos.y < 3.5 and commons.tree_hit(Vector2(pos.x,pos.z),.2)):
			best = maxf(.15,t-.16)
			break
		t += .15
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
			best = maxf(0.15, tmin - 0.18)
	return best


func _under_roof(pos: Vector3) -> bool:
	if _is_camera_indoor(pos): return true
	var p := _world_to_px(pos.x,pos.z)
	if pos.y < teaching.levels * teaching.step_height:
		for block: Dictionary in teaching.blocks:
			if teaching.contains(block,p): return true
	return false


func _update_weather(dt: float, jumped: bool) -> void:
	var eye := camera.global_position
	var sheltered := _under_roof(eye)
	var outdoors := not sheltered and rig.app_mode != "aerial"
	var raining := wet_rain and outdoors
	rain_particles.global_position = eye + Vector3.UP*11.0
	rain_particles.visible = raining
	if rain_particles.emitting != raining: rain_particles.emitting = raining
	audio.shelter = 1.0 if sheltered else 0.0
	_wind_clock += dt
	_wind_sample -= dt
	if _wind_sample <= 0.0:
		_wind_sample = 0.125
		var gust := (0.84 + 0.19*sin(_wind_clock*0.84) + 0.09*sin(_wind_clock*2.2))*(1.0 + 0.55*wet_val)
		RenderingServer.global_shader_parameter_set("campus_wind",gust)
		var drops := rain_particles.process_material as ParticleProcessMaterial
		drops.direction = Vector3(0.065*gust,-1.0,0.031*gust)
		var leaves := leaf_particles.process_material as ParticleProcessMaterial
		leaves.gravity = Vector3(0.26*gust,-0.55,0.125*gust)
	leaf_litter.visible = autumn_val >= 0.48
	var allow := outdoors and leaf_litter.visible and not is_mobile and quality_idx != 2
	next_leaf_check -= dt
	if not allow:
		leaf_particles.emitting = false
		leaf_particles.hide()
		next_leaf_check = 0.0
	elif jumped or next_leaf_check <= 0.0:
		next_leaf_check = 0.35
		var best := 225.0
		for crown in autumn_tree_positions:
			var distance := eye.distance_squared_to(crown)
			if distance < best:
				best = distance
				leaf_particles.global_position = crown
		leaf_particles.visible = best < 225.0
		leaf_particles.emitting = leaf_particles.visible


func _is_camera_indoor(pos: Vector3) -> bool:
	var p := _world_to_px(pos.x, pos.z)
	if p.x >= 764.8 and p.x <= 798.2 and p.y >= 638.8 and p.y <= 655.0 and pos.y >= 0.0 and pos.y < 4.5:
		return true
	var public_room := commons.room_at(p)
	if not public_room.is_empty() and pos.y >= 0.0 and pos.y < float(public_room.floor)+float(public_room.height):
		return true
	if pos.y < 0.0 or pos.y >= 17.5:
		return false
	for block: Dictionary in teaching.blocks:
		if teaching.contains(block, p):
			var d := (p.y - float(block.front)) * float(block.side)
			if d < -0.2 and d > -28.0:
				return true
	return false


func _sync_indoor_ambient(instant: bool, dt: float = 0.0, has_override: bool = false, override_pos := Vector3.ZERO) -> void:
	if env_res == null or camera == null:
		return
	var check_pos := override_pos if has_override else camera.global_position
	var target: float = 1.0 if _is_camera_indoor(check_pos) else 0.0
	if instant:
		_indoor_mix = target
	else:
		_indoor_mix = lerpf(_indoor_mix, target, minf(1.0, dt * 8.0))
	var is_night := (lighting_idx == 3 or lighting_idx == 5)
	var indoor_col := Color(0.28, 0.32, 0.44) if is_night else Color(0.90, 0.88, 0.85)
	var indoor_energy := 0.42 if is_night else maxf(0.56, _base_ambient_energy)
	var indoor_sky := 0.24 if is_night else 0.14
	env_res.ambient_light_color = _base_ambient_color.lerp(indoor_col, _indoor_mix)
	env_res.ambient_light_energy = lerpf(_base_ambient_energy, indoor_energy, _indoor_mix)
	env_res.ambient_light_sky_contribution = lerpf(_base_ambient_sky_contrib, indoor_sky, _indoor_mix)


func _format_telemetry() -> String:
	var mode_str := "航拍校验" if rig.app_mode == "aerial" else (
		"专业拍照" if rig.app_mode == "photo" else (
			("自由飞行" if rig.app_mode == "fly" else "步行") + "·" + ("3P" if rig.perspective == "3p" else "1P")
		)
	)
	var light_names := ["新海诚晴空", "清透多云", "电影晚霞", "星夜自习", "罪城夕阳", "罪城霓虹夜"]
	var qual_names := ["甜点高画质", "极致摄影", "核显流畅"]
	var gpu := RenderingServer.get_video_adapter_name()
	if gpu.length() > 22:
		gpu = gpu.substr(0, 22)
	return "%s | %s | %s | %s | %s | %s | %s | %d FPS" % [
		mode_str, rig.get_feel_label(), light_names[posmod(lighting_idx, light_names.size())],
		"细雨" if wet_rain else "干爽", "秋叶" if autumn_season else "绿冠",
		qual_names[quality_idx], gpu, Engine.get_frames_per_second()
	]
