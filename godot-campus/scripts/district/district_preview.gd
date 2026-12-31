extends RefCounted

const VIEWS := [
	{"id": "gate", "name": "校门", "camera": Vector3(0, 2.2, 215), "target": Vector3(0, 3.0, 180)},
	{"id": "plaza", "name": "广场", "camera": Vector3(17, 2.1, 135), "target": Vector3(-10, 1.5, 58)},
	{"id": "street", "name": "商业街", "camera": Vector3(111, 2.0, 88), "target": Vector3(177, 2.0, 55)},
	{"id": "parking", "name": "停车场", "camera": Vector3(195, 2.2, 170), "target": Vector3(230, 1.1, 140)},
	{"id": "classroom", "name": "教室", "camera": Vector3(-104, 1.65, 15), "target": Vector3(-103, 1.65, -3)}
]

func run(scene: Node3D, camera: Camera3D, status: Label, task: Label, hint: Label, metadata: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		_fail(scene, "Headless display cannot produce graphical preview evidence")
		return
	var output := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--district-preview-output="):
			output = argument.trim_prefix("--district-preview-output=")
	if output.is_empty() or not output.is_absolute_path():
		_fail(scene, "--district-preview-output must be an absolute directory")
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail(scene, "Cannot create preview output directory")
		return
	var viewport := scene.get_viewport()
	var window := scene.get_window()
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(1920, 1080)
	viewport.scaling_3d_scale = 1.0
	if RenderingServer.get_rendering_device() == null:
		viewport.use_taa = false
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = rad_to_deg(2 * atan(12.0 / 35.0))
	metadata["evidence_type"] = "离散 QA 机位的真实引擎软件渲染预览；不是 GTX1650 实测、连续路线或性能验收"
	metadata["art_acceptance"] = "功能原型 / 美术未验收"
	metadata["lighting"] = "阴天"
	metadata["software_preview"] = true
	metadata["viewport"] = [1920, 1080]
	metadata["internal_scale"] = viewport.scaling_3d_scale
	metadata["taa_enabled"] = viewport.use_taa
	metadata["effects_unavailable"] = ["SSAO", "TAA"] if RenderingServer.get_rendering_device() == null else []
	metadata["focal_length_mm"] = 35
	metadata["sensor_height_mm"] = 24
	metadata["rendering_method"] = ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown")
	metadata["display_server"] = DisplayServer.get_name()
	metadata["gpu_adapter"] = RenderingServer.get_video_adapter_name()
	metadata["engine"] = Engine.get_version_info()
	metadata["commit_sha"] = OS.get_environment("GITHUB_SHA")
	metadata["preview_views"] = []
	status.text = "澄川大学 · 南街\n真实引擎软件渲染预览 / 功能原型 / 美术未验收"
	hint.text = "离散 QA 镜头预览 · 固定阴天 / 1920×1080 / 35mm / 渲染比例 1.0\n不代表连续走通、GTX1650 实测或 60fps 验收"
	for view in VIEWS:
		camera.global_position = view["camera"]
		camera.look_at(view["target"])
		task.text = "预览位置：" + str(view["name"]) + "\n角色、车辆、环境仍为功能占位资产"
		# Allow shaders, procedural textures and font atlases to settle for every view.
		for frame in range(36):
			await scene.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image == null or image.is_empty() or image.get_width() != 1920 or image.get_height() != 1080:
			_fail(scene, "Preview framebuffer missing or unexpected resolution: " + str(view["id"]))
			return
		var file_name: String = str(view["id"]) + ".png"
		if image.save_png(output.path_join(file_name)) != OK:
			_fail(scene, "Cannot save preview: " + file_name)
			return
		var view_metadata := {
			"id": view["id"], "file": file_name, "position": str(camera.global_position),
			"target": str(view["target"]), "transform": str(camera.global_transform),
			"vertical_fov_degrees": camera.fov, "viewport": str(image.get_size()),
			"render_scale": viewport.scaling_3d_scale, "taa": viewport.use_taa,
			"rendered_frames_before_capture": 36
		}
		metadata["preview_views"].append(view_metadata)
		print("[District] PREVIEW SAVED: " + file_name)
	metadata["created_at"] = Time.get_datetime_string_from_system(true)
	var file := FileAccess.open(output.path_join("preview_metadata.json"), FileAccess.WRITE)
	if file == null:
		_fail(scene, "Cannot write preview metadata")
		return
	file.store_string(JSON.stringify(metadata, "\t"))
	file.close()
	print("[District] PREVIEW PASS: five graphical software-rendered QA views; art unaccepted; no performance claim")
	scene.get_tree().quit(0)

func _fail(scene: Node3D, reason: String) -> void:
	push_error("[District] PREVIEW FAIL: " + reason)
	scene.get_tree().quit(1)
