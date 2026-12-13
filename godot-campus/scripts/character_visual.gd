extends Node3D
class_name CharacterVisual

## Switchable High-Precision Stylized-Realistic 3D Character Controller (v5.0.0).
## Supports:
##   0 = "蓝光冬装少女" (res://assets/hero_languang_girl.glb — glasses + navy/white/gold winter jacket)
##   1 = "JK水手喵宝少女" (res://assets/hero_jk_girl.glb — sailor collar double crimson stripes + Hachiware cat charm)
##   2 = "经典校园漫游者" (procedural articulated StudentAvatar fallback)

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


func setup_hero(idx: int, companion_mode: bool = false) -> void:
	is_companion = companion_mode
	set_variant(idx)
	_ensure_contact_shadow()


func _ensure_contact_shadow() -> void:
	if find_child("HeroContactShadow", false, false) != null:
		return
	var disc := MeshInstance3D.new()
	disc.name = "HeroContactShadow"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.38
	cm.height = 0.015
	disc.mesh = cm
	disc.position = Vector3(0.0, 0.015, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.05, 0.07, 0.38)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	add_child(disc)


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


func _clear_visual() -> void:
	if current_root and is_instance_valid(current_root):
		current_root.queue_free()
	current_root = null
	classic_avatar = null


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
