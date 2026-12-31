extends Node3D
class_name StudentAvatar

## Articulated 蓝光中学 LGZX autumn/winter uniform 3D student character for Third-Person roaming.
## Matched to Douyin footage: dark-navy zip track jacket, wide crisp white chest/shoulder yoke,
## gold shoulder pipings, center silver zipper, school crest patch, and dark trousers.

var body_root: Node3D
var hips: Node3D
var torso: Node3D
var head_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_hip: Node3D
var right_hip: Node3D
var left_knee: Node3D
var right_knee: Node3D

var facing_yaw: float = 0.0
var stride_phase: float = 0.0


func _ready() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var mat_skin := _mat(Color(0.92, 0.78, 0.67), 0.65)
	var mat_hair := _mat(Color(0.09, 0.10, 0.12), 0.72)
	var mat_navy := _mat(Color(0.10, 0.14, 0.23), 0.78)
	var mat_white := _mat(Color(0.93, 0.94, 0.96), 0.72)
	var mat_gold := _mat(Color(0.90, 0.70, 0.18), 0.60)
	var mat_zip := _mat(Color(0.76, 0.79, 0.84), 0.32, 0.55)
	var mat_crest := _mat(Color(0.16, 0.44, 0.76), 0.50)
	var mat_pants := _mat(Color(0.08, 0.11, 0.18), 0.84)
	var mat_shoe := _mat(Color(0.14, 0.16, 0.20), 0.68)
	var mat_bag := _mat(Color(0.13, 0.15, 0.19), 0.78)

	# Hips
	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.88, 0.0)
	body_root.add_child(hips)
	hips.add_child(_box(Vector3(0.32, 0.14, 0.21), Vector3.ZERO, mat_pants))

	# Torso (navy sport jacket + crisp white chest/shoulder yoke + silver front zip + LGZX crest + backpack)
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.07, 0.0)
	hips.add_child(torso)
	torso.add_child(_box(Vector3(0.38, 0.34, 0.22), Vector3(0.0, 0.17, 0.0), mat_navy))
	torso.add_child(_box(Vector3(0.386, 0.16, 0.226), Vector3(0.0, 0.41, 0.0), mat_white))
	torso.add_child(_box(Vector3(0.042, 0.165, 0.232), Vector3(-0.174, 0.41, 0.0), mat_gold))
	torso.add_child(_box(Vector3(0.042, 0.165, 0.232), Vector3(0.174, 0.41, 0.0), mat_gold))
	# Front center zipper + blue school crest badge on left chest
	torso.add_child(_box(Vector3(0.016, 0.48, 0.014), Vector3(0.0, 0.25, -0.114), mat_zip))
	torso.add_child(_box(Vector3(0.055, 0.055, 0.012), Vector3(-0.095, 0.36, -0.116), mat_crest))
	torso.add_child(_cyl(0.085, 0.095, 0.075, Vector3(0.0, 0.50, 0.0), mat_navy))

	# Backpack on +Z back
	torso.add_child(_box(Vector3(0.26, 0.32, 0.13), Vector3(0.0, 0.20, 0.165), mat_bag))
	torso.add_child(_box(Vector3(0.21, 0.13, 0.04), Vector3(0.0, 0.11, 0.235), mat_white))

	# Head & hair
	head_node = Node3D.new()
	head_node.position = Vector3(0.0, 0.54, 0.0)
	torso.add_child(head_node)
	head_node.add_child(_cyl(0.052, 0.058, 0.09, Vector3(0.0, 0.03, 0.0), mat_skin))
	head_node.add_child(_sphere(0.115, Vector3(0.0, 0.145, 0.0), Vector3(0.95, 1.06, 1.0), mat_skin))
	head_node.add_child(_sphere(0.122, Vector3(0.0, 0.165, 0.015), Vector3(1.0, 0.92, 1.02), mat_hair))
	head_node.add_child(_box(Vector3(0.20, 0.12, 0.11), Vector3(0.0, 0.11, 0.065), mat_hair))

	# Arms
	left_arm = _build_arm(-1.0, mat_white, mat_gold, mat_navy, mat_skin)
	right_arm = _build_arm(1.0, mat_white, mat_gold, mat_navy, mat_skin)
	torso.add_child(left_arm)
	torso.add_child(right_arm)

	# Legs
	var l := _build_leg(-1.0, mat_pants, mat_shoe, mat_white)
	left_hip = l[0]
	left_knee = l[1]
	var r := _build_leg(1.0, mat_pants, mat_shoe, mat_white)
	right_hip = r[0]
	right_knee = r[1]
	hips.add_child(left_hip)
	hips.add_child(right_hip)


func _build_arm(side: float, mat_white: Material, mat_gold: Material, mat_navy: Material, mat_skin: Material) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.position = Vector3(side * 0.235, 0.44, 0.0)
	shoulder.add_child(_box(Vector3(0.105, 0.13, 0.11), Vector3(0.0, -0.05, 0.0), mat_white))
	shoulder.add_child(_box(Vector3(0.108, 0.045, 0.113), Vector3(0.0, -0.13, 0.0), mat_gold))
	shoulder.add_child(_box(Vector3(0.095, 0.275, 0.10), Vector3(0.0, -0.285, 0.0), mat_navy))
	shoulder.add_child(_sphere(0.045, Vector3(0.0, -0.45, 0.0), Vector3.ONE, mat_skin))
	return shoulder


func _build_leg(side: float, mat_pants: Material, mat_shoe: Material, mat_white: Material) -> Array:
	var hip := Node3D.new()
	hip.position = Vector3(side * 0.10, -0.04, 0.0)
	hip.add_child(_box(Vector3(0.135, 0.42, 0.145), Vector3(0.0, -0.21, 0.0), mat_pants))
	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.42, 0.0)
	hip.add_child(knee)
	knee.add_child(_box(Vector3(0.115, 0.38, 0.125), Vector3(0.0, -0.19, 0.0), mat_pants))
	knee.add_child(_box(Vector3(0.115, 0.075, 0.22), Vector3(0.0, -0.39, -0.035), mat_shoe))
	knee.add_child(_box(Vector3(0.12, 0.028, 0.23), Vector3(0.0, -0.425, -0.035), mat_white))
	return [hip, knee]


func _mat(col: Color, rough: float, met: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	return mi


func _sphere(rad: float, pos: Vector3, sc: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 14
	sm.rings = 10
	mi.mesh = sm
	mi.position = pos
	mi.scale = sc
	mi.material_override = mat
	return mi


func update_pose(dt: float, world_pos: Vector3, target_yaw: float, speed: float, sprinting: bool, on_ground: bool, fly_mode: bool) -> void:
	if not visible:
		return
	global_position = Vector3(world_pos.x, world_pos.y - (1.5 if fly_mode else 0.0), world_pos.z)
	update_motion(dt, speed, on_ground, target_yaw, sprinting, fly_mode)


# A child of CharacterVisual inherits world position and yaw; do not move its parent.
func update_motion(dt: float, speed: float, on_ground: bool, target_yaw: float, sprinting: bool, fly_mode: bool = false) -> void:
	var diff := wrapf(target_yaw - facing_yaw, -PI, PI)
	facing_yaw += diff * minf(1.0, dt * 12.0)
	body_root.rotation.y = facing_yaw

	var now := Time.get_ticks_msec() * 0.001

	if fly_mode:
		hips.position.y = 0.88 + sin(now * 2.5) * 0.05
		torso.rotation.x = 0.22
		left_arm.rotation = Vector3(-0.35, 0.0, 0.22)
		right_arm.rotation = Vector3(-0.35, 0.0, -0.22)
		left_hip.rotation.x = -0.18
		right_hip.rotation.x = 0.12
		left_knee.rotation.x = 0.35
		right_knee.rotation.x = 0.25
		return

	if not on_ground:
		hips.position.y = 0.90
		torso.rotation.x = 0.08
		left_arm.rotation = Vector3(-0.65, 0.0, 0.15)
		right_arm.rotation = Vector3(-0.65, 0.0, -0.15)
		left_hip.rotation.x = 0.45
		right_hip.rotation.x = -0.25
		left_knee.rotation.x = 0.55
		right_knee.rotation.x = 0.40
		return

	left_arm.rotation.z = 0.04
	right_arm.rotation.z = -0.04

	if speed > 0.15:
		var freq := 11.8 if sprinting else 7.8
		var amp := 0.82 if sprinting else 0.48
		stride_phase += dt * freq
		var s := sin(stride_phase)
		var c := cos(stride_phase)
		hips.position.y = 0.88 + absf(c) * (0.055 if sprinting else 0.028)
		torso.rotation.x = 0.14 if sprinting else 0.05
		torso.rotation.y = s * 0.08
		left_hip.rotation.x = s * amp
		right_hip.rotation.x = -s * amp
		left_knee.rotation.x = maxf(0.0, -c * amp * 1.1)
		right_knee.rotation.x = maxf(0.0, c * amp * 1.1)
		left_arm.rotation.x = -s * amp * 0.85
		right_arm.rotation.x = s * amp * 0.85
	else:
		hips.position.y = 0.88 + sin(now * 2.2) * 0.008
		torso.rotation.x = 0.0
		torso.rotation.y = 0.0
		var damp := minf(1.0, dt * 10.0)
		left_hip.rotation.x = lerpf(left_hip.rotation.x, 0.0, damp)
		right_hip.rotation.x = lerpf(right_hip.rotation.x, 0.0, damp)
		left_knee.rotation.x = lerpf(left_knee.rotation.x, 0.0, damp)
		right_knee.rotation.x = lerpf(right_knee.rotation.x, 0.0, damp)
		left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, damp)
		right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.0, damp)
