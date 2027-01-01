extends Node
class_name PerfMonitor

## Multi-SoC Mobile & Desktop GPU Telemetry + Locked-60FPS Adaptive DRS Stabilizer (v6.0.0).
## Auto-detects Qualcomm Snapdragon (Adreno), MediaTek Dimensity (Mali / Immortalis),
## Huawei Kirin (Maleoon / Kirin Mali), and Desktop dGPUs cleanly.

var fps: int = 60
var fps_1pct_low: int = 60
var gpu_ms: float = 0.0
var cpu_ms: float = 0.0
var gpu_util_pct: int = 0
var cpu_load_pct: int = 0
var vram_used_mb: int = 0
var vram_total_mb: int = 4096
var gpu_temp_c: int = 0
var draw_calls: int = 0
var res_scale: float = 0.86
var auto_fsr_enabled: bool = true

var soc_family: String = "desktop"   # "snapdragon" | "dimensity" | "kirin" | "desktop"
var soc_label: String = "独显PC"
var adapter_raw: String = ""
var fps_cap_mode: int = 1            # 0=30 FPS, 1=60 FPS (Default), 2=120 FPS
var compat_fast_mode: bool = false
var fps_history: PackedFloat32Array = PackedFloat32Array()

var vp_rid: RID
var frame_times: PackedFloat32Array = PackedFloat32Array()
var sample_accum: float = 0.0
var fsr_accum: float = 0.0
var high_fps_streak: float = 0.0

var smi_path: String = ""
var worker: Thread
var mutex: Mutex
var stop_worker: bool = false
var hw_gpu_util: int = -1
var hw_vram_used: int = -1
var hw_vram_total: int = 4096
var hw_temp: int = 0


func _ready() -> void:
	vp_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	_detect_soc_chip()

	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless":
		for cand in [
			OS.get_environment("SystemRoot").path_join("System32/nvidia-smi.exe"),
			OS.get_environment("ProgramFiles").path_join("NVIDIA Corporation/NVSMI/nvidia-smi.exe")
		]:
			if cand.is_absolute_path() and FileAccess.file_exists(cand):
				smi_path = cand
				break

		if not smi_path.is_empty():
			mutex = Mutex.new()
			worker = Thread.new()
			worker.start(_poll_nvidia_loop)


func _detect_soc_chip() -> void:
	adapter_raw = RenderingServer.get_video_adapter_name()
	var vendor: String = RenderingServer.get_video_adapter_vendor()
	var combo: String = (adapter_raw + " " + vendor).to_lower()
	var is_mob: bool = OS.has_feature("android") or OS.get_name() == "Android"

	if combo.contains("maleoon") or combo.contains("hisilicon") or combo.contains("kirin"):
		soc_family = "kirin"
		soc_label = "麒麟 " + ("Maleoon" if combo.contains("maleoon") else "GPU")
	elif combo.contains("immortalis") or combo.contains("mali"):
		if is_mob and (combo.contains("g76") or combo.contains("g78") or combo.contains("g52")):
			soc_family = "kirin"
			soc_label = "麒麟 Mali"
		else:
			soc_family = "dimensity"
			soc_label = "天玑 " + ("Immortalis" if combo.contains("immortalis") else "Mali")
	elif combo.contains("adreno") or combo.contains("qualcomm"):
		soc_family = "snapdragon"
		soc_label = "骁龙 Adreno"
	elif is_mob:
		soc_family = "dimensity"
		soc_label = "安卓 GPU"
	else:
		soc_family = "desktop"
		if combo.contains("nvidia") or combo.contains("geforce") or combo.contains("gtx") or combo.contains("rtx"):
			soc_label = "NVIDIA 独显"
		elif combo.contains("radeon") or combo.contains("amd"):
			soc_label = "AMD 显卡"
		else:
			soc_label = "PC 显卡"


func get_drs_bounds() -> Vector2:
	if compat_fast_mode:
		return Vector2(0.68, 0.80)
	match soc_family:
		"snapdragon":
			return Vector2(0.80, 0.96)
		"dimensity":
			return Vector2(0.74, 0.92)
		"kirin":
			return Vector2(0.72, 0.90)
		_:
			return Vector2(0.90, 1.00)


func set_fps_cap(cap_idx: int) -> void:
	fps_cap_mode = posmod(cap_idx, 3)
	if fps_cap_mode == 0:
		Engine.max_fps = 30
	elif fps_cap_mode == 1:
		Engine.max_fps = 60
	else:
		Engine.max_fps = 120


func _exit_tree() -> void:
	if mutex:
		mutex.lock()
		stop_worker = true
		mutex.unlock()
	if worker and worker.is_started():
		worker.wait_to_finish()


func _poll_nvidia_loop() -> void:
	var args := PackedStringArray([
		"--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu",
		"--format=csv,noheader,nounits"
	])
	while true:
		mutex.lock()
		var should_stop: bool = stop_worker
		mutex.unlock()
		if should_stop:
			break

		var out := []
		var rc: int = OS.execute(smi_path, args, out, false, false)
		if rc == 0 and out.size() > 0:
			var raw: String = String(out[0]).strip_edges()
			var lines: PackedStringArray = raw.split("\n")
			if lines.size() > 0:
				var cols: PackedStringArray = lines[0].split(",")
				if cols.size() >= 4:
					mutex.lock()
					hw_gpu_util = int(cols[0].strip_edges().to_float())
					hw_vram_used = int(cols[1].strip_edges().to_float())
					hw_vram_total = maxi(1024, int(cols[2].strip_edges().to_float()))
					hw_temp = int(cols[3].strip_edges().to_float())
					mutex.unlock()

		for _i in range(15):
			OS.delay_msec(100)
			mutex.lock()
			var s: bool = stop_worker
			mutex.unlock()
			if s:
				return


func set_quality_mode(qual_idx: int) -> void:
	var vp := get_viewport()
	var is_mob: bool = OS.has_feature("android") or OS.get_name() == "Android"
	var bounds: Vector2 = get_drs_bounds()
	if qual_idx == 0:
		auto_fsr_enabled = true
		res_scale = lerpf(bounds.x, bounds.y, 0.65)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_mob or RenderingServer.get_rendering_device() == null else Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = res_scale
		vp.fsr_sharpness = 0.18
	elif qual_idx == 1:
		auto_fsr_enabled = false
		res_scale = 1.00 if not is_mob else bounds.y
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = res_scale
	else:
		# Extreme 60-120FPS Adaptive / Kirin & Dimensity Fast Mode
		auto_fsr_enabled = true
		res_scale = clampf(bounds.x + 0.04, bounds.x, bounds.y)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_mob or RenderingServer.get_rendering_device() == null else Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = res_scale
		vp.fsr_sharpness = 0.20


func update(dt: float) -> Dictionary:
	frame_times.append(maxf(0.001, dt))
	if frame_times.size() > 120:
		frame_times.remove_at(0)

	sample_accum += dt
	fsr_accum += dt

	if sample_accum >= 0.25:
		sample_accum = 0.0
		fps = Engine.get_frames_per_second()
		fps_history.append(float(fps))
		if fps_history.size() > 38:
			fps_history.remove_at(0)

		gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		var engine_cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		cpu_ms = maxf(engine_cpu_ms, proc_ms)
		draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

		var sorted := frame_times.duplicate()
		sorted.sort()
		var idx99: int = clampi(int(float(sorted.size()) * 0.98), 0, sorted.size() - 1)
		fps_1pct_low = maxi(1, int(round(1.0 / maxf(0.001, sorted[idx99]))))

		var target_cpu: int = clampi(int(round(cpu_ms / 16.67 * 100.0)), 1, 100)
		cpu_load_pct = int(round(lerpf(float(cpu_load_pct), float(target_cpu), 0.45)))

		if mutex:
			mutex.lock()
			if hw_gpu_util >= 0:
				gpu_util_pct = hw_gpu_util
				vram_used_mb = hw_vram_used
				vram_total_mb = hw_vram_total
				gpu_temp_c = hw_temp
			else:
				gpu_util_pct = clampi(int(round(gpu_ms / 16.67 * 100.0)), 1, 100)
				vram_used_mb = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
			mutex.unlock()
		else:
			gpu_util_pct = clampi(int(round(gpu_ms / 16.67 * 100.0)), 1, 100)
			vram_used_mb = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)

	# Adaptive DRS with 4s hysteresis for smooth Dimensity / Kirin / Snapdragon 60 FPS lock
	if auto_fsr_enabled and fsr_accum >= 0.8 and frame_times.size() >= 24:
		fsr_accum = 0.0
		var avg_dt: float = 0.0
		for ft in frame_times:
			avg_dt += ft
		var avg_fps: float = float(frame_times.size()) / maxf(0.01, avg_dt)
		var target_goal: float = 28.0 if fps_cap_mode == 0 else 55.0
		var ceiling_goal: float = 29.5 if fps_cap_mode == 0 else 59.0
		var bounds: Vector2 = get_drs_bounds()
		var new_scale: float = res_scale
		if avg_fps < target_goal:
			high_fps_streak = 0.0
			new_scale = maxf(bounds.x, res_scale - 0.04)
		elif avg_fps >= ceiling_goal:
			high_fps_streak += 0.8
			if high_fps_streak >= 4.0:
				high_fps_streak = 0.0
				new_scale = minf(bounds.y, res_scale + 0.02)
		else:
			high_fps_streak = 0.0

		if absf(new_scale - res_scale) > 0.005:
			res_scale = new_scale
			get_viewport().scaling_3d_scale = res_scale

	return {
		"fps": fps,
		"fps_1pct": fps_1pct_low,
		"gpu_pct": gpu_util_pct,
		"gpu_ms": gpu_ms,
		"gpu_temp": gpu_temp_c,
		"cpu_pct": cpu_load_pct,
		"cpu_ms": cpu_ms,
		"vram_used": vram_used_mb,
		"vram_total": vram_total_mb,
		"dc": draw_calls,
		"fsr_pct": int(round(res_scale * 100.0)),
		"soc": soc_label,
		"soc_family": soc_family,
		"history": fps_history,
	}
