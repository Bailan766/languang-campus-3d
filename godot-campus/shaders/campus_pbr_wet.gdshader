shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// v8.3 Makoto Shinkai / Film-Grade Campus Shader:
// Fresnel sky-reflecting architectural glass, three-scale anti-repeat paving & lush
// emerald sports grass, rich rain puddles, and warm evening interior windows.
uniform bool has_albedo = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_normal = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_rough = false;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic;
uniform bool has_detail = false;
uniform sampler2D detail_tex : filter_linear_mipmap;

uniform vec4 tint_color : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform float detail_strength = 0.22;
uniform float rough_val = 0.80;
uniform float metal_val = 0.0;
uniform float wet_susceptibility = 0.0;
uniform float normal_strength = 0.45;
uniform float base_emission = 0.0;
uniform vec3 emission_color = vec3(1.0);
uniform bool is_glass = false;
uniform bool is_grass = false;
uniform bool is_pitch = false;
uniform sampler2D room_atlas : source_color, filter_linear_mipmap;
uniform bool has_rooms = false;
uniform bool is_lamp_bulb = false;

global uniform float campus_wetness;
global uniform float campus_night_glow;
global uniform float campus_autumn;
global uniform float campus_dusk;
global uniform vec3 campus_sun_dir;
global uniform vec3 campus_sky_tint;
global uniform vec3 campus_horizon_tint;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 tex_col = has_albedo ? texture(albedo_tex, uv).rgb : vec3(1.0);
	vec3 det = has_detail ? texture(detail_tex, wpos.xz * 0.055 + wpos.xy * 0.025).rgb : vec3(1.0);
	float macro_mod = mix(1.0, det.r, detail_strength * 1.45);
	vec3 base = tex_col * tint_color.rgb * macro_mod * mix(vec3(1.0), COLOR.rgb, 0.68);
	vec3 sight = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sun_d = normalize(campus_sun_dir);
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	float night = clamp(campus_night_glow, 0.0, 1.0);

	// 1. Three-scale anti-repeat macro variation for plaza paving & asphalt
	if (wet_susceptibility > 0.5 && wnorm.y > 0.7 && !is_grass) {
		float zone = value_noise(wpos.xz * 0.026);
		float age = value_noise(wpos.xz * 0.095) * 0.62 + value_noise(wpos.xz * 0.41) * 0.38;
		float grit = value_noise(wpos.xz * 2.5);
		// Subtle warm sunlit stone vs cool blue-slate weathering breaks large plaza grids
		vec3 stone_var = mix(vec3(0.84, 0.88, 0.94), vec3(1.14, 1.08, 1.01), age * 0.75 + zone * 0.25);
		base *= stone_var * (0.90 + 0.18 * grit);
	}

	// 2. Lush Makoto Shinkai / Alpine emerald grass & mowed sports pitch (Ref #2 & #4)
	if (is_grass) {
		float patch_big = value_noise(wpos.xz * 0.032);
		float patch_mid = value_noise(wpos.xz * 0.14);
		float blade_fine = value_noise(wpos.xz * 3.8);
		float grass_luma = dot(base, vec3(0.299, 0.587, 0.114));
		base = mix(vec3(grass_luma), base, 1.12);
		// Rich alpine emerald-olive sunlit meadow vs cool forest-teal shade (never neon lime)
		vec3 lush_cool = mix(vec3(0.68, 0.86, 0.72), vec3(0.66, 0.78, 0.80), dusk);
		vec3 lush_warm = mix(vec3(0.98, 1.04, 0.66), vec3(1.18, 1.00, 0.60), dusk);
		base *= mix(lush_cool, lush_warm, patch_big * 0.62 + patch_mid * 0.38) * (0.86 + 0.24 * blade_fine);
		if (is_pitch) {
			// Crisp mowed stadium stripes along the football field
			float mow = smoothstep(-0.22, 0.22, sin(wpos.z * 0.92));
			base *= mix(0.86, 1.10, mow);
		}
	}

	if (campus_autumn > 0.01 && wet_susceptibility > 0.45) {
		float f_up = smoothstep(0.65, 0.92, wnorm.y);
		float n_leaf = value_noise(wpos.xz * 0.55);
		float leaf_mask = f_up * smoothstep(0.74, 0.91, n_leaf) * campus_autumn * 0.50;
		base = mix(base, vec3(0.88, 0.64, 0.15), leaf_mask);
	}

	float raw_r = clamp(has_rough ? texture(rough_tex, uv).r : rough_val, 0.04, 0.98);
	if (is_grass) {
		raw_r = clamp(0.86 - 0.12 * value_noise(wpos.xz * 0.22), 0.70, 0.94);
	}
	float wet_f = campus_wetness * wet_susceptibility;
	float puddle = 0.0;
	vec3 env_refl_emission = vec3(0.0);

	if (wet_f > 0.01) {
		float flat_up = smoothstep(0.72, 0.96, wnorm.y);
		float n = value_noise(wpos.xz * 0.14) * 0.65 + value_noise(wpos.xz * 0.45) * 0.35;
		puddle = flat_up * smoothstep(0.40, 0.66, n) * wet_f;
		base = mix(base, base * 0.50, wet_f * 0.55);
		raw_r = mix(raw_r, 0.038, puddle * 0.95);
		// Vivid sky puddle reflection even on compatibility/mobile fallback paths
		float wet_fres = pow(1.0 - max(dot(sight, wnorm), 0.0), 3.0);
		vec3 sky_puddle = mix(campus_sky_tint, campus_horizon_tint, 0.45 + 0.35 * wet_fres);
		env_refl_emission += sky_puddle * puddle * (0.14 + 0.34 * wet_fres);
	}

	float window_light = 0.0;
	vec3 room = vec3(0.0);
	float glass_metal = metal_val;
	if (is_glass) {
		vec2 horizontal = abs(wnorm.zx);
		vec2 bay = vec2(dot(wpos.xz, horizontal), wpos.y);
		vec2 frame = bay / vec2(1.64, 1.53);
		vec2 pane_id = floor(frame);
		float pane = hash21(pane_id);
		float pane2 = hash21(pane_id + vec2(19.3, 7.1));
		float room_id = hash21(floor(frame * 0.5));

		// Subtle architectural glass panel warp so each pane reflects clouds slightly differently
		vec3 n_glass = normalize(wnorm + vec3((pane - 0.5) * 0.055, (pane2 - 0.5) * 0.045, (pane - 0.5) * 0.055));
		float ndv = max(dot(sight, n_glass), 0.0);
		float fresnel = 0.16 + 0.84 * pow(1.0 - ndv, 3.2);

		// Parallax room interior behind glass
		vec2 shift = vec2(dot(sight.xz, horizontal), sight.y) * 0.26;
		vec2 coord = clamp(fract(frame * 0.5) - shift, vec2(0.015), vec2(0.985));
		vec2 cell = vec2(step(0.5, room_id), step(0.5, fract(room_id * 2.0)));
		if (has_rooms) { room = texture(room_atlas, (cell + coord) * 0.5).rgb; }

		// Synthesized crisp Makoto Shinkai sky + cloud + sun reflection on glass facade
		vec3 refl = reflect(-sight, n_glass);
		float rh = clamp(refl.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 sky_refl = mix(campus_horizon_tint, campus_sky_tint, smoothstep(0.42, 0.86, rh));
		vec2 r_cuv = refl.xz / (abs(refl.y) + 0.34);
		float r_cloud = smoothstep(0.46, 0.78, value_noise(r_cuv * 1.8) * 0.65 + value_noise(r_cuv * 4.2 + 9.4) * 0.35);
		vec3 cloud_col = mix(vec3(1.0, 0.99, 0.97), vec3(1.0, 0.68, 0.56), dusk);
		sky_refl = mix(sky_refl, cloud_col, r_cloud * 0.68 * smoothstep(0.40, 0.68, rh));
		// Sun gleam glint across upper glass panels
		float sun_glint = pow(max(dot(refl, sun_d), 0.0), 48.0);
		vec3 glint_col = mix(vec3(1.0, 0.96, 0.86), vec3(1.0, 0.68, 0.42), dusk);
		sky_refl += glint_col * sun_glint * 1.35 * (1.0 - night * 0.85);

		// Subtle crisp mullion grid frame
		vec2 f_uv = fract(frame);
		float mullion = step(0.965, max(abs(f_uv.x - 0.5) * 2.0, abs(f_uv.y - 0.5) * 2.0));

		float high = smoothstep(1.0, 24.0, wpos.y);
		vec3 glass_body = base * mix(0.42, 0.64, pane) * mix(0.75, 1.12, high);
		glass_body += room * vec3(0.045, 0.060, 0.070) * (1.0 - fresnel);
		base = mix(glass_body, sky_refl * 0.72, fresnel * 0.65 * (1.0 - night * 0.6));
		base = mix(base, vec3(0.10, 0.13, 0.17), mullion * 0.72);

		env_refl_emission += sky_refl * (0.14 + 0.30 * fresnel) * (1.0 - mullion * 0.85) * (1.0 - night * 0.75);
		raw_r = mix(mix(0.06, 0.13, pane), 0.45, mullion);
		glass_metal = mix(0.35, 0.55, mullion);
		window_light = smoothstep(0.28, 0.55, room_id) * (1.0 - mullion);
	}

	ALBEDO = base;
	ROUGHNESS = raw_r;
	METALLIC = glass_metal;
	SPECULAR = is_glass ? 0.86 : (is_grass ? 0.24 : mix(0.50, 0.94, puddle));
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = mix(normal_strength, 0.05, puddle);
	}
	AO = mix(1.0, COLOR.r, 0.26);
	AO_LIGHT_AFFECT = 0.75;

	if (is_lamp_bulb) {
		EMISSION = emission_color * (0.32 + base_emission * (0.18 + campus_night_glow * 1.15));
	} else if (is_glass && campus_night_glow > 0.05) {
		EMISSION = env_refl_emission + (room + vec3(0.08)) * vec3(1.0, 0.74, 0.42) * campus_night_glow * window_light * 1.18;
	} else if (base_emission > 0.01) {
		EMISSION = env_refl_emission + emission_color * base_emission;
	} else {
		EMISSION = env_refl_emission;
	}
}
