extends RefCounted

var active := false
var samples: Array[float] = []
var elapsed := 0.0
var stamp := ""
var output_directory := ""
var last_tick_usec := 0
var shader_warmup_seconds := 10.0

func begin() -> String:
	if DisplayServer.get_name() == "headless":
		return "Headless 模式不能采集实机画面或 GPU 性能。"
	if active:
		return "逐帧采样已在进行中。"
	stamp = Time.get_datetime_string_from_system().replace(":", "-")
	output_directory = "user://district_evidence/" + stamp
	var error := DirAccess.make_dir_recursive_absolute(output_directory)
	if error != OK:
		return "证据目录创建失败。"
	active = true
	elapsed = 0
	samples.clear()
	last_tick_usec = Time.get_ticks_usec()
	return "开始实机逐帧采样：先预热 10 秒，再采集 60 秒；不自动移动或传送。"

func tick() -> bool:
	if not active:
		return false
	var now := Time.get_ticks_usec()
	var frame_seconds := float(now - last_tick_usec) / 1000000.0
	last_tick_usec = now
	elapsed += frame_seconds
	if elapsed >= shader_warmup_seconds:
		samples.append(frame_seconds)
	if elapsed >= shader_warmup_seconds + 60:
		active = false
		return true
	return false

func save_screenshot(viewport: Viewport, camera: Camera3D, metadata: Dictionary) -> String:
	if DisplayServer.get_name() == "headless":
		return "Headless 模式没有可验收的实机截图。"
	if output_directory.is_empty():
		stamp = Time.get_datetime_string_from_system().replace(":", "-")
		output_directory = "user://district_evidence/" + stamp
		if DirAccess.make_dir_recursive_absolute(output_directory) != OK:
			return "截图目录创建失败。"
	var basename := "shot_" + str(Time.get_ticks_msec())
	var result := viewport.get_texture().get_image().save_png(output_directory + "/" + basename + ".png")
	if result != OK:
		return "实机截图保存失败。"
	metadata["camera_transform"] = str(camera.global_transform)
	metadata["camera_vertical_fov"] = camera.fov
	metadata["camera_sensor_height_mm"] = 24
	metadata["focal_length_mm"] = 35
	metadata["viewport"] = str(viewport.get_visible_rect().size)
	metadata["internal_resolution_scale"] = viewport.scaling_3d_scale
	metadata["captured_at"] = Time.get_datetime_string_from_system()
	metadata["art_acceptance"] = "功能原型，美术未验收"
	var file := FileAccess.open(output_directory + "/" + basename + ".json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(metadata, "\t"))
	return "已保存真实引擎截图及相机信息：" + ProjectSettings.globalize_path(output_directory)

func finish(metadata: Dictionary) -> String:
	if samples.is_empty():
		return "没有可用逐帧样本。"
	var sorted: Array[float] = samples.duplicate()
	sorted.sort()
	var total := 0.0
	var over_33 := 0
	var over_50 := 0
	for sample in samples:
		total += sample
		if sample > 0.0333333:
			over_33 += 1
		if sample > 0.05:
			over_50 += 1
	var slow_count := maxi(1, ceili(samples.size() * 0.01))
	var slow_total := 0.0
	for i in range(sorted.size() - slow_count, sorted.size()):
		slow_total += sorted[i]
	metadata["frame_count"] = samples.size()
	metadata["sample_seconds"] = total
	metadata["warmup_seconds"] = shader_warmup_seconds
	metadata["average_fps"] = samples.size() / total
	metadata["one_percent_low_fps"] = slow_count / slow_total
	metadata["p95_frame_ms"] = sorted[mini(sorted.size() - 1, ceili(sorted.size() * 0.95) - 1)] * 1000
	metadata["p99_frame_ms"] = sorted[mini(sorted.size() - 1, ceili(sorted.size() * 0.99) - 1)] * 1000
	metadata["frames_over_33ms"] = over_33
	metadata["frames_over_50ms"] = over_50
	metadata["raw_frame_seconds"] = samples
	metadata["engine"] = Engine.get_version_info()
	metadata["cpu"] = OS.get_processor_name()
	metadata["gpu"] = RenderingServer.get_video_adapter_name()
	metadata["recording_state"] = "由操作者另行记录是否开启外部录屏；本工具不录制视频"
	var file := FileAccess.open(output_directory + "/frame_times.json", FileAccess.WRITE)
	if not file:
		return "逐帧记录保存失败。"
	file.store_string(JSON.stringify(metadata, "\t"))
	return "实机采样完成：平均 %.1f fps / 1%% low %.1f fps；日志保存到 %s" % [metadata["average_fps"], metadata["one_percent_low_fps"], ProjectSettings.globalize_path(output_directory)]
