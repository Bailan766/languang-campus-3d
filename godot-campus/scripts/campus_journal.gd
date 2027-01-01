extends RefCounted
## Store only the last known safe walking checkpoint; never respawn on a roof or in a moving car.
const FILE := "user://campus_journal.cfg"
var status := "尚未存档"
var has_save := false
var elapsed := 0.0
var checkpoint := Vector3.ZERO
var heading := 0.0
var at_spawn := true

func save(game) -> bool:
	var cfg := ConfigFile.new()
	var rig: CameraRig = game.rig
	if rig.app_mode == "walk" and rig.on_ground and not game.vehicles.is_driving() and game.teaching.level == 0 and game._safe_exit(rig.player_pos):
		checkpoint = rig.player_pos
		heading = rig.yaw
		at_spawn = false
	var m: GtaMissions = game.missions
	var data := {"version":1, "found":game.interactions.discovered.keys(), "spawn":at_spawn,
		"checkpoint":checkpoint, "yaw":heading, "hero":game.player_hero.variant_idx,
		"companion":game.companion_enabled, "view":rig.perspective, "distance":rig.tp_distance,
		"autumn":game.autumn_season, "rain":game.wet_rain, "lighting":game.lighting_idx,
		"quality":game.quality_idx, "fps":game.perf.fps_cap_mode, "compat":game.perf.compat_fast_mode,
		"time":game.rpg.clock_hours, "flow":game.rpg.clock_flowing,
		"best":m.best_race_sec, "walk_step":m.walk_step, "walk_done":m.walk_done,
		"after_school":game.exploration.stamps, "after_school_best":game.exploration.best_seconds,
		"tracked":m.mission_id if m.mission_id in [3,7,8] else 0,
		"marker":m.custom_gps_target if m.custom_gps_active else null,
		"saved":Time.get_datetime_string_from_system(false,true)}
	for key in data:
		if data[key] != null: cfg.set_value("journal",key,data[key])
	var ok := cfg.save(FILE+".new") == OK
	if ok: ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(FILE+".new"),ProjectSettings.globalize_path(FILE)) == OK
	if not ok:
		status = "无法保存手帐，请检查可用空间"
		return false
	has_save = true
	elapsed = 0.0
	status = "保存于 " + str(data.saved)
	return true

func restore(game) -> void:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(FILE): return
	if cfg.load(FILE) != OK or cfg.get_value("journal","version",0) != 1:
		status = "手帐无法读取，从广场开始"
		return
	var data := {}
	for key in cfg.get_section_keys("journal"): data[key] = cfg.get_value("journal",key)
	game.exploration.restore(data.get("after_school", []), data.get("after_school_best", 0.0))
	var found = data.get("found",[])
	if found is Array:
		for place in game.interactions.landmarks:
			if found.has(place.id):
				place.found = true
				game.interactions.discovered[place.id] = true
	var rig: CameraRig = game.rig
	rig.perspective = "1p" if data.get("view") == "1p" else "3p"
	rig.tp_distance = clampf(float(data.get("distance",4.2)),2.2,9.0)
	var pos = data.get("checkpoint")
	if not data.get("spawn",true) and pos is Vector3 and pos.is_finite() and game._safe_exit(pos):
		pos.y = game._analytic_ground(pos.x,pos.z)
		checkpoint = pos
		at_spawn = false
		heading = float(data.get("yaw",0))
		if not is_finite(heading): heading = 0.0
		rig.reset_pose(checkpoint,heading,-.18 if rig.perspective == "3p" else 0.0)
		game.companion_pos = checkpoint + Vector3(1.8,0,1.4)
	var outfit := clampi(int(data.get("hero",1)),0,CharacterVisual.HERO_NAMES.size()-1)
	if outfit != game.player_hero.variant_idx: game.player_hero.set_variant(outfit)
	game.companion_enabled = bool(data.get("companion",true))
	game.companion_hero.visible = game.companion_enabled
	game.autumn_season = bool(data.get("autumn",false))
	game.hud.refresh_season(game.autumn_season)
	game.wet_rain = bool(data.get("rain",false))
	game.rain_particles.emitting = game.wet_rain
	game.rpg.clock_hours = clampf(float(data.get("time",10.5)),0,24)
	game.rpg.clock_flowing = bool(data.get("flow",false))
	game.perf.compat_fast_mode = bool(data.get("compat",false))
	game.perf.set_fps_cap(int(data.get("fps",1)))
	game._apply_lighting(int(data.get("lighting",0)))
	game._apply_quality(clampi(int(data.get("quality",game.quality_idx)),0,2))
	var m: GtaMissions = game.missions
	m.best_race_sec = clampf(float(data.get("best",9999.0)),0.01,9999.0)
	m.walk_step = clampi(int(data.get("walk_step",0)),0,2)
	m.walk_done = bool(data.get("walk_done",false))
	var marker = data.get("marker")
	if marker is Vector3 and marker.is_finite() and game._is_inside_campus(marker.x,marker.z):
		m.custom_gps_active = true
		m.custom_gps_target = marker
	if data.get("tracked",0) in [3,7,8]: m.mission_id = int(data.tracked)
	status = "保存于 " + str(data.get("saved",""))
	has_save = true
