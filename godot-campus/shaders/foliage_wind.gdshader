shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float campus_autumn;
global uniform float campus_wind;
global uniform float campus_wetness;
global uniform float campus_dusk;
global uniform vec3 campus_sun_dir;
global uniform vec3 campus_sky_tint;

uniform bool has_albedo = false;
uniform bool alpha_cutout = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.74;
uniform float sway_amp : hint_range(0.0, 0.4) = 0.08;
uniform bool is_foliage = true;
uniform bool is_wood = false;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform bool is_flag = false;
uniform bool is_bunting = false;

varying vec3 v_world;
varying vec3 v_wnorm;
varying vec2 season;
varying float v_fold;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = w;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	season = INSTANCE_CUSTOM.xy;
	v_fold = 0.0;
	float t = TIME * 1.85;
	float w_str = max(0.0, campus_wind);
	if (is_flag) {
		float wave = sin(UV.x * 8.0 - TIME * 5.2) * 0.14 + sin(UV.x * 15.0 - TIME * 7.8) * 0.05;
		float wave_d = cos(UV.x * 8.0 - TIME * 5.2) * 0.75 + cos(UV.x * 15.0 - TIME * 7.8) * 0.35;
		float pin = smoothstep(0.04, 0.95, UV.x);
		VERTEX.z += wave * pin * w_str;
		VERTEX.y += cos(UV.x * 6.0 - TIME * 4.1) * 0.04 * pin * w_str;
		v_fold = wave_d * pin;
	} else if (is_bunting) {
		float flutter = sin(w.x * 1.7 + w.z * 1.3 + TIME * 4.2) * 0.045;
		VERTEX.z += flutter * w_str;
		VERTEX.x += flutter * 0.4 * w_str;
	} else if (is_foliage) {
		float height_w = smoothstep(0.18, 0.92, VERTEX.y);
		float gx = sin(t + w.x * 0.45 + w.z * 0.35) + 0.45 * sin(t * 2.3 + VERTEX.y * 5.0);
		float gz = cos(t * 0.9 + w.z * 0.48 - w.x * 0.25);
		VERTEX.x += gx * sway_amp * height_w * w_str * 0.35;
		VERTEX.z += gz * sway_amp * height_w * w_str * 0.30;
	}
}

// Mirror the interior of the scanned bark island. The surrounding atlas
// padding is stretched to the outermost texel and must never be projected.
vec3 sample_bark(vec2 coord) {
	vec2 tile = 1.0 - abs(fract(coord * 0.5) * 2.0 - 1.0);
	return texture(albedo_tex, vec2(0.064, 0.47) + tile * vec2(0.102, 0.398)).rgb;
}

void fragment() {
	vec4 tex = albedo_tint;
	if (has_albedo) {
		vec2 uv = UV;
		if (is_foliage && uv.x < 0.5 && uv.y > 0.5 && (season.y > 0.54 || campus_autumn > 0.38)) {
			uv.y -= 0.5;
		}
		tex *= texture(albedo_tex, uv);
	}
	if (alpha_cutout && has_albedo) {
		if (tex.a < 0.40) { discard; }
	}
	vec3 col = tex.rgb * COLOR.rgb;
	vec3 sun_d = normalize(campus_sun_dir);
	vec3 wnorm = normalize(v_wnorm);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world);
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	vec3 emissive_sss = vec3(0.0);

	if (is_flag) {
		// Realistic cloth fold shading on the fluttering crimson flag
		float fold_shade = clamp(1.0 + v_fold * 0.26, 0.72, 1.24);
		col *= fold_shade;
		col += vec3(0.14, 0.03, 0.01) * max(0.0, v_fold);
	} else if (is_foliage) {
		// Natural deep-emerald canopy shadows + warm olive sunlit leaves + soft ivory blossom translucency (Ref #3)
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float sunlit = smoothstep(1.8, 9.2, v_world.y);
		float sun_dot = clamp(dot(wnorm, sun_d) * 0.5 + 0.5, 0.0, 1.0);
		float light_mix = clamp(sunlit * 0.55 + sun_dot * 0.45, 0.0, 1.0);
		float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 1e-4, 1.0), 1.8);
		float petal = smoothstep(0.42, 0.76, min(tex.r, tex.b));

		vec3 natural_leaf = mix(vec3(luma), col, 0.94);
		vec3 shade_tint = mix(vec3(0.62, 0.78, 0.68), vec3(0.56, 0.62, 0.82), dusk);
		vec3 sun_tint = mix(vec3(0.98, 1.02, 0.78), vec3(1.12, 0.84, 0.62), dusk);
		col = natural_leaf * mix(shade_tint, sun_tint, light_mix);

		// Soft ivory / pale-blossom clusters
		vec3 petal_col = mix(vec3(0.98, 0.97, 0.94), vec3(1.02, 0.92, 0.94), 0.30 + 0.30 * rim);
		col = mix(col, tex.rgb * petal_col * 1.04, petal);
		col *= mix(0.90, 1.08, rim);

		// Restrained backlit subsurface scattering through canopy & blossoms
		float sun_through = pow(max(dot(-view_world, sun_d), 1e-4), 2.4);
		float looking_up = smoothstep(0.05, 0.65, -view_world.y);
		float translucency = clamp(sun_through * 0.72 + looking_up * 0.34 + rim * 0.18, 0.0, 1.10);

		if (campus_autumn > 0.01) {
			float h_var = fract(sin(dot(floor(v_world.xz * 0.25), vec2(12.9898, 78.233))) * 43758.5453);
			vec3 gold_leaf = mix(vec3(0.94, 0.66, 0.12), vec3(0.80, 0.24, 0.06), season.y * 0.70 + h_var * 0.30);
			float lum = dot(col, vec3(0.299, 0.587, 0.114));
			col = mix(col, gold_leaf * (0.28 + lum * 1.56), campus_autumn * step(0.5, season.x) * (0.80 + 0.18 * season.y));
		}

		vec3 sss_hue = mix(vec3(0.38, 0.54, 0.22), vec3(0.94, 0.58, 0.16), campus_autumn * step(0.5, season.x));
		sss_hue = mix(sss_hue, vec3(0.94, 0.62, 0.42), dusk * 0.65);
		sss_hue = mix(sss_hue, vec3(0.98, 0.96, 0.94), petal * 0.85);
		emissive_sss = sss_hue * translucency * (0.07 + 0.07 * sunlit + 0.10 * petal);
		BACKLIGHT = mix(col * vec3(0.54, 0.64, 0.32), sss_hue * 0.62, 0.45) + vec3(0.02, 0.03, 0.01);
	} else if (is_wood) {
		// Deep-relief bark ridges/furrows & warm sun / cool shadow temperature separation (Ref #3)
		vec2 grain_uv = vec2(v_world.x * 1.4 + v_world.z * 1.9, v_world.y * 0.24);
		float grain = texture(grain_tex, grain_uv).r;
		vec2 ridge_uv = grain_uv * vec2(3.6, 1.4);
		float bark_h0 = texture(grain_tex, ridge_uv).r;
		float bark_hx = texture(grain_tex, ridge_uv + vec2(0.035, 0.0)).r;
		float bark_hy = texture(grain_tex, ridge_uv + vec2(0.0, 0.035)).r;
		float pore = texture(grain_tex, grain_uv * vec2(8.8, 3.6)).r;

		if (has_albedo) {
			vec3 n = abs(wnorm);
			vec3 weights = n * n * n * n;
			weights /= max(dot(weights, vec3(1.0)), 0.001);
			vec3 q = v_world * vec3(1.9, 0.52, 1.9);
			q.xz += vec2(2.65, 3.8) * (grain - 0.90);
			vec3 bark = sample_bark(q.zy) * weights.x + sample_bark(q.xy) * weights.z;
			bark += sample_bark(q.xz) * weights.y;
			col = mix(col, bark * vec3(1.02, 0.90, 0.76), 0.86);
		}

		// World-space bump perturbation along trunk circumference and vertical fissures
		vec3 up_ref = abs(wnorm.y) > 0.92 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		vec3 horiz_t = normalize(cross(up_ref, wnorm));
		vec3 vert_b = normalize(cross(wnorm, horiz_t));
		vec3 bumped_wnorm = normalize(wnorm + horiz_t * ((bark_h0 - bark_hx) * 4.8) + vert_b * ((bark_h0 - bark_hy) * 2.2));
		NORMAL = normalize((VIEW_MATRIX * vec4(bumped_wnorm, 0.0)).xyz);

		// Deep furrow crevice darkening & ridge contrast
		float furrow = smoothstep(0.78, 0.98, bark_h0 * 0.60 + pore * 0.40);
		col *= mix(0.56, 1.18, furrow) * (0.74 + 0.42 * grain) * mix(0.60, 1.04, smoothstep(0.0, 0.90, v_world.y));

		// Warm sunlit bark ridges vs cool sky-lit shadow crevices
		float sun_face = clamp(dot(bumped_wnorm, sun_d) * 0.5 + 0.5, 0.0, 1.0);
		vec3 bark_cool = mix(vec3(0.74, 0.80, 0.92), vec3(0.68, 0.70, 0.90), dusk);
		vec3 bark_warm = mix(vec3(1.12, 1.01, 0.86), vec3(1.20, 0.88, 0.66), dusk);
		col *= mix(bark_cool, bark_warm, sun_face);
		col += campus_sky_tint * (1.0 - sun_face) * 0.032;
	}

	ALBEDO = col * mix(1.0, 0.82, clamp(campus_wetness, 0.0, 1.0) * 0.5);
	EMISSION = emissive_sss;
	ROUGHNESS = mix(is_foliage ? 0.70 : (is_wood ? 0.84 : roughness_val), 0.34, clamp(campus_wetness, 0.0, 1.0) * 0.7);
	SPECULAR = is_foliage ? 0.30 : (is_flag ? 0.28 : 0.22);
	METALLIC = 0.0;
}
