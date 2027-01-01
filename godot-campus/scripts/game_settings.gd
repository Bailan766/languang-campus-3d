extends RefCounted
class_name GameSettings

## v5.0.3: persistent user settings (UI scale + volumes), shared by
## campus_main (load/apply at startup), gta_menu_overlay (sliders),
## mobile_touch_hud (UI scale) and the audio players (bus assignment).
##
## Storage: ConfigFile at user://settings.cfg, section "settings".
##   ui_scale      float 0.7-1.5, default 1.0
##   master_volume float 0.0-1.0, default 1.0
##   music_volume  float 0.0-1.0, default 1.0  (radio / music bus)
##   sfx_volume    float 0.0-1.0, default 1.0  (sound effects bus)
##
## Audio routing: two runtime buses "Music" and "SFX" are created if absent
## and sent to "Master". Radio players use "Music", AudioManager players use
## "SFX", so the three sliders are independent and stack (master x music).
## A slider at 0 mutes its bus.

const CFG_PATH := "user://settings.cfg"
const SECTION := "settings"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

const DEFAULTS := {
	"ui_scale": 1.0,
	"motion_scale": 1.0,
	"master_volume": 1.0,
	"music_volume": 1.0,
	"sfx_volume": 1.0,
}


static func load_all() -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		for key in DEFAULTS.keys():
			out[key] = float(cfg.get_value(SECTION, key, DEFAULTS[key]))
	out["ui_scale"] = clampf(float(out["ui_scale"]), 0.7, 1.5)
	for key in ["motion_scale", "master_volume", "music_volume", "sfx_volume"]:
		out[key] = clampf(float(out[key]), 0.0, 1.0)
	return out


static func save_value(key: String, value: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)  # keep other keys; missing file is fine
	cfg.set_value(SECTION, key, value)
	cfg.save(CFG_PATH)


static func ensure_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


static func apply_volumes(master_v: float, music_v: float, sfx_v: float) -> void:
	ensure_buses()
	_set_bus_volume("Master", master_v)
	_set_bus_volume(MUSIC_BUS, music_v)
	_set_bus_volume(SFX_BUS, sfx_v)


static func _set_bus_volume(bus_name: String, linear_v: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var v: float = clampf(linear_v, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.001)
	if v > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(v))
