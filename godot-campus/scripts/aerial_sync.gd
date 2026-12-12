extends Control
class_name AerialSync

## Manages 21-shot / 5,143-frame pixel-locked aerial track playback (F)
## AND Real Aerial Footage Split-Screen Wipe Comparison (O key + , / . slider).

var aerial_shots: Array = []
var shot_idx: int = 0
var frame_idx: int = 0
var playing: bool = false
var accum: float = 0.0
var uniform_scale: float = 1.0694548813045577

# Split-screen wipe comparison overlay
var wipe_enabled: bool = false
var wipe_ratio: float = 0.50
var ref_textures: Dictionary = {}
var current_ref_key: String = ""

var wipe_clip: Control
var wipe_img: TextureRect
var wipe_divider: ColorRect
var badge_left: Label
var badge_right: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	var t := Theme.new()
	t.default_font = cjk_font
	t.default_font_size = 15
	theme = t

	wipe_clip = Control.new()
	wipe_clip.clip_contents = true
	wipe_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wipe_clip)

	wipe_img = TextureRect.new()
	wipe_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wipe_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wipe_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wipe_clip.add_child(wipe_img)

	wipe_divider = ColorRect.new()
	wipe_divider.color = Color(1.0, 0.92, 0.35, 0.95)
	wipe_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wipe_divider)

	badge_left = Label.new()
	badge_left.text = "实拍航拍原片"
	badge_left.position = Vector2(20, 74)
	badge_left.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45))
	add_child(badge_left)

	badge_right = Label.new()
	badge_right.text = "3D 实时渲染"
	badge_right.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0))
	add_child(badge_right)

	for key in ["v1_main", "v2_oblique", "v3_avenue", "v3_campus"]:
		var p := "res://data/aerial_refs/ref_%s.webp" % key
		if ResourceLoader.exists(p):
			ref_textures[key] = load(p)


func setup(shots: Array, p_uniform_scale: float) -> void:
	aerial_shots = shots
	uniform_scale = p_uniform_scale
	if aerial_shots.size() > 0:
		shot_idx = aerial_shots.size() - 1


func toggle_wipe() -> bool:
	wipe_enabled = not wipe_enabled
	visible = wipe_enabled
	if wipe_enabled:
		_refresh_wipe_layout()
	return wipe_enabled


func set_wipe_visible(v: bool) -> void:
	wipe_enabled = v
	visible = v
	if v:
		_refresh_wipe_layout()


func adjust_wipe(delta: float) -> void:
	wipe_ratio = clampf(wipe_ratio + delta, 0.08, 0.92)
	_refresh_wipe_layout()


func _pick_best_ref_and_snap() -> void:
	# Choose nearest real aerial reference frame & lock camera to its exact time if matching shot is selected
	if aerial_shots.is_empty():
		return
	var sh: Dictionary = aerial_shots[shot_idx]
	var src: int = int(sh.get("source", 3))
	var lbl: String = String(sh.get("label", ""))
	var target_key := "v3_campus"
	var target_t: float = 31.4
	if src == 1:
		target_key = "v1_main"
		target_t = 7.5
		shot_idx = mini(1, aerial_shots.size() - 1)
	elif src == 2:
		target_key = "v2_oblique"
		target_t = 33.1
		shot_idx = mini(11, aerial_shots.size() - 1)
	elif lbl.contains("林荫"):
		target_key = "v3_avenue"
		target_t = 5.5
	else:
		target_key = "v3_campus"
		target_t = 31.4
		shot_idx = aerial_shots.size() - 1

	var cur_sh: Dictionary = aerial_shots[shot_idx]
	var pts: Array = cur_sh["pts"]
	var best_i := 0
	var best_d := 1e9
	for i in range(pts.size()):
		var d := absf(float(pts[i]) - target_t)
		if d < best_d:
			best_d = d
			best_i = i
	frame_idx = best_i
	playing = false
	current_ref_key = target_key
	if ref_textures.has(target_key):
		wipe_img.texture = ref_textures[target_key]


func snap_to_wipe_keyframe(camera: Camera3D) -> String:
	_pick_best_ref_and_snap()
	_refresh_wipe_layout()
	return apply_frame(camera)


func step_playback(dt: float, camera: Camera3D) -> String:
	if aerial_shots.is_empty():
		return ""
	if playing:
		var sh: Dictionary = aerial_shots[shot_idx]
		var poses: Array = sh["pose"]
		accum += dt * 30.0
		if accum >= 1.0:
			var adv := int(accum)
			accum -= float(adv)
			frame_idx += adv
			if frame_idx >= poses.size():
				shot_idx = (shot_idx + 1) % aerial_shots.size()
				frame_idx = 0
	return apply_frame(camera)


func apply_frame(camera: Camera3D) -> String:
	if aerial_shots.is_empty():
		return ""
	var sh: Dictionary = aerial_shots[shot_idx]
	var poses: Array = sh["pose"]
	frame_idx = clampi(frame_idx, 0, poses.size() - 1)
	var q: Array = poses[frame_idx]

	var axis := Vector3(float(q[0]), float(q[1]), float(q[2]))
	var ang := axis.length()
	var R := Basis.IDENTITY if ang < 1e-8 else Basis(axis / ang, ang)
	var t_vec := Vector3(float(q[3]) * uniform_scale, float(q[4]) * uniform_scale, float(q[5]) * uniform_scale)
	var m_inv := Transform3D(R, t_vec).affine_inverse()
	var flip := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))

	camera.global_transform = Transform3D(m_inv.basis * flip, m_inv.origin)
	camera.fov = rad_to_deg(2.0 * atan(225.0 / float(q[6])))

	# Auto-update matching real reference keyframe for current video source
	var src: int = int(sh.get("source", 3))
	var key := "v1_main" if src == 1 else ("v2_oblique" if src == 2 else ("v3_avenue" if String(sh.get("label", "")).contains("林荫") else "v3_campus"))
	if key != current_ref_key and ref_textures.has(key):
		current_ref_key = key
		wipe_img.texture = ref_textures[key]

	var pts: Array = sh["pts"]
	return "航拍校验 V%d · %s · %.2fs (帧 %d/%d) · [Space播停 [/]切镜 ←/→单步 O卷帘对比 ,/.滑线]" % [
		src, String(sh["label"]), float(pts[frame_idx]), frame_idx + 1, poses.size()
	]


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and wipe_enabled:
		_refresh_wipe_layout()


func _refresh_wipe_layout() -> void:
	var vp := get_viewport_rect().size
	var split_x := vp.x * wipe_ratio
	wipe_clip.position = Vector2.ZERO
	wipe_clip.size = Vector2(split_x, vp.y)
	wipe_img.position = Vector2.ZERO
	wipe_img.size = vp
	wipe_divider.position = Vector2(split_x - 2.0, 0.0)
	wipe_divider.size = Vector2(4.0, vp.y)
	badge_right.position = Vector2(minf(vp.x - 130.0, split_x + 14.0), 74.0)
