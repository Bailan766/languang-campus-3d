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
uniform float sway_amp : hint_range(0.0, 0.4) = 0.032;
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
	v_wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	season = INSTANCE_CUSTOM.xy;
	v_fold = 0.0;
	float t = TIME * 1.12;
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
	} else {
		// All three normalized tree parts share the same low-frequency bend.
		// Use the instance origin for phase so branch joints stay together.
		float phase = t + dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.29));
		float bend = smoothstep(0.28, 1.0, VERTEX.y) * min(w_str, 1.5);
		VERTEX.xz += vec2(sin(phase), 0.55 * cos(phase * 0.83)) * (0.0032 * bend);
		if (is_foliage) {
			// glTF V runs down the atlas. Pin the stem of either tile row.
			float tip = 1.0 - smoothstep(0.02, 0.93, fract(UV.y * 2.0));
			float flutter = sin(t * 2.6 + dot(w, vec3(1.8, 1.2, 1.6)));
			VERTEX.xz += vec2(1.0, 0.48) * (flutter * tip * sway_amp * 0.077 * min(w_str, 1.5));
		}
	}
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
			// Follow the sprig tint rather than imposing square patches on the crown.
			float h_var = smoothstep(0.47, 0.92, COLOR.g);
			vec3 gold_leaf = mix(vec3(0.77, 0.405, 0.136), vec3(1.0, 0.765, 0.425), season.y * 0.45 + h_var * 0.55);
			// Preserve the dark veins and twig silhouette within each spray.
			float leaf_mask = smoothstep(0.018, 0.068, luma);
			col = mix(col, gold_leaf * (0.28 + luma * 1.66), campus_autumn * step(0.5, season.x) * leaf_mask * 0.96);
		}

		vec3 sss_hue = mix(vec3(0.38, 0.54, 0.22), vec3(0.99, 0.72, 0.36), campus_autumn * step(0.5, season.x));
		sss_hue = mix(sss_hue, vec3(0.94, 0.62, 0.42), dusk * 0.65);
		sss_hue = mix(sss_hue, vec3(0.98, 0.96, 0.94), petal * 0.85);
		emissive_sss = sss_hue * translucency * (0.07 + 0.07 * sunlit + 0.10 * petal);
		BACKLIGHT = mix(col * vec3(0.54, 0.64, 0.32), sss_hue * 0.62, 0.45) + vec3(0.02, 0.03, 0.01);
	} else if (is_wood) {
		// Stem-following grain, including the painted base. The shared noise
		// texture averages 0.90. UV wraps once around each swept wood ring.
		vec2 grain_uv = UV * vec2(1.0, 0.12);
		float grain = texture(grain_tex, grain_uv).r;
		vec2 ridge_uv = grain_uv * vec2(3.0, 1.9);
		ridge_uv.x += (grain - 0.90) * 0.22;
		float ridge = texture(grain_tex, ridge_uv).r;
		float neighbor = texture(grain_tex, ridge_uv + vec2(0.009, 0.0)).r;
		float relief = mix(1.0, 0.42, smoothstep(0.22, 0.36, col.r));
		vec3 up_ref = abs(wnorm.y) > 0.92 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		vec3 horiz_t = normalize(cross(up_ref, wnorm));
		vec3 bumped_wnorm = normalize(wnorm + horiz_t * ((ridge - neighbor) * 4.5 * relief));
		NORMAL = normalize((VIEW_MATRIX * vec4(bumped_wnorm, 0.0)).xyz);
		float furrow = smoothstep(0.82, 0.97, ridge * 0.68 + grain * 0.32);
		col *= mix(1.0, 0.61 + 0.68 * furrow, relief) * mix(0.65, 1.0, smoothstep(0.0, 0.42, v_world.y));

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
