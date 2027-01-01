class_name CharacterVisual
extends Node3D

## Uniform variants 0/2 use skinned joints. Older GLBs retain their part-node animation.

const HERO_NAMES := ["冬季校服", "水手服", "校队运动服", "印花衬衫", "轻装漫游"]
const HERO_PATHS := [
	"res://assets/hero_languang_girl.glb",
	"res://assets/hero_jk_girl.glb",
	"res://assets/hero_boy_uniform.glb",
	"res://assets/hero_vice_tommy.glb",
	""
]

# Applied in the imported joint's rest frame; Blender bones do not all face the same axis.
const STUDENT_JOINTS := [
	&"Hips", &"Torso", &"Head", &"HairBack", &"ArmL", &"ArmR", &"ForearmL", &"ForearmR",
	&"LegL", &"LegR", &"ShinL", &"ShinR", &"FootL", &"FootR"
]

static var _rim_shader: Shader = null
static var _rim_shader_checked: bool = false

const DEFAULT_PLAYER_VARIANT := 1 # Sailor uniform; preserve all existing menu IDs.
var variant_idx: int = DEFAULT_PLAYER_VARIANT
var stride_phase: float = 0.0
var is_companion: bool = false
# Explicitly enabled on the local player only. Never import a portrait into res://.
var allow_local_portrait := false
var using_local_portrait := false
const LOCAL_PORTRAIT := "user://hero_portrait_local.glb"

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
var _rig: Skeleton3D
var _joints: Dictionary = {}
var _parent_axes: Dictionary = {}
var _rest_axes: Dictionary = {}
var _activity := ""
var _motion := 0.0
var _run_mix := 0.0
var _idle_phase := 0.0
var _rhythm := 1.0
var _weight := 0.0
var _look := 0.0
var _social_look := 0.0
var _facing_initialized := false
var _blink := 0.0
var _face: ShaderMaterial
var _arm_rest := Vector2.ZERO
var _sit_mix := 0.0
var _contact_shadow: MeshInstance3D


static func _get_rim_shader() -> Shader:
	if not _rim_shader_checked:
		_rim_shader_checked = true
		if ResourceLoader.exists("res://shaders/character_rim.gdshader"):
			_rim_shader = load("res://shaders/character_rim.gdshader")
	return _rim_shader


func setup_hero(idx: int, companion_mode: bool = false) -> void:
	is_companion = companion_mode
	set_motion_seed(1 if companion_mode else 0)
	set_variant(idx)
	_ensure_contact_shadow()


# Stable across respawns, independent of frame rate and object allocation order.
func set_motion_seed(index: int) -> void:
	stride_phase = fposmod(index * 2.39996, TAU)
	_idle_phase = fposmod(1.27 + index * 3.88322, TAU)
	_rhythm = 1.0 + 0.055 * sin(index * 1.73)


func set_social_look(angle: float) -> void:
	_social_look = clampf(angle, -0.48, 0.48)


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
	fade.colors = PackedColorArray([
		Color(0.02, 0.025, 0.04, 0.52), Color(0.02, 0.025, 0.04, 0.34),
		Color(0.02, 0.025, 0.04, 0.10), Color(0, 0, 0, 0)
	])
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


func _local_model() -> Node3D:
	if not allow_local_portrait or is_companion or variant_idx != DEFAULT_PLAYER_VARIANT:
		return null
	if not FileAccess.file_exists(LOCAL_PORTRAIT):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(LOCAL_PORTRAIT, state) != OK:
		return null
	var model := doc.generate_scene(state)
	if model is Node3D:
		for skel: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
			var valid := true
			for joint in STUDENT_JOINTS:
				if skel.find_bone(joint) < 0:
					valid = false
					break
			if valid:
				return model as Node3D
	if model != null:
		model.free()
	return null


func set_variant(idx: int) -> void:
	variant_idx = posmod(idx, HERO_NAMES.size())
	_clear_visual()
	current_root = _local_model()
	using_local_portrait = current_root != null
	if using_local_portrait:
		add_child(current_root)
		_polish_materials(current_root)
		_bind_student(current_root)
		_bind_parts(current_root)
		return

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
	# Android keeps standard materials; the desktop shader also animates painted lids.
	var is_android := OS.has_feature("android") or OS.get_name() == "Android"
	var rim_sh: Shader = null if is_android else _get_rim_shader()
	if node is MeshInstance3D and node.mesh != null:
		var mi := node as MeshInstance3D
		var low_name := mi.name.to_lower()
		# Thin wisps and glasses project jagged stripes over the eyes. Keep the
		# crown, head and body casting, and all surfaces receiving world shadows.
		if low_name.begins_with("glasses") or low_name.begins_with("hair_fringe") or low_name.begins_with("fringe_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var src := mat as BaseMaterial3D
			var mat_low := (src.resource_name + " " + low_name).to_lower()
			var is_hair := mat_low.contains("hair")
			var is_face := mat_low.contains("face")
			var is_skin := is_face or mat_low.contains("skin")
			var rough := clampf(src.roughness, 0.76, 0.90)
			var spec := 0.20
			if is_skin:
				rough = 0.79
				spec = 0.12
			elif is_hair:
				rough = 0.65
				spec = 0.24
			if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.albedo_color.a < 0.99:
				continue
			if src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or src.emission_enabled:
				continue
			if rim_sh != null:
				var sm := ShaderMaterial.new()
				sm.shader = rim_sh
				sm.set_shader_parameter("has_albedo", src.albedo_texture != null)
				if src.albedo_texture != null:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				sm.set_shader_parameter("albedo_tint", src.albedo_color)
				sm.set_shader_parameter("roughness_val", rough)
				sm.set_shader_parameter("metallic_val", src.metallic)
				sm.set_shader_parameter("specular_val", spec)
				sm.set_shader_parameter("skin", is_skin)
				sm.set_shader_parameter("rim_amount", 0.0 if is_skin else (0.23 if is_hair else 0.14))
				if is_face and src.albedo_texture and src.albedo_texture.get_width() == 768:
					# Only the student complexion uses this planar eyelid projection.
					_face = sm
				mi.set_surface_override_material(s, sm)
				continue

			var bm := src.duplicate() as BaseMaterial3D
			bm.roughness = rough
			bm.metallic_specular = spec
			bm.rim_enabled = not is_skin
			bm.rim = 0.16 if is_hair else 0.10
			bm.rim_tint = 0.72
			mi.set_surface_override_material(s, bm)
	for child in node.get_children():
		_polish_materials(child)


func _clear_visual() -> void:
	_face = null
	_blink = 0.0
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
			var axes := Basis.IDENTITY
			if parent >= 0:
				axes = skeleton.get_bone_global_rest(parent).basis.orthonormalized()
			_joints[joint] = index
			_parent_axes[joint] = axes
			_rest_axes[joint] = skeleton.get_bone_rest(index).basis.orthonormalized()
		_rig = skeleton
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


# Shared timing for skinned, part-node and procedural variants. No tracking
# of the camera: the head settles between occasional looks down or to one side.
func _advance_motion(dt: float, speed: float, grounded: bool) -> void:
	_idle_phase += dt * 1.82 * _rhythm
	var seated := _activity == "sit" and grounded and speed < 0.1
	_sit_mix = move_toward(_sit_mix, 1.0 if seated else 0.0, dt * 3.0)
	var pace := speed if grounded and not seated else 0.0
	_motion = move_toward(_motion, clampf(pace / 1.42, 0.0, 1.0), dt * 5.5)
	_run_mix = move_toward(_run_mix, smoothstep(2.9, 6.2, pace), dt * 4.0)
	var cadence := minf(pace * 4.4, 3.1 + pace * 1.84)
	stride_phase = fposmod(stride_phase + dt * minf(cadence, 13.0) * _rhythm, TAU)
	var rest := (1.0 - _motion) * (1.0 - _sit_mix)
	_weight = 0.022 * sin(_idle_phase * 0.42) * rest - 0.019 * cos(stride_phase) * _motion
	var glance := smoothstep(0.52, 0.94, sin(_idle_phase * 0.63))
	var gaze := glance * sin(_idle_phase * 0.32) * (0.26 - 0.15 * _motion)
	_look = lerpf(_look, gaze + _social_look, 1.0 - exp(-dt * 6.0))
	if _face:
		var blink := StudentAvatar.blink_amount(_idle_phase)
		if blink != _blink:
			_face.set_shader_parameter("blink", blink)
		_blink = blink


func _animate_student(speed: float, grounded: bool) -> void:
	var breath := sin(_idle_phase)
	var cycle := sin(stride_phase) * _motion
	var swing := cycle * (0.39 + 0.11 * clampf(speed / 2.8, 0.0, 1.0) + 0.24 * _run_mix)
	var air := 0.0 if grounded else 1.0
	var rest := (1.0 - _motion) * (1.0 - _sit_mix) * (1.0 - air)
	var shift := _weight * (1.0 - air)
	# Lower the pelvis as the support leg reaches out; lifting the whole rig
	# here instead leaves both soles floating at heel strike.
	var drop := (1.0 - cos(swing)) * (0.69 - 0.23 * _run_mix)
	current_root.position.x = shift
	current_root.position.y = -drop
	current_root.position.y -= _sit_mix * (0.38 if variant_idx == 0 else 0.41)
	var lean := -0.018 - 0.045 * _motion - 0.16 * _run_mix - 0.10 * _sit_mix
	var twist := -0.14 * cycle + 0.20 * _look
	_bend(&"Hips", 0.0, 0.065 * cycle, -0.48 * shift)
	_bend(&"Torso", lean + 0.008 * breath, twist, -0.65 * shift)
	var nod := smoothstep(0.5, 1.0, cos(_idle_phase * 0.79))
	_bend(&"Head", -0.62 * lean - nod * (0.04 + 0.15 * _sit_mix),
		_look - twist - 0.05 * cycle, 0.85 * shift - 0.07 * _look)
	if using_local_portrait:
		# The low tails rest behind both shoulders, with little clearance at the collar.
		# Counter the neck turn and limit swing to avoid sweeping through the collar.
		var sway := sin(stride_phase - .65) * _motion
		_bend(&"HairBack", .008 * breath + .018 * sway, -.83 * _look + .036 * sway)
	else:
		_bend(&"HairBack", -0.04 - 0.13 * _motion - 0.08 * _run_mix + 0.017 * breath, -0.12 * _look)
	for left in [true, false]:
		var side := 1.0 if left else -1.0
		var reach := swing * side + rest * (0.04 + 0.055 * side)
		var recovery := maxf(0.0, side * cos(stride_phase + 0.18))
		var flex := recovery * recovery * _motion * (0.65 + 0.65 * _run_mix)
		var knee := 0.075 * rest + flex + 0.50 * air + 1.52 * _sit_mix
		var thigh := reach + 0.46 * flex + air * (0.42 + side * 0.20) + 1.48 * _sit_mix
		_bend(&"LegL" if left else &"LegR", thigh, -0.06 * side * rest, -shift)
		_bend(&"ShinL" if left else &"ShinR", -knee)
		_bend(&"FootL" if left else &"FootR", knee - thigh + 0.24 * reach - 0.20 * flex)
		var arm := -side * (swing * 0.73 - 0.045 * cos(stride_phase) * _motion)
		arm += -0.055 + 0.035 * side * rest + 0.71 * _sit_mix
		_bend(&"ArmL" if left else &"ArmR", arm, 0.0, side * (0.055 + air * 0.40 + 0.012 * breath))
		var elbow := 0.17 + 0.74 * _run_mix + 0.26 * arm + 0.025 * breath + 0.94 * _sit_mix
		_bend(&"ForearmL" if left else &"ForearmR", elbow)


func _bind_parts(root_node: Node3D) -> void:
	part_torso = _find_node(root_node, "Torso")
	part_head = _find_node(root_node, "Head")
	part_hair_back = _find_node(root_node, "HairBack")
	part_arm_l = _find_node(root_node, "ArmL")
	part_arm_r = _find_node(root_node, "ArmR")
	part_leg_l = _find_node(root_node, "LegL")
	part_leg_r = _find_node(root_node, "LegR")
	part_skirt = _find_node(root_node, "Skirt")
	if part_arm_l and part_arm_r:
		_arm_rest = Vector2(part_arm_l.rotation.z, part_arm_r.rotation.z)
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


func update_pose(dt: float, speed: float, on_ground: bool, yaw_rot: float,
		first_person_hide: bool = false) -> void:
	# The input rig changes direction immediately. Ease only the visible player,
	# never the camera, collision heading or already-steered patrols.
	if _facing_initialized and not is_companion and not first_person_hide:
		rotation.y = rotate_toward(rotation.y, yaw_rot, 12.0 * dt)
	else:
		rotation.y = yaw_rot
	_facing_initialized = not first_person_hide
	visible = not first_person_hide
	if not visible:
		return
	if _contact_shadow and is_instance_valid(_contact_shadow):
		var sh_scale := 1.0 if on_ground else 0.76
		_contact_shadow.scale = Vector3(sh_scale, 1.0, sh_scale)

	_advance_motion(dt, speed, on_ground)
	if has_student_rig():
		_animate_student(speed, on_ground)
	elif classic_avatar:
		classic_avatar.stride_phase = stride_phase
		classic_avatar.apply_gait(_motion, _run_mix, _idle_phase, _look, _sit_mix, on_ground)
	else:
		_animate_parts(dt, on_ground)


func _animate_parts(dt: float, grounded: bool) -> void:
	var cycle := sin(stride_phase) * _motion
	var swing := cycle * (0.39 + 0.24 * _run_mix) if grounded else 0.28
	var blend := 1.0 - exp(-dt * 18.0)
	var breath := sin(_idle_phase)
	var lean := -0.02 - 0.04 * _motion - 0.11 * _run_mix
	current_root.position.x = _weight
	current_root.position.y = -0.56 * (1.0 - cos(swing)) if grounded else 0.0
	if part_leg_l:
		part_leg_l.rotation.x = lerpf(part_leg_l.rotation.x, swing + 0.035, blend)
	if part_leg_r:
		part_leg_r.rotation.x = lerpf(part_leg_r.rotation.x, -swing - 0.035, blend)
	if part_arm_l:
		part_arm_l.rotation.x = lerpf(part_arm_l.rotation.x, 0.085 - swing * 0.75, blend)
		part_arm_l.rotation.z = _arm_rest.x + 0.045 + 0.01 * breath
	if part_arm_r:
		part_arm_r.rotation.x = lerpf(part_arm_r.rotation.x, 0.04 + swing * 0.75, blend)
		part_arm_r.rotation.z = _arm_rest.y - 0.045 - 0.01 * breath
	if part_torso:
		part_torso.position.y = _base_torso_pos.y + 0.003 * breath
		part_torso.rotation = Vector3(lean, -0.09 * cycle, -_weight)
	if part_head:
		part_head.rotation = Vector3(-0.62 * lean + 0.012 * breath, _look + 0.07 * cycle, _weight)
	if part_hair_back:
		var lag := -0.04 - 0.11 * _motion - 0.15 * _run_mix + 0.022 * breath
		part_hair_back.rotation.x = lerpf(part_hair_back.rotation.x, lag, 1.0 - exp(-dt * 8.5))
	if part_skirt:
		part_skirt.rotation.x = absf(swing) * 0.14
		part_skirt.rotation.z = 0.035 * cycle
