shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// v8.3 Film-Grade Campus Shader (100% opaque — never writes ALPHA):
// Loop-free single-step analytical Parallax Interior Mapping (4x4 room_atlas),
// cinematic warm/cool architectural massing, distant residential towers,
// natural multi-tone meadow grass, and 3-scale weathered paving/asphalt.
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
uniform bool is_track = false;
uniform bool is_residential = false;
uniform bool is_architecture = false;
uniform bool is_side_wing_glass = false;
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
	float vcol_mix = is_residential ? 0.85 : 0.68;
	vec3 base = tex_col * tint_color.rgb * macro_mod * mix(vec3(1.0), COLOR.rgb, vcol_mix);
	vec3 sight = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 sun_d = normalize(campus_sun_dir);
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	float night = clamp(campus_night_glow, 0.0, 1.0);
	float raw_r = clamp(has_rough ? texture(rough_tex, uv).r : rough_val, 0.04, 0.98);
	float spec_val = 0.50;
	vec3 env_refl_emission = vec3(0.0);

	// 1. Three-scale micro-grit & warm/cool roughness contrast for asphalt & stone paving (Ref #1)
	if (wet_susceptibility > 0.5 && wnorm.y > 0.7 && !is_grass) {
		float zone = value_noise(wpos.xz * 0.024);
		float age = value_noise(wpos.xz * 0.092) * 0.60 + value_noise(wpos.xz * 0.39) * 0.40;
		float grit = value_noise(wpos.xz * 2.8) * 0.65 + value_noise(wpos.xz * 8.4) * 0.35;
		vec3 stone_cool = mix(vec3(0.80, 0.85, 0.93), vec3(0.76, 0.78, 0.92), dusk);
		vec3 stone_warm = mix(vec3(1.14, 1.07, 0.99), vec3(1.18, 0.98, 0.84), dusk);
		float patch_t = clamp(age * 0.72 + zone * 0.28, 0.0, 1.0);
		base *= mix(stone_cool, stone_warm, patch_t) * (0.86 + 0.24 * grit);
		raw_r = clamp(raw_r + (0.5 - age) * 0.14 + (0.5 - grit) * 0.08, 0.18, 0.96);
	}

	// The rubber flecks fade at distance via the texture mip chain.
	if (is_track && has_detail) {
		float chips = texture(detail_tex, wpos.xz * 0.92).r - texture(detail_tex, wpos.xz * 0.92, 3.0).r;
		chips = clamp(5.0 * chips, -0.45, 0.45);
		float wear = value_noise(wpos.xz * vec2(0.86, 0.09));
		base *= 0.94 + 0.12 * wear + 0.36 * chips;
		raw_r = clamp(0.84 + 0.13 * chips, 0.66, 0.96);
		spec_val = 0.26;
	}

	// 2. Natural multi-tone meadow grass & mowed pitch (Ref #2, zero neon green)
	if (is_grass) {
		float patch_big = value_noise(wpos.xz * 0.032);
		float patch_mid = value_noise(wpos.xz * 0.14);
		float blade_fine = value_noise(wpos.xz * 3.8);
		float grass_luma = dot(base, vec3(0.299, 0.587, 0.114));
		base = mix(vec3(grass_luma), base, 0.92);
		float grass_sun = clamp(dot(wnorm, sun_d) * 0.45 + 0.55, 0.0, 1.0);
		float warm_mix = clamp((patch_big * 0.58 + patch_mid * 0.42) * 0.72 + grass_sun * 0.28, 0.0, 1.0);
		vec3 lush_cool = mix(vec3(0.54, 0.72, 0.58), vec3(0.52, 0.62, 0.72), dusk);
		vec3 lush_warm = mix(vec3(0.94, 0.94, 0.62), vec3(1.12, 0.90, 0.54), dusk);
		base *= mix(lush_cool, lush_warm, warm_mix) * (0.84 + 0.26 * blade_fine);
		raw_r = clamp(0.86 - 0.12 * value_noise(wpos.xz * 0.22), 0.70, 0.94);
		if (is_pitch) {
			float mow = smoothstep(-0.32, 0.32, sin(wpos.z * 0.92 + 0.09 * patch_mid));
			base *= mix(0.94, 1.045, mow);
		}
		spec_val = 0.24;
	}

	// 3. Cinematic architectural warm-sun / cool-violet massing separation (Ref #5)
	// Kept restrained on lit faces so near-white facade fraction stays <= 0.20.
	if (!is_glass && !is_grass && !is_residential && !is_lamp_bulb && (is_architecture || wet_susceptibility < 0.5)) {
		float arch_sun = smoothstep(-0.28, 0.48, dot(wnorm, sun_d));
		float wall_mask = is_architecture ? 1.0 : (1.0 - smoothstep(0.70, 0.98, abs(wnorm.y)));
		float arch_w = is_architecture ? 0.90 : 0.62;
		vec3 arch_cool = mix(vec3(0.82, 0.86, 0.98), vec3(0.72, 0.72, 0.95), dusk);
		vec3 arch_warm = mix(vec3(1.02, 0.98, 0.90), vec3(1.08, 0.84, 0.64), dusk);
		vec3 arch_tint = mix(vec3(1.0), mix(arch_cool, arch_warm, arch_sun), wall_mask * arch_w);
		base *= arch_tint;
		if (is_architecture) {
			// Ground splash collects close to masonry, not on roof slabs or doors.
			float vertical = 1.0 - smoothstep(0.18, 0.65, abs(wnorm.y));
			float splash = vertical * (1.0 - smoothstep(0.12, 0.82 + 0.32*det.r, wpos.y));
			float damp = splash * (0.12 + 0.10*campus_wetness);
			base *= mix(vec3(1.0),vec3(0.30,0.23,0.13),damp);
			raw_r = mix(raw_r,0.67,splash*0.35);
		}
		env_refl_emission += campus_sky_tint * (1.0 - arch_sun) * wall_mask * (is_architecture ? 0.042 : 0.022) * (1.0 - night * 0.65);
	}

	// 4. Distant residential towers: sun/shade block separation, glass glint, warm evening lights
	if (is_residential) {
		float res_sun = smoothstep(-0.25, 0.45, dot(wnorm, sun_d));
		vec3 res_cool = mix(vec3(0.76, 0.82, 0.98), vec3(0.68, 0.68, 0.94), dusk);
		vec3 res_warm = mix(vec3(1.06, 0.99, 0.88), vec3(1.16, 0.84, 0.62), dusk);
		base *= mix(res_cool, res_warm, res_sun);

		float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));
		float glass_cue = smoothstep(0.01, 0.08, tex_col.b - tex_col.r) * (1.0 - smoothstep(0.32, 0.56, tex_luma));
		vec3 r_dir = reflect(-sight, wnorm);
		float r_sky_h = clamp(r_dir.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 res_sky_refl = mix(campus_horizon_tint, campus_sky_tint, smoothstep(0.35, 0.85, r_sky_h));
		float res_ndv = max(dot(sight, wnorm), 0.0);
		float res_fres = 0.12 + 0.88 * pow(clamp(1.0 - res_ndv, 1e-4, 1.0), 3.0);
		float res_sun_glint = pow(max(dot(r_dir, sun_d), 1e-4), 32.0);
		vec3 res_glint_col = mix(vec3(1.0, 0.96, 0.86), vec3(1.0, 0.68, 0.42), dusk);
		env_refl_emission += (res_sky_refl * 0.22 * res_fres + res_glint_col * res_sun_glint * 0.65 * (1.0 - night * 0.80)) * glass_cue;
		raw_r = mix(raw_r, 0.16, glass_cue);
		spec_val = mix(0.45, 0.82, glass_cue);

		vec2 res_cell = floor(uv * 8.0);
		float res_rnd = hash21(res_cell + floor(wpos.xz * 0.08));
		float res_lit = step(0.46, res_rnd) * glass_cue;
		vec3 res_lamp_col = mix(vec3(1.0, 0.78, 0.42), vec3(0.86, 0.92, 1.0), step(0.84, res_rnd));
		env_refl_emission += res_lamp_col * res_lit * (night * 0.95 + dusk * 0.38);
	}

	if (campus_autumn > 0.01 && wet_susceptibility > 0.45) {
		float f_up = smoothstep(0.65, 0.92, wnorm.y);
		float n_leaf = value_noise(wpos.xz * 0.55);
		float leaf_mask = f_up * smoothstep(0.74, 0.91, n_leaf) * campus_autumn * 0.50;
		base = mix(base, vec3(0.88, 0.64, 0.15), leaf_mask);
	}

	float wet_f = campus_wetness * wet_susceptibility;
	float puddle = 0.0;

	if (wet_f > 0.01) {
		float flat_up = smoothstep(0.72, 0.96, wnorm.y);
		float n = value_noise(wpos.xz * 0.14) * 0.65 + value_noise(wpos.xz * 0.45) * 0.35;
		puddle = flat_up * smoothstep(0.40, 0.66, n) * wet_f;
		base = mix(base, base * 0.50, wet_f * 0.55);
		raw_r = mix(raw_r, 0.038, puddle * 0.95);
		float wet_fres = pow(clamp(1.0 - max(dot(sight, wnorm), 0.0), 1e-4, 1.0), 3.0);
		vec3 sky_puddle = mix(campus_sky_tint, campus_horizon_tint, 0.45 + 0.35 * wet_fres);
		env_refl_emission += sky_puddle * puddle * (0.14 + 0.34 * wet_fres);
		spec_val = mix(spec_val, 0.94, puddle);
	}

	float window_light = 0.0;
	vec3 room = vec3(0.0);
	float room_seed = 0.0;
	float glass_metal = metal_val;
	if (is_glass) {
		vec2 horizontal = abs(wnorm.zx);
		vec2 bay = vec2(dot(wpos.xz, horizontal), wpos.y);
		vec2 frame = bay / vec2(1.64, 1.53);
		vec2 pane_id = floor(frame);
		vec2 f_uv = fract(frame);
		if (is_side_wing_glass) {
			// The UV island is one padded atlas tile. Don't draw a second,
			// world-aligned window grid over rotated or differently sized bays.
			pane_id = floor(UV * 4.0);
			f_uv = clamp((fract(UV * 4.0) - .02) / .96, vec2(.0), vec2(1.0));
			f_uv.y = 1.0 - f_uv.y;
			base = vec3(.085,.15,.23) * macro_mod;
		}
		// Group lights by classroom rather than turning each pane on independently.
		vec2 bank = floor(vec2(bay.x / 8.2, (wpos.y-0.16) / 3.95));
		float occupied = hash21(bank + 11.6 * horizontal);
		float pane = hash21(pane_id);
		float pane2 = hash21(pane_id + vec2(19.3, 7.1));
		room_seed = hash21(floor(pane_id * vec2(0.5, 1.0)) + vec2(3.1, 7.7));

		// Subtle per-pane glass warp for natural cloud reflection breaks
		vec3 view_n = dot(sight, wnorm) >= 0.0 ? wnorm : -wnorm;
		vec3 n_glass = normalize(view_n + vec3((pane - 0.5) * 0.048, (pane2 - 0.5) * 0.040, (pane - 0.5) * 0.048));
		float ndv = max(dot(sight, n_glass), 0.0);
		float fresnel = 0.14 + 0.86 * pow(clamp(1.0 - ndv, 1e-4, 1.0), 3.2);

		// Loop-free single-step analytical Parallax Interior Mapping into 4x4 room_atlas
		vec3 bay_u_axis = normalize(vec3(abs(wnorm.z), 0.0, abs(wnorm.x)) + vec3(0.0001, 0.0, 0.0));
		vec3 ray_in = -sight;
		float rx = dot(ray_in, bay_u_axis);
		float ry = ray_in.y;
		float rz = min(-abs(dot(ray_in, view_n)), -0.06);
		float room_depth = 0.68;
		float tx = rx > 0.0001 ? (1.0 - f_uv.x) / rx : (rx < -0.0001 ? -f_uv.x / rx : 1e4);
		float ty = ry > 0.0001 ? (1.0 - f_uv.y) / ry : (ry < -0.0001 ? -f_uv.y / ry : 1e4);
		float tz = -room_depth / rz;
		float t_hit = min(tz, min(tx, ty));
		vec2 p_hit = clamp(f_uv + vec2(rx, ry) * t_hit, vec2(0.0), vec2(1.0));
		float hit_wall = step(min(tx, ty), tz);

		float cell_idx = min(floor(room_seed * 16.0), 15.0);
		vec2 cell = is_side_wing_glass ? pane_id : vec2(mod(cell_idx, 4.0), floor(cell_idx / 4.0));
		vec2 room_uv = clamp(vec2(p_hit.x, 1.0 - p_hit.y), vec2(0.03), vec2(0.97));
		if (has_rooms) {
			room = texture(room_atlas, (cell + room_uv) / vec2(4.0, 4.0)).rgb;
			room *= mix(1.0, 0.78, hit_wall);
		}

		// Recessed window-slot AO shadow & lintel overhang
		vec2 edge_dist = min(f_uv, 1.0 - f_uv);
		float sill_ao = smoothstep(0.0, 0.14, edge_dist.y) * smoothstep(0.0, 0.10, edge_dist.x);
		float header_shade = 1.0 - smoothstep(0.72, 1.0, f_uv.y);
		float recess_ao = mix(0.48, 1.0, sill_ao * mix(0.68, 1.0, header_shade));

		// Synthesized crisp sky + cloud + sun reflection on glass facade
		vec3 refl = reflect(-sight, n_glass);
		float rh = clamp(refl.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 sky_refl = mix(campus_horizon_tint, campus_sky_tint, smoothstep(0.42, 0.86, rh));
		vec2 r_cuv = refl.xz / (abs(refl.y) + 0.34);
		float r_cloud = smoothstep(0.46, 0.78, value_noise(r_cuv * 1.8) * 0.65 + value_noise(r_cuv * 4.2 + 9.4) * 0.35);
		vec3 cloud_col = mix(vec3(1.0, 0.99, 0.97), vec3(1.0, 0.68, 0.56), dusk);
		sky_refl = mix(sky_refl, cloud_col, r_cloud * 0.68 * smoothstep(0.40, 0.68, rh));
		float sun_glint = pow(max(dot(refl, sun_d), 1e-4), 48.0);
		vec3 glint_col = mix(vec3(1.0, 0.96, 0.86), vec3(1.0, 0.68, 0.42), dusk);
		sky_refl += glint_col * sun_glint * 1.35 * (1.0 - night * 0.85);

		// 3D window frame, center vertical mullion, and upper horizontal transom bar
		float outer_frame = step(0.94, max(abs(f_uv.x - 0.5) * 2.0, abs(f_uv.y - 0.5) * 2.0));
		float center_mullion = step(0.965, 1.0 - abs(f_uv.x - 0.5) * 2.0);
		float transom_bar = step(0.968, 1.0 - abs(f_uv.y - 0.68) * 2.0);
		float mullion = is_side_wing_glass ? outer_frame : max(outer_frame, max(center_mullion, transom_bar));
		float frame_sun = smoothstep(-0.2, 0.6, dot(wnorm, sun_d));
		vec3 frame_col = mix(vec3(0.11, 0.14, 0.19), vec3(0.24, 0.27, 0.32), frame_sun);

		float high = smoothstep(1.0, 24.0, wpos.y);
		vec3 glass_body = base * mix(0.40, 0.60, pane) * mix(0.75, 1.10, high) * recess_ao;
		glass_body += room * recess_ao * mix(0.16, 0.24, 1.0 - fresnel);
		base = mix(glass_body, sky_refl * 0.74, fresnel * 0.68 * (1.0 - night * 0.62));
		base = mix(base, frame_col, mullion * 0.86);

		env_refl_emission += sky_refl * (0.08 + 0.25 * fresnel) * (1.0 - mullion * 0.90) * (1.0 - night * 0.75);
		raw_r = mix(mix(0.06, 0.13, pane), 0.44, mullion);
		glass_metal = mix(0.32, 0.56, mullion);
		spec_val = mix(0.88, 0.42, mullion);
		window_light = smoothstep(0.32,0.52,occupied) * mix(0.75,1.0,pane2) * (1.0 - mullion);
	}

	ALBEDO = base;
	ROUGHNESS = raw_r;
	METALLIC = glass_metal;
	SPECULAR = spec_val;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = mix(normal_strength, 0.05, puddle);
	}
	AO = mix(1.0, COLOR.r, 0.26);
	AO_LIGHT_AFFECT = 0.75;

	if (is_lamp_bulb) {
		EMISSION = emission_color * (0.32 + base_emission * (0.18 + campus_night_glow * 1.15));
	} else if (is_glass && (night > 0.05 || dusk > 0.05)) {
		vec3 room_lamp_col = mix(vec3(1.0, 0.76, 0.44), vec3(0.84, 0.92, 1.0), step(0.72, room_seed));
		float lit_drive = max(night, dusk * 0.35);
		EMISSION = env_refl_emission + (room + vec3(0.08)) * room_lamp_col * lit_drive * window_light * 1.15;
	} else if (base_emission > 0.01) {
		EMISSION = env_refl_emission + emission_color * base_emission;
	} else {
		EMISSION = env_refl_emission;
	}
}
