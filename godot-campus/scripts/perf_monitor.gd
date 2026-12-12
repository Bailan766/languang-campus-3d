extends Node
class_name PerfMonitor

## Real-time GPU / CPU / VRAM / 1% Low FPS Hardware Telemetry + Dynamic FSR 1.0 Target-60FPS Stabilizer.
## Uses a background thread to query nvidia-smi silently (zero render-thread hitch, zero console popup).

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

var vp_rid: RID
var frame_times: PackedFloat32Array = PackedFloat32Array()
var sample_accum: float = 0.0
var fsr_accum: float = 0.0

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

	if OS.get_name() == "Windows":
		for cand in [
			"C:/Windows/System32/nvidia-smi.exe",
			"C:/Program Files/NVIDIA Corporation/NVSMI/nvidia-smi.exe",
			"nvidia-smi"
		]:
			if cand == "nvidia-smi" or FileAccess.file_exists(cand):
				smi_path = cand
				break

		mutex = Mutex.new()
		if not smi_path.is_empty():
			worker = Thread.new()
			worker.start(_poll_nvidia_loop)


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
		var should_stop := stop_worker
		mutex.unlock()
		if should_stop:
			break

		var out := []
		var rc := OS.execute(smi_path, args, out, false, false)
		if rc == 0 and out.size() > 0:
			var raw := String(out[0]).strip_edges()
			var lines := raw.split("\n")
			if lines.size() > 0:
				var cols := lines[0].split(",")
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
			var s := stop_worker
			mutex.unlock()
			if s:
				return


func set_quality_mode(qual_idx: int) -> void:
	var vp := get_viewport()
	var is_mob: bool = OS.has_feature("android") or OS.get_name() == "Android"
	if qual_idx == 0:
		auto_fsr_enabled = true
		res_scale = 0.85 if is_mob else 0.88
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_mob else Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = res_scale
		vp.fsr_sharpness = 0.25
	elif qual_idx == 1:
		auto_fsr_enabled = false
		res_scale = 1.00
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.00
	else:
		# Snapdragon / Esports 60-120FPS Adaptive Mode
		auto_fsr_enabled = is_mob
		res_scale = 0.82 if is_mob else 0.78
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if is_mob else Viewport.SCALING_3D_MODE_FSR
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
		gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		var engine_cpu_ms := RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		cpu_ms = maxf(engine_cpu_ms, proc_ms)
		draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

		# 1% low FPS from slowest frames in rolling window
		var sorted := frame_times.duplicate()
		sorted.sort()
		var idx99 := clampi(int(float(sorted.size()) * 0.98), 0, sorted.size() - 1)
		fps_1pct_low = maxi(1, int(round(1.0 / maxf(0.001, sorted[idx99]))))

		# Smooth CPU frame budget utilization relative to 60 Hz (16.67ms)
		var target_cpu := clampi(int(round(cpu_ms / 16.67 * 100.0)), 1, 100)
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

	# Dynamic Target-60FPS FSR 1.0 adaptation (once every 1.4s in Mode 0)
	if auto_fsr_enabled and fsr_accum >= 1.4 and frame_times.size() >= 30:
		fsr_accum = 0.0
		var avg_dt := 0.0
		for ft in frame_times:
			avg_dt += ft
		var avg_fps := float(frame_times.size()) / maxf(0.01, avg_dt)
		var new_scale := res_scale
		var ceiling: float = 0.94 if (OS.has_feature("android") or OS.get_name() == "Android") else 1.00
		if avg_fps < 56.0:
			new_scale = maxf(0.70, res_scale - 0.04)
		elif avg_fps > 72.0 and gpu_util_pct < 82:
			new_scale = minf(ceiling, res_scale + 0.03)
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
	}
