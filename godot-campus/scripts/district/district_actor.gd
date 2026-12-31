extends CharacterBody3D

var driving := false
var player_controlled := true
var speed := 0.0
var steering := 0.0
var yaw := 0.0
var camera_yaw := 0.0
var camera_pitch := -0.12
var stamina := 100.0
var sprinting := false
var visual: Node3D
var wheels: Array[Node3D] = []
signal hard_collision(impact: float)

func setup(is_vehicle: bool, color: Color = Color("6d7e87")) -> void:
	driving = is_vehicle
	name = "DeliveryVehicle" if driving else "Player"
	collision_layer = 2 if driving else 4
	collision_mask = 1 | 2 | 4
	var shape := CollisionShape3D.new()
	if driving:
		var vehicle_shape := BoxShape3D.new()
		vehicle_shape.size = Vector3(1.7, 1.7, 3.8)
		shape.shape = vehicle_shape
		shape.position.y = 0.85
		floor_snap_length = 0.5
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.3
		capsule.height = 1.75
		shape.shape = capsule
		shape.position.y = 0.9
		floor_snap_length = 0.35
	add_child(shape)
	visual = Node3D.new()
	add_child(visual)
	if DisplayServer.get_name() == "headless":
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	if driving:
		_make_vehicle_placeholder(material)
	else:
		var mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.25
		capsule.height = 1.7
		mesh.mesh = capsule
		mesh.position.y = 0.87
		mesh.material_override = material
		visual.add_child(mesh)

func _make_vehicle_placeholder(material: Material) -> void:
	# Collision and driving proxy only; this is explicitly not a finished vehicle asset.
	_box(Vector3(1.7, 0.55, 3.8), Vector3(0, 0.78, 0), material)
	_box(Vector3(1.4, 0.75, 1.9), Vector3(0, 1.35, 0.2), material)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("304650")
	glass.roughness = 0.24
	_box(Vector3(1.28, 0.5, 0.04), Vector3(0, 1.4, -0.77), glass)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("25282a")
	rubber.roughness = 0.98
	for x in [-0.87, 0.87]:
		for z in [-1.2, 1.25]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.32
			mesh.bottom_radius = 0.32
			mesh.height = 0.2
			mesh.radial_segments = 16
			wheel.mesh = mesh
			wheel.material_override = rubber
			wheel.position = Vector3(x, 0.36, z)
			wheel.rotation.z = PI * 0.5
			visual.add_child(wheel)
			wheels.append(wheel)

func _box(size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = material
	visual.add_child(mesh)

func step_player(delta: float, view_yaw: float, enabled: bool) -> void:
	var input := Vector2.ZERO
	if enabled:
		input = Input.get_vector("district_left", "district_right", "district_forward", "district_back")
	var forward := Vector3(-sin(view_yaw), 0, -cos(view_yaw))
	var right := Vector3(cos(view_yaw), 0, -sin(view_yaw))
	var wish := (right * input.x - forward * input.y).normalized()
	sprinting = enabled and Input.is_physical_key_pressed(KEY_SHIFT) and input.length() > 0.1 and stamina > 2
	var target_speed := 6.0 if sprinting else 3.2
	stamina = clampf(stamina + delta * (-15.0 if sprinting else 12.0), 0, 100)
	velocity.x = move_toward(velocity.x, wish.x * target_speed, delta * 20)
	velocity.z = move_toward(velocity.z, wish.z * target_speed, delta * 20)
	velocity.y = -1.0 if is_on_floor() else velocity.y - 20 * delta
	move_and_slide()
	position.x = clampf(position.x, -498, 498)
	position.z = clampf(position.z, -498, 498)
	speed = Vector2(velocity.x, velocity.z).length()
	if speed > 0.2:
		yaw = lerp_angle(yaw, atan2(-velocity.x, -velocity.z), minf(1, delta * 12))
		visual.rotation.y = yaw

func step_vehicle(delta: float, occupied: bool, enabled: bool) -> void:
	var throttle := 0.0
	var turn := 0.0
	var brake := false
	if occupied and enabled:
		throttle = Input.get_axis("district_back", "district_forward")
		turn = Input.get_axis("district_right", "district_left")
		brake = Input.is_physical_key_pressed(KEY_SPACE)
	if brake:
		speed = move_toward(speed, 0, delta * 17)
	elif absf(throttle) > 0.01:
		if throttle * speed < -0.2:
			speed = move_toward(speed, 0, delta * 12)
		else:
			speed = clampf(speed + throttle * delta * 5.2, -5, 15)
	else:
		speed = move_toward(speed, 0, delta * (2.5 if occupied else 5))
	steering = move_toward(steering, turn, delta * 2.8)
	rotation.y += steering * speed * delta * 0.095 / (1 + absf(speed) * 0.025)
	var forward := -global_basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = -1.0 if is_on_floor() else velocity.y - delta * 20
	var previous_speed := absf(speed)
	move_and_slide()
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		if absf(collision.get_normal().y) < 0.5 and previous_speed > 2:
			speed *= -0.14
			if previous_speed > 5:
				hard_collision.emit(previous_speed)
			break
	for wheel in wheels:
		wheel.rotate_y(speed * delta / 0.32)
