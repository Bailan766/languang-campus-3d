extends Node
class_name AudioManager

## Adaptive surface footsteps + ambient wind/birds/rain + campus bell/door/basketball SFX.

var muted: bool = false
var _has_output := false
var step_players: Dictionary = {}
var sfx_players: Dictionary = {}
var amb_breeze: AudioStreamPlayer
var amb_birds: AudioStreamPlayer
var amb_rain: AudioStreamPlayer

var origin_px := Vector2(781.5, 655.0)
var m_per_px: float = 0.3208364643913673
var shelter := 0.0
var wetness_target: float = 0.0
var night_target: float = 0.0


func setup(p_origin: Vector2, p_m_per_px: float) -> void:
	# v5.0.3: all AudioManager players (footsteps, SFX, ambience) route to the
	# "SFX" bus so the settings SFX slider controls them; master stacks on top.
	GameSettings.ensure_buses()
	# Dummy has no output device. Configure the streams but avoid creating
	# looping playback objects that cannot drain on a short headless run.
	_has_output = AudioServer.get_driver_name() != "Dummy"
	origin_px = p_origin
	m_per_px = p_m_per_px

	for k in ["granite", "track", "grass", "asphalt", "indoor"]:
		var p := AudioStreamPlayer.new()
		p.stream = _load_wav("res://audio/step_%s.wav" % k)
		p.bus = GameSettings.SFX_BUS
		p.volume_db = -9.0
		add_child(p)
		step_players[k] = p

	for k in ["school_bell", "door_open", "ball_bounce", "ball_swish", "discover_chime", "siren_patrol", "nitro_whoosh", "cash_pickup"]:
		var p := AudioStreamPlayer.new()
		p.stream = _load_wav("res://audio/%s.wav" % k)
		p.bus = GameSettings.SFX_BUS
		p.volume_db = -6.0
		add_child(p)
		sfx_players[k] = p

	amb_breeze = _make_loop_player("res://audio/amb_breeze.wav", -18.0)
	amb_birds = _make_loop_player("res://audio/amb_birds.wav", -20.0)
	amb_rain = _make_loop_player("res://audio/amb_rain.wav", -60.0)


func _make_loop_player(path: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st := _load_wav(path)
	if st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * float(st.mix_rate))
	p.stream = st
	p.bus = GameSettings.SFX_BUS
	p.volume_db = vol_db
	add_child(p)
	if st != null and _has_output:
		p.play()
	return p


func _exit_tree() -> void:
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null


func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func set_environment_targets(wet: float, night: float) -> void:
	wetness_target = clampf(wet, 0.0, 1.0)
	night_target = clampf(night, 0.0, 1.0)


func update_ambience(dt: float, speed: float) -> void:
	if muted:
		if amb_breeze: amb_breeze.volume_db = -80.0
		if amb_birds: amb_birds.volume_db = -80.0
		if amb_rain: amb_rain.volume_db = -80.0
		return

	var breeze_db := -20.0 + clampf(speed / 12.0, 0.0, 1.0) * 6.0 + wetness_target * 3.0
	var birds_db := lerpf(-21.0, -48.0, clampf(wetness_target + night_target * 0.85, 0.0, 1.0))
	var rain_db := lerpf(-72.0, -13.0, wetness_target) - 12.0*shelter
	breeze_db -= 9.0*shelter
	birds_db -= 7.0*shelter

	if amb_breeze: amb_breeze.volume_db = lerpf(amb_breeze.volume_db, breeze_db, dt * 3.0)
	if amb_birds: amb_birds.volume_db = lerpf(amb_birds.volume_db, birds_db, dt * 3.0)
	if amb_rain: amb_rain.volume_db = lerpf(amb_rain.volume_db, rain_db, dt * 3.0)


func toggle_mute() -> bool:
	muted = not muted
	return muted


func classify_surface(world_pos: Vector3) -> String:
	var px := world_pos.x / m_per_px + origin_px.x
	var pz := world_pos.z / m_per_px + origin_px.y
	# Walkable rooms (Main Lobby or Classroom 101)
	if (px >= 762.0 and px <= 801.0 and pz >= 636.0 and pz <= 656.5) or \
	   (px >= 478.0 and px <= 513.0 and pz >= 758.0 and pz <= 789.5):
		return "indoor"
	# Athletic Track & Basketball Courts
	if (px >= 1190.0 and px <= 1525.0 and pz >= 135.0 and pz <= 765.0) or \
	   (px >= 1220.0 and px <= 1480.0 and pz >= 775.0 and pz <= 940.0):
		return "track"
	# Main Plaza & Building Courtyards
	if px >= 654.0 and px <= 915.0 and pz >= 658.0 and pz <= 1054.0:
		return "granite"
	# Avenue & Gate Roadway
	if (pz >= 1076.0 and pz <= 1138.0 and px >= 50.0 and px <= 1630.0) or \
	   (px >= 1475.0 and px <= 1635.0 and pz >= 980.0 and pz <= 1236.0):
		return "asphalt"
	# Rear Garden & Lawn Zones
	if (px >= 595.0 and px <= 975.0 and pz >= 130.0 and pz <= 420.0) or \
	   (px >= 120.0 and px <= 640.0 and pz >= 815.0 and pz <= 1065.0) or \
	   (px >= 925.0 and px <= 1450.0 and pz >= 815.0 and pz <= 1065.0):
		return "grass"
	return "granite"


func play_footstep(world_pos: Vector3, sprinting: bool, impact: float = 1.0) -> void:
	if muted or not _has_output:
		return
	var surf := classify_surface(world_pos)
	var p: AudioStreamPlayer = step_players.get(surf, null)
	if p == null or p.stream == null:
		return
	p.pitch_scale = randf_range(0.91, 1.12) * (1.06 if sprinting else 1.0)
	p.volume_db = -10.5 + clampf(impact, 0.3, 1.5) * 4.5 + (2.0 if sprinting else 0.0)
	p.play()


func play_sfx(sfx_name: String, vol_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not _has_output:
		return
	var p: AudioStreamPlayer = sfx_players.get(sfx_name, null)
	if p == null or p.stream == null:
		return
	p.pitch_scale = pitch
	p.volume_db = -6.0 + vol_offset_db
	p.play()
