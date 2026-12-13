extends Node
class_name GtaRadio

## GTA San Andreas Style Campus FM Radio Receiver (v5.0.0).
## Stations:
##   0 = 电台关闭 (Radio OFF)
##   1 = FM 88.6  · 蓝光校园广播 (Warm Lo-Fi EP)
##   2 = FM 96.8  · 圣安地列斯律动 (West-Coast G-Funk Groove)
##   3 = FM 102.4 · 晚自习轻音乐 (Ambient Rhodes)
##   4 = FM 107.9 · 竞速电音电台 (118 BPM Synthwave)

signal station_changed(station_name: String)

const STATIONS := [
	{"name": "电台已关闭 (RADIO OFF)", "path": ""},
	{"name": "FM 88.6 · 蓝光校园广播", "path": "res://audio/radio_campus_lofi.wav"},
	{"name": "FM 96.8 · 圣安地列斯律动", "path": "res://audio/radio_sa_gfunk.wav"},
	{"name": "FM 102.4 · 晚自习轻音乐", "path": "res://audio/radio_night_study.wav"},
	{"name": "FM 107.9 · 竞速电音电台", "path": "res://audio/radio_synthwave.wav"},
	{"name": "FM 1986 · 罪恶都市 80s 合成器", "path": "res://audio/radio_vice_80s.wav"},
	{"name": "FM 99.2 · 迪拜超跑夜驾", "path": "res://audio/radio_veloce_night.wav"},
]

var station_idx: int = 0
var player: AudioStreamPlayer
var auto_tuned_once: bool = false


func _ready() -> void:
	# v5.0.3: radio routes to the "Music" bus (settings music slider);
	# the player's own -10 dB trim stays, master volume stacks on top.
	GameSettings.ensure_buses()
	player = AudioStreamPlayer.new()
	player.bus = GameSettings.MUSIC_BUS
	player.volume_db = -10.0
	add_child(player)


func auto_tune_on_enter_vehicle() -> void:
	if not auto_tuned_once and station_idx == 0:
		auto_tuned_once = true
		set_station(2)


func cycle_station() -> String:
	set_station((station_idx + 1) % STATIONS.size())
	return get_station_name()


func set_station(idx: int) -> void:
	station_idx = posmod(idx, STATIONS.size())
	if player:
		player.stop()
	var path: String = str(STATIONS[station_idx]["path"])
	if not path.is_empty() and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStreamWAV:
			var wav := res as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
			player.stream = wav
			player.play()
	station_changed.emit(get_station_name())


func get_station_name() -> String:
	return str(STATIONS[station_idx]["name"])
