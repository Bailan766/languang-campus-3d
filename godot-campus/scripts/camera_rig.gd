extends Node
class_name CameraRig

## CS2-grade movement inertia + 3 camera feel profiles (B key) + Professional Photo Mode (P key).

signal step_triggered(world_pos: Vector3, sprinting: bool, impact: float)

const FEEL_NAMES := ["自然跟随", "稳定镜头", "动态跟随"]
const SPEED_TIERS := [
	{"label": "漫步", "walk": 2.8, "sprint": 6.4, "fly": 22.0},
	{"label": "快走", "walk": 5.0, "sprint": 10.2, "fly": 38.0},
	{"label": "巡游", "walk": 11.5, "sprint": 20.0, "fly": 70.0},
]

var feel_mode: int = 0          # 0=CS2 Smooth, 1=Zero-Shake Gimbal, 2=Cinematic Dynamic
var speed_tier: int = 0
var perspective: String = "1p"  # "1p" | "3p"
var app_mode: String = "walk"   # "walk" | "fly" | "aerial" | "photo"

var player_pos := Vector3(0.0, 0.12, 58.0)
var horiz_vel := Vector2.ZERO
var vel_y: float = 0.0
var on_ground: bool = true
var jump_power: float = 5.4
var motion_scale := 1.0
var _jump_held := false
var _jump_pending := 0.0
var _stride := 0.0

func cancel_jump() -> void:
	_jump_pending = 0.0
	_jump_held = virtual_jump or (binder_ref != null and binder_ref.is_action_pressed("jump_drift"))


var yaw: float = 0.0
var pitch: float = 0.05
var target_yaw: float = 0.0
var target_pitch: float = 0.05
var char_yaw: float = 0.0

var tp_distance: float = 4.2
var tp_current_pos := Vector3.ZERO
var tp_initialized: bool = false

var bob_phase: float = 0.0
var landing_dip: float = 0.0
var landing_vel: float = 0.0
var cur_roll: float = 0.0
var cur_fov: float = 62.0
var fov_boost: float = 0.0
var binder_ref: InputBinder = null

# Mobile touch virtual input hooks
var virtual_move: Vector2 = Vector2.ZERO
var virtual_sprint: bool = false
var virtual_jump: bool = false

# Photo mode state
var photo_pos := Vector3.ZERO
var photo_yaw: float = 0.0
var photo_pitch: float = 0.0
var photo_roll: float = 0.0
var photo_focal_mm: float = 35.0
var photo_dof_enabled: bool = false
var photo_dof_dist: float = 18.0
var prev_mode_before_photo: String = "walk"


func cycle_feel() -> int:
	feel_mode = (feel_mode + 1) % FEEL_NAMES.size()
	landing_dip = 0.0
	cur_roll = 0.0
	return feel_mode


func cycle_speed() -> int:
	speed_tier = (speed_tier + 1) % SPEED_TIERS.size()
	return speed_tier


func get_feel_label() -> String:
	return FEEL_NAMES[feel_mode]


func get_speed_label() -> String:
	return SPEED_TIERS[speed_tier]["label"]


func apply_mouse_delta(rel: Vector2) -> void:
	if app_mode == "photo":
		photo_yaw -= rel.x * 0.0020
		photo_pitch = clampf(photo_pitch - rel.y * 0.0020, -1.45, 1.45)
		return
	target_yaw -= rel.x * 0.0022
	var min_p := -0.95 if perspective == "3p" else -1.38
	var max_p := 0.55 if perspective == "3p" else 1.38
	target_pitch = clampf(target_pitch - rel.y * 0.0022, min_p, max_p)


func reset_pose(pos: Vector3, new_yaw: float, new_pitch: float) -> void:
	cancel_jump()
	_stride = 0.0
	player_pos = pos
	horiz_vel = Vector2.ZERO
	vel_y = 0.0
	yaw = new_yaw
	target_yaw = new_yaw
	char_yaw = new_yaw
	pitch = new_pitch
	target_pitch = new_pitch
	landing_dip = 0.0
	landing_vel = 0.0
	cur_roll = 0.0
	tp_initialized = false


func enter_photo_mode(camera: Camera3D, env: WorldEnvironment) -> void:
	prev_mode_before_photo = app_mode if app_mode != "photo" else "walk"
	app_mode = "photo"
	photo_pos = camera.global_position
	photo_yaw = yaw
	photo_pitch = pitch
	photo_roll = 0.0
	photo_focal_mm = 35.0
	photo_dof_enabled = false
	_apply_photo_attributes(camera, env)


func exit_photo_mode(camera: Camera3D, env: WorldEnvironment) -> void:
	app_mode = prev_mode_before_photo
	camera.fov = 62.0
	camera.attributes = null
	if env and env.camera_attributes:
		env.camera_attributes = null


func adjust_photo_focal(delta_mm: float, camera: Camera3D) -> void:
	photo_focal_mm = clampf(photo_focal_mm + delta_mm, 18.0, 135.0)
	camera.fov = clampf(rad_to_deg(2.0 * atan(12.0 / photo_focal_mm)), 12.0, 88.0)


func toggle_photo_dof(camera: Camera3D, env: WorldEnvironment) -> bool:
	photo_dof_enabled = not photo_dof_enabled
	_apply_photo_attributes(camera, env)
	return photo_dof_enabled


func _apply_photo_attributes(camera: Camera3D, _env: WorldEnvironment) -> void:
	camera.fov = clampf(rad_to_deg(2.0 * atan(12.0 / photo_focal_mm)), 12.0, 88.0)
	if not photo_dof_enabled:
		camera.attributes = null
		return
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = photo_dof_dist * 1.45
	attr.dof_blur_far_transition = maxf(6.0, photo_dof_dist * 0.7)
	attr.dof_blur_near_enabled = true
	attr.dof_blur_near_distance = maxf(1.2, photo_dof_dist * 0.28)
	attr.dof_blur_near_transition = 1.5
	attr.dof_blur_amount = 0.14
	camera.attributes = attr


func step(dt: float, camera: Camera3D, ground_fn: Callable, resolve_fn: Callable, clearance_fn: Callable, ceiling_fn: Callable) -> float:
	# Smooth mouse response (Gimbal mode adds silky rotational damping)
	var rot_damp := 28.0 if feel_mode == 0 else (16.0 if feel_mode == 1 else 22.0)
	yaw = lerpf(yaw, target_yaw, 1.0 - exp(-dt * rot_damp))
	pitch = lerpf(pitch, target_pitch, 1.0 - exp(-dt * rot_damp))

	if app_mode == "photo":
		_step_photo(dt, camera)
		return 0.0

	var k_fwd: bool = binder_ref.is_action_pressed("move_fwd") if binder_ref else Input.is_key_pressed(KEY_W)
	var k_back: bool = binder_ref.is_action_pressed("move_back") if binder_ref else Input.is_key_pressed(KEY_S)
	var k_left: bool = binder_ref.is_action_pressed("move_left") if binder_ref else Input.is_key_pressed(KEY_A)
	var k_right: bool = binder_ref.is_action_pressed("move_right") if binder_ref else Input.is_key_pressed(KEY_D)
	var k_sprint: bool = binder_ref.is_action_pressed("sprint_nitro") if binder_ref else Input.is_key_pressed(KEY_SHIFT)
	var k_jump: bool = binder_ref.is_action_pressed("jump_drift") if binder_ref else Input.is_key_pressed(KEY_SPACE)

	var move_x := ((1.0 if k_right else 0.0) - (1.0 if k_left else 0.0)) + virtual_move.x
	var move_z := ((1.0 if k_fwd else 0.0) - (1.0 if k_back else 0.0)) + virtual_move.y
	var key_turn := (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0) \
		- (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0)
	if absf(key_turn) > 0.01:
		target_yaw += key_turn * 1.65 * dt
		yaw = target_yaw

	var mv := Vector2(move_x, move_z)
	if mv.length() > 1.0:
		mv = mv.normalized()

	var sprint := k_sprint or virtual_sprint
	var tier: Dictionary = SPEED_TIERS[speed_tier]
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var rgt := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish_vec := Vector2(fwd.x * mv.y + rgt.x * mv.x, fwd.z * mv.y + rgt.z * mv.x)
	var actual_speed := 0.0

	if app_mode == "fly":
		var spd := float(tier["fly"]) * (1.85 if sprint else 1.0)
		horiz_vel = horiz_vel.lerp(wish_vec * spd, minf(1.0, dt * 8.5))
		var vert := (1.0 if (k_jump or virtual_jump) else 0.0) - (1.0 if Input.is_key_pressed(KEY_CTRL) else 0.0)
		player_pos.x = clampf(player_pos.x + horiz_vel.x * dt, -340.0, 340.0)
		player_pos.z = clampf(player_pos.z + horiz_vel.y * dt, -280.0, 280.0)
		var min_y: float = float(ground_fn.call(player_pos.x, player_pos.z)) + 1.8
		player_pos.y = clampf(player_pos.y + vert * spd * 0.65 * dt, min_y, 260.0)
		actual_speed = horiz_vel.length()
		if wish_vec.length() > 0.08:
			char_yaw = atan2(-wish_vec.x, -wish_vec.y)
		_sync_camera(dt, camera, actual_speed, sprint, mv.x, ground_fn, clearance_fn)
		return actual_speed

	# Ground CS2-feel acceleration & crisp deceleration inertia
	var max_spd := float(tier["sprint"]) if sprint else float(tier["walk"])
	var accel := 32.0 if mv.length() > 0.05 else 39.0
	if feel_mode == 1:
		accel = 14.0
	horiz_vel = horiz_vel.move_toward(wish_vec * max_spd, max_spd * accel * dt * 0.25)

	var dx := horiz_vel.x * dt
	var dz := horiz_vel.y * dt
	if Vector2(dx, dz).length() > 1e-5:
		var old := player_pos
		resolve_fn.call(dx, dz)
		actual_speed = Vector2(player_pos.x - old.x, player_pos.z - old.z).length() / maxf(0.0001, dt)
		if wish_vec.length() > 0.08:
			char_yaw = atan2(-wish_vec.x, -wish_vec.y)
	else:
		actual_speed = 0.0

	var gy: float = float(ground_fn.call(player_pos.x, player_pos.z))
	var held := k_jump or virtual_jump
	_jump_pending = maxf(0.0,_jump_pending-dt)
	if held and not _jump_held: _jump_pending = 0.11
	_jump_held = held
	if _jump_pending > 0.0 and on_ground:
		_jump_pending = 0.0
		vel_y = jump_power
		on_ground = false

	if not on_ground:
		vel_y -= 14.5 * dt
		player_pos.y += vel_y * dt
		var limit := maxf(gy, float(ceiling_fn.call(player_pos.x, player_pos.z)) - 1.88)
		if player_pos.y > limit:
			player_pos.y = limit
			vel_y = minf(vel_y, 0.0)
		if player_pos.y <= gy:
			var impact := clampf(-vel_y / 7.0, 0.35, 1.45)
			player_pos.y = gy
			vel_y = 0.0
			on_ground = true
			if feel_mode != 1:
				landing_vel -= motion_scale * impact * (0.65 if feel_mode == 0 else 0.95)
			_stride = 0.0
			step_triggered.emit(player_pos, sprint, impact)
	else:
		player_pos.y = maxf(gy,lerpf(player_pos.y, gy, minf(1.0, dt * 18.0)))

	# Spring damper for landing crouch compression
	if feel_mode == 1:
		landing_dip = 0.0
		landing_vel = 0.0
	else:
		landing_vel += (-landing_dip * 110.0 - landing_vel * 16.0) * dt
		landing_dip = clampf(landing_dip + landing_vel * dt, -0.14, 0.04)

	# Footstep cadence & view bob
	if on_ground and actual_speed > 0.45:
		# Use travelled distance after wall resolution, never input duration.
		var step_length := lerpf(0.74,1.52,smoothstep(1.3,6.4,actual_speed))
		var phase_delta := actual_speed*dt/step_length
		_stride += phase_delta
		bob_phase = fmod(bob_phase + PI*phase_delta,TAU)
		if _stride >= 1.0:
			_stride -= 1.0
			step_triggered.emit(player_pos, sprint, 1.0 if sprint else 0.72)
	else:
		_stride = 0.0

	_sync_camera(dt, camera, actual_speed, sprint, move_x, ground_fn, clearance_fn)
	return actual_speed


func _sync_camera(dt: float, camera: Camera3D, actual_speed: float, sprint: bool, strafe_x: float,
		ground_fn: Callable, clearance_fn: Callable) -> void:
	# Dynamic sprint FOV (disabled in Gimbal zero-shake mode)
	var target_fov := 62.0
	if feel_mode != 1 and app_mode != "fly" and sprint and actual_speed > 2.2:
		target_fov += motion_scale * (4.5 if feel_mode == 0 else 6.5)
	cur_fov = lerpf(cur_fov, target_fov, 1.0 - exp(-8.0 * dt))
	camera.fov = cur_fov

	# Roll tilt only in Cinematic mode (feel_mode == 2)
	var target_roll := (-strafe_x * 0.026) if (feel_mode == 2 and perspective == "1p" and app_mode != "fly") else 0.0
	cur_roll = lerpf(cur_roll, target_roll * motion_scale, minf(1.0, dt * 10.0))

	if perspective == "1p":
		var bob := 0.0
		if feel_mode == 0 and on_ground and app_mode == "walk" and actual_speed > 0.5:
			bob = sin(bob_phase) * (0.028 if sprint else 0.016)
		elif feel_mode == 2 and on_ground and app_mode == "walk":
			if actual_speed > 0.5:
				bob = sin(bob_phase) * (0.048 if sprint else 0.028)
			else:
				bob = sin(Time.get_ticks_msec() * 0.0018) * 0.008

		var ey := player_pos.y if app_mode == "fly" else (player_pos.y + 1.70 + motion_scale*bob + landing_dip)
		camera.global_position = Vector3(player_pos.x, ey, player_pos.z)
		camera.rotation = Vector3(pitch, yaw, cur_roll)
		return

	# Third-person spring-damped boom with collision clearance
	var pivot := Vector3(player_pos.x, player_pos.y if app_mode == "fly" else (player_pos.y + 1.56 + landing_dip * 0.45), player_pos.z)
	var cp := cos(pitch)
	var dir := Vector3(sin(yaw) * cp, -sin(pitch), cos(yaw) * cp)
	var dist := tp_distance if app_mode == "fly" else float(clearance_fn.call(pivot, dir, tp_distance))
	var target_cpos := pivot + dir * dist
	target_cpos.y = maxf(float(ground_fn.call(target_cpos.x, target_cpos.z)) + 0.38, target_cpos.y)
	if not tp_initialized or tp_current_pos.distance_to(pivot) > dist + 0.01:
		tp_current_pos = target_cpos
		tp_initialized = true
	else:
		tp_current_pos = tp_current_pos.lerp(target_cpos, 1.0 - exp(-16.0 * dt))
	# Interpolation across a corner can cut a wall even with a clear target ray.
	var path := tp_current_pos-pivot
	if app_mode == "walk" and path.length_squared() > .0001:
		var ray := path.normalized()
		var allowed := float(clearance_fn.call(pivot,ray,path.length()))
		tp_current_pos = pivot + ray*minf(allowed,path.length())
	camera.global_position = tp_current_pos
	camera.look_at(pivot + Vector3(0.0, 0.08, 0.0), Vector3.UP)


func _step_photo(dt: float, camera: Camera3D) -> void:
	var move_x := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var move_z := (1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0)
	var vert := (1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - (1.0 if Input.is_key_pressed(KEY_CTRL) else 0.0)
	var spd := 18.0 if Input.is_key_pressed(KEY_SHIFT) else 6.5

	var b := Basis.from_euler(Vector3(photo_pitch, photo_yaw, 0.0))
	var forward := -b.z
	var right := b.x
	photo_pos += (forward * move_z + right * move_x + Vector3.UP * vert) * spd * dt
	photo_pos.y = clampf(photo_pos.y, 0.35, 280.0)

	if Input.is_key_pressed(KEY_Z):
		photo_roll = clampf(photo_roll - 0.65 * dt, -0.45, 0.45)
	elif Input.is_key_pressed(KEY_X):
		photo_roll = clampf(photo_roll + 0.65 * dt, -0.45, 0.45)

	camera.global_position = photo_pos
	camera.rotation = Vector3(photo_pitch, photo_yaw, photo_roll)
