extends Node3D
class_name CharacterVisual

## Uniform variants 0/2 use skinned joints. Older GLBs retain their part-node animation.

const HERO_NAMES := ["蓝光冬装校服少女", "JK水手服喵宝少女", "蓝光冬装运动男生", "汤米 · 罪城夏威夷花衬衫", "经典校园漫游者"]
const HERO_PATHS := [
	"res://assets/hero_languang_girl.glb",
	"res://assets/hero_jk_girl.glb",
	"res://assets/hero_boy_uniform.glb",
	"res://assets/hero_vice_tommy.glb",
	""
]

var variant_idx: int = 0
var stride_phase: float = 0.0
var is_companion: bool = false

var current_root: Node3D
var part_torso: Node3D
var part_head: Node3D
var part_hair_back: Node3D
var part_arm_l: Node3D
var part_arm_r: Node3D
var part_leg_l: Node3D
var part_leg_r: Node3D
var part_skirt: Node3D
var classic_avatar: StudentAvatar

var _base_torso_pos := Vector3(0.0, 0.86, 0.0)

# Applied in the imported joint's rest frame; Blender bones do not all face the same axis.
const STUDENT_JOINTS := [&"Hips", &"Torso", &"Head", &"HairBack", &"ArmL", &"ArmR", &"ForearmL", &"ForearmR", &"LegL", &"LegR", &"ShinL", &"ShinR", &"FootL", &"FootR"]
var _rig: Skeleton3D
var _joints: Dictionary = {}
var _parent_axes: Dictionary = {}
var _rest_axes: Dictionary = {}
var _activity := ""
var _motion := 0.0
var _run_mix := 0.0
var _idle_phase := 0.0
var _sit_mix := 0.0
var _contact_shadow: MeshInstance3D

static var _rim_shader: Shader = null
static var _rim_shader_checked: bool = false


static func _get_rim_shader() -> Shader:
	if not _rim_shader_checked:
		_rim_shader_checked = true
		if ResourceLoader.exists("res://shaders/character_rim.gdshader"):
			_rim_shader = load("res://shaders/character_rim.gdshader")
	return _rim_shader


func setup_hero(idx: int, companion_mode: bool = false) -> void:
	is_companion = companion_mode
	set_variant(idx)
	_ensure_contact_shadow()


func _ensure_contact_shadow() -> void:
	var existing := find_child("HeroContactShadow", false, false) as MeshInstance3D
	if existing != null:
		_contact_shadow = existing
		return
	var disc := MeshInstance3D.new()
	disc.name = "HeroContactShadow"
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(0.86, 0.60)
	disc.mesh = footprint
	disc.position = Vector3(0.0, 0.012, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.30, 0.66, 1.0])
	fade.colors = PackedColorArray([Color(0.02, 0.025, 0.04, 0.52), Color(0.02, 0.025, 0.04, 0.34), Color(0.02, 0.025, 0.04, 0.10), Color(0, 0, 0, 0)])
	var mask := GradientTexture2D.new()
	mask.gradient = fade
	mask.fill = GradientTexture2D.FILL_RADIAL
	mask.fill_from = Vector2(0.5, 0.5)
	mask.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = mask
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	add_child(disc)
	_contact_shadow = disc


func cycle_variant() -> int:
	set_variant((variant_idx + 1) % HERO_NAMES.size())
	return variant_idx


func get_variant_name() -> String:
	return HERO_NAMES[variant_idx]


func set_variant(idx: int) -> void:
	variant_idx = posmod(idx, HERO_NAMES.size())
	_clear_visual()

	var path: String = HERO_PATHS[variant_idx]
	if not path.is_empty() and ResourceLoader.exists(path):
		var packed: Resource = load(path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			if inst is Node3D:
				current_root = inst as Node3D
				add_child(current_root)
				_polish_materials(current_root)
				_bind_student(current_root)
				_bind_parts(current_root)
				return

	# Fallback to articulated procedural StudentAvatar
	classic_avatar = StudentAvatar.new()
	add_child(classic_avatar)
	current_root = classic_avatar
	part_torso = null
	part_head = null
	part_hair_back = null
	part_arm_l = null
	part_arm_r = null
	part_leg_l = null
	part_leg_r = null
	part_skirt = null


func _polish_materials(node: Node) -> void:
	# Soften cloth/skin shading & apply sunlit warm rim shader on desktop/compat (BaseMaterial3D rim on Android).
	var is_android := OS.has_feature("android") or OS.get_name() == "Android"
	var rim_sh: Shader = null if is_android else _get_rim_shader()
	if node is MeshInstance3D and node.mesh != null:
		var mi := node as MeshInstance3D
		var low_name := mi.name.to_lower()
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var src := mat as BaseMaterial3D
			var mat_low := (src.resource_name + " " + low_name).to_lower()
			var is_hair := mat_low.contains("hair")
			var is_skin := mat_low.contains("skin") or mat_low.contains("face")
			var rough := clampf(src.roughness, 0.42, 0.58) if is_hair else (clampf(src.roughness, 0.62, 0.76) if is_skin else clampf(maxf(src.roughness, 0.76), 0.76, 0.90))
			var spec := 0.34 if is_hair else (0.18 if is_skin else 0.20)
			var is_transparent := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.albedo_color.a < 0.99
			var is_special := src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or src.emission_enabled

			if rim_sh != null and not is_transparent and not is_special:
				var sm := ShaderMaterial.new()
				sm.shader = rim_sh
				sm.set_shader_parameter("has_albedo", src.albedo_texture != null)
				if src.albedo_texture != null:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				sm.set_shader_parameter("albedo_tint", src.albedo_color)
				sm.set_shader_parameter("roughness_val", rough)
				sm.set_shader_parameter("metallic_val", src.metallic)
				sm.set_shader_parameter("specular_val", spec)
				sm.set_shader_parameter("rim_power", 2.6 if is_hair else (3.2 if is_skin else 2.8))
				sm.set_shader_parameter("rim_amount", 0.85 if is_hair else (0.55 if is_skin else 0.78))
				mi.set_surface_override_material(s, sm)
				continue

			var bm := src.duplicate() as BaseMaterial3D
			bm.roughness = rough
			bm.metallic_specular = spec
			bm.rim_enabled = true
			if is_skin:
				bm.rim = 0.34
				bm.rim_tint = 0.55
			else:
				bm.rim = 0.48
				bm.rim_tint = 0.65
			mi.set_surface_override_material(s, bm)
	for child in node.get_children():
		_polish_materials(child)


func _clear_visual() -> void:
	_rig = null
	_joints.clear()
	_parent_axes.clear()
	_rest_axes.clear()
	_motion = 0.0
	_run_mix = 0.0
	_sit_mix = 0.0
	if current_root and is_instance_valid(current_root):
		current_root.hide()
		current_root.queue_free()
	current_root = null
	classic_avatar = null


func _bind_student(body: Node3D) -> void:
	for skeleton: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		if skeleton.find_bone("ShinL") < 0:
			continue
		for joint in STUDENT_JOINTS:
			var index := skeleton.find_bone(joint)
			if index < 0:
				push_error("Incomplete student skeleton: " + str(joint))
				return
			var parent := skeleton.get_bone_parent(index)
			var axes := Basis.IDENTITY if parent < 0 else skeleton.get_bone_global_rest(parent).basis.orthonormalized()
			_joints[joint] = index
			_parent_axes[joint] = axes
			_rest_axes[joint] = skeleton.get_bone_rest(index).basis.orthonormalized()
		_rig = skeleton
		_idle_phase = fmod(float(get_instance_id() % 1000), TAU)
		return


func has_student_rig() -> bool:
	return is_instance_valid(_rig) and _joints.size() == STUDENT_JOINTS.size()


func set_activity(activity: String) -> void:
	_activity = activity


func _bend(joint: StringName, pitch: float, twist: float = 0.0, roll: float = 0.0) -> void:
	var axes: Basis = _parent_axes[joint]
	var rest: Basis = _rest_axes[joint]
	var rotation_delta := Basis.from_euler(Vector3(pitch, twist, roll))
	var local := axes.transposed() * rotation_delta * axes * rest
	_rig.set_bone_pose_rotation(_joints[joint], local.get_rotation_quaternion())


func _animate_student(dt: float, speed: float, grounded: bool) -> void:
	_idle_phase += dt * 2.2
	var seated := _activity == "sit" and grounded and speed < 0.1
	_sit_mix = move_toward(_sit_mix, 1.0 if seated else 0.0, dt * 3.0)
	_motion = move_toward(_motion, clampf(speed / 2.8, 0.0, 1.0) if grounded else 0.0, dt * 8.0)
	_run_mix = move_toward(_run_mix, clampf((speed - 3.1) / 3.3, 0.0, 1.0), dt * 6.0)
	stride_phase = fmod(stride_phase + dt * clampf(speed * 2.9, 0.0, 13.0), TAU)
	var breath := sin(_idle_phase)
	var cycle := sin(stride_phase) * _motion
	var stride := cycle * (0.50 + 0.31 * _run_mix)
	var air := 0.0 if grounded else 1.0
	var lift := absf(cos(stride_phase)) * _motion
	current_root.position.y = 0.004 * breath + lift * (0.025 + 0.035 * _run_mix) - _sit_mix * (0.38 if variant_idx == 0 else 0.41)
	_bend(&"Hips", 0, cycle * 0.065, 0.026 * cycle)
	_bend(&"Torso", -0.045 * _motion - 0.17 * _run_mix - 0.09 * _sit_mix, -0.16 * cycle)
	_bend(&"Head", 0.08 * _run_mix + 0.02 * breath, 0.09 * cycle + 0.09 * breath * (1.0 - _motion))
	_bend(&"HairBack", -0.06 - 0.2 * _motion - lift * 0.08 + 0.025 * breath)
	for left in [true, false]:
		var side := 1.0 if left else -1.0
		var swing := stride * side
		var flex := maxf(0.0, side * cos(stride_phase)) * _motion * (0.62 + 0.63 * _run_mix)
		var knee := flex + 0.41 * air + 1.52 * _sit_mix
		_bend(&"LegL" if left else &"LegR", swing + 0.34 * flex + air * (0.42 + side * 0.2) + 1.48 * _sit_mix)
		_bend(&"ShinL" if left else &"ShinR", -knee)
		_bend(&"FootL" if left else &"FootR", 0.34 * flex - 0.23 * swing + 0.04 * _sit_mix)
		_bend(&"ArmL" if left else &"ArmR", -swing * 0.86 + 0.31 * _sit_mix, 0.0, side * (0.065 + air * 0.45))
		_bend(&"ForearmL" if left else &"ForearmR", 0.12 + 0.7 * _run_mix + 0.24 * absf(swing) + 0.95 * _sit_mix + 0.04 * breath)


func _bind_parts(root_node: Node3D) -> void:
	part_torso = _find_node(root_node, "Torso")
	part_head = _find_node(root_node, "Head")
	part_hair_back = _find_node(root_node, "HairBack")
	part_arm_l = _find_node(root_node, "ArmL")
	part_arm_r = _find_node(root_node, "ArmR")
	part_leg_l = _find_node(root_node, "LegL")
	part_leg_r = _find_node(root_node, "LegR")
	part_skirt = _find_node(root_node, "Skirt")
	if part_torso:
		_base_torso_pos = part_torso.position


func _find_node(node: Node, target: String) -> Node3D:
	if node is Node3D and node.name == target:
		return node as Node3D
	for c in node.get_children():
		var found := _find_node(c, target)
		if found:
			return found
	return null


func update_pose(dt: float, speed: float, on_ground: bool, yaw_rot: float, first_person_hide: bool = false) -> void:
	rotation.y = yaw_rot
	visible = not first_person_hide
	if not visible:
		return
	if _contact_shadow and is_instance_valid(_contact_shadow):
		var sh_scale := 1.0 if on_ground else 0.76
		_contact_shadow.scale = Vector3(sh_scale, 1.0, sh_scale)

	if has_student_rig():
		_animate_student(dt, speed, on_ground)
		return
	if classic_avatar and is_instance_valid(classic_avatar):
		classic_avatar.update_motion(dt, speed, on_ground, 0.0, true)
		return

	var moving: bool = speed > 0.25 and on_ground
	if moving:
		stride_phase += dt * clampf(speed * 2.15, 4.0, 14.5)
	var swing: float = sin(stride_phase) * clampf(speed / 5.2, 0.0, 0.72) if moving else 0.0
	var bounce: float = absf(cos(stride_phase)) * 0.024 * clampf(speed / 5.5, 0.0, 1.0) if moving else 0.0
	var blend: float = minf(1.0, dt * 13.0)

	if not on_ground:
		swing = 0.28
		bounce = 0.03

	if part_leg_l:
		part_leg_l.rotation.x = lerpf(part_leg_l.rotation.x, swing, blend)
	if part_leg_r:
		part_leg_r.rotation.x = lerpf(part_leg_r.rotation.x, -swing, blend)
	if part_arm_l:
		part_arm_l.rotation.x = lerpf(part_arm_l.rotation.x, -swing * 0.78, blend)
		part_arm_l.rotation.z = lerpf(part_arm_l.rotation.z, 0.06, blend)
	if part_arm_r:
		part_arm_r.rotation.x = lerpf(part_arm_r.rotation.x, swing * 0.78, blend)
		part_arm_r.rotation.z = lerpf(part_arm_r.rotation.z, -0.06, blend)
	if part_torso:
		var breath: float = sin(Time.get_ticks_msec() * 0.0028) * 0.004
		part_torso.position.y = lerpf(part_torso.position.y, _base_torso_pos.y + bounce + breath, blend)
		part_torso.rotation.x = lerpf(part_torso.rotation.x, clampf(speed * 0.015, 0.0, 0.12), blend)
		# v5.0.1: shoulder/hip counter-rotation + gentle side sway (less stiff)
		part_torso.rotation.y = lerpf(part_torso.rotation.y, (sin(stride_phase) * 0.10 * clampf(speed / 5.0, 0.0, 1.0)) if moving else 0.0, blend)
		part_torso.rotation.z = lerpf(part_torso.rotation.z, (cos(stride_phase) * 0.035 * clampf(speed / 5.0, 0.0, 1.0)) if moving else 0.0, blend)
	if part_head:
		part_head.rotation.y = lerpf(part_head.rotation.y, (-sin(stride_phase) * 0.05 * clampf(speed / 5.0, 0.0, 1.0)) if moving else 0.0, blend)
		part_head.rotation.x = lerpf(part_head.rotation.x, absf(cos(stride_phase)) * 0.03 if moving else 0.0, blend)
	if part_hair_back:
		# Soft secondary motion: hair trails smoothly backwards proportional to run speed & bounce
		var hair_lag: float = clampf(speed * 0.042, 0.02, 0.36) + (absf(sin(stride_phase)) * 0.06 if moving else 0.0)
		var idle_breeze: float = sin(Time.get_ticks_msec() * 0.0021) * 0.03
		part_hair_back.rotation.x = lerpf(part_hair_back.rotation.x, -hair_lag + idle_breeze, minf(1.0, dt * 8.5))
	if part_skirt:
		part_skirt.rotation.x = lerpf(part_skirt.rotation.x, clampf(absf(swing) * 0.14, 0.0, 0.12), blend)
		part_skirt.rotation.z = lerpf(part_skirt.rotation.z, (sin(stride_phase) * 0.06 * clampf(speed / 5.0, 0.0, 1.0)) if moving else 0.0, blend)
