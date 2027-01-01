shader_type sky;

// v8.3 Makoto Shinkai / Cinematic Multi-Mood Sky Shader.
// Smoothly blends 2K panoramas with mathematical cobalt zeniths, luminous dusk bands,
// radiant sun aureoles, and wispy procedural clouds without JPEG chroma block artifacts.

uniform bool has_panorama = false;
uniform sampler2D panorama_tex : source_color, filter_linear;
uniform float panorama_mix : hint_range(0.0, 1.0) = 0.72;
uniform float panorama_sat : hint_range(0.5, 2.0) = 1.24;
uniform float panorama_contrast : hint_range(0.7, 1.8) = 1.14;
uniform float panorama_exposure : hint_range(0.4, 2.0) = 1.08;

uniform vec3 zenith_color : source_color = vec3(0.03, 0.28, 0.88);
uniform vec3 mid_color : source_color = vec3(0.16, 0.58, 0.98);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.91, 1.0);
uniform vec3 ground_color : source_color = vec3(0.22, 0.28, 0.36);

uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 cloud_shadow_color : source_color = vec3(0.46, 0.64, 0.88);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.93, 0.76);
uniform vec3 sun_direction = vec3(0.54, 0.59, 0.60);
uniform float sun_halo_strength : hint_range(0.0, 2.5) = 0.85;
uniform float sun_disc_strength : hint_range(0.0, 4.0) = 1.65;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_tint_mix : hint_range(0.0, 1.0) = 0.35;
uniform float star_strength : hint_range(0.0, 2.5) = 0.0;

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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.54;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = p * 2.04 + vec2(19.7, 11.3);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 sd = normalize(sun_direction);
	float sun_dot = max(dot(dir, sd), 0.0);

	// 1. Pure mathematical sky dome gradient (smooth across all altitudes)
	vec3 grad = mix(horizon_color, mid_color, smoothstep(0.0, 0.26, h));
	grad = mix(grad, zenith_color, smoothstep(0.20, 0.78, h));
	grad = mix(ground_color, grad, smoothstep(-0.10, 0.015, h));

	vec3 col = grad;
	float cloud_mask = 0.0;

	// 2. Smoothly blend panorama clouds using luminance & altitude attenuation only
	// (eliminates chroma-subsampled blue_excess keying and 8x8/16x16 JPEG blocks).
	if (has_panorama) {
		float az = (abs(dir.x) + abs(dir.z) <= 1e-5) ? 0.0 : atan(dir.x, -dir.z);
		float u = az / 6.2831853 + 0.5;
		float v = acos(clamp(h, -1.0, 1.0)) / 3.14159265;
		vec2 duv = vec2(0.0008, 0.0016);
		vec3 p0 = texture(panorama_tex, vec2(u, v)).rgb;
		vec3 p1 = texture(panorama_tex, vec2(u + duv.x, v + duv.y)).rgb;
		vec3 p2 = texture(panorama_tex, vec2(u - duv.x, v + duv.y)).rgb;
		vec3 p3 = texture(panorama_tex, vec2(u + duv.x, v - duv.y)).rgb;
		vec3 p4 = texture(panorama_tex, vec2(u - duv.x, v - duv.y)).rgb;
		vec3 pano = p0 * 0.40 + (p1 + p2 + p3 + p4) * 0.15;

		pano *= mix(1.0, panorama_exposure, 0.65);
		float pano_luma = dot(pano, vec3(0.2126, 0.7152, 0.0722));
		float soft_sat = clamp(1.0 + (panorama_sat - 1.0) * 0.25, 0.85, 1.12);
		float soft_con = clamp(1.0 + (panorama_contrast - 1.0) * 0.20, 0.90, 1.08);
		pano = mix(vec3(pano_luma), pano, soft_sat);
		pano = max((pano - 0.5) * soft_con + 0.5, vec3(0.0));

		float horizon_band = smoothstep(-0.04, 0.07, h);
		float zenith_fade = 1.0 - smoothstep(0.30, 0.74, h);
		float lum_cloud = smoothstep(0.34, 0.82, pano_luma);
		cloud_mask = clamp(lum_cloud * zenith_fade * horizon_band, 0.0, 1.0);

		vec3 styl_cloud = mix(cloud_shadow_color, cloud_lit_color, smoothstep(0.26, 0.84, pano_luma + pow(max(sun_dot, 1e-4), 5.0) * 0.30));
		vec3 blended_pano = mix(pano, styl_cloud, clamp(cloud_tint_mix * 0.75 + 0.18, 0.0, 0.88));
		float pano_weight = clamp(panorama_mix * horizon_band * zenith_fade * mix(0.26, 0.86, lum_cloud), 0.0, 0.88);
		col = mix(grad, blended_pano, pano_weight);
	}

	// 3. Crisp high-altitude procedural wispy clouds with soft silver lining
	if (h > -0.01 && cloud_amount > 0.02) {
		vec2 cuv = dir.xz / (abs(h) + 0.26);
		cuv = vec2(cuv.x * 0.62 + cuv.y * 0.18, cuv.y * 1.28 - cuv.x * 0.12);
		cuv += vec2(TIME * 0.0025, TIME * 0.001);
		float n1 = fbm(cuv * 1.45);
		float n2 = fbm(cuv * 3.8 + vec2(27.4, 14.1));
		float wisp = smoothstep(1.02 - cloud_amount * 0.58, 1.24 - cloud_amount * 0.58, n1 * 0.72 + n2 * 0.38);
		float band = smoothstep(0.0, 0.08, h) * mix(1.0, 0.38, smoothstep(0.18, 0.75, h));
		float wisp_a = clamp(wisp * band * (has_panorama ? 0.38 : 0.84), 0.0, 0.88);
		float silver_lining = pow(max(sun_dot, 1e-4), 6.0) * 0.55 + (n2 - 0.35) * 0.42;
		vec3 wisp_col = mix(cloud_shadow_color, cloud_lit_color, clamp(0.45 + silver_lining, 0.0, 1.0));
		wisp_col += sun_glow_color * pow(max(sun_dot, 1e-4), 12.0) * 0.38;
		col = mix(col, wisp_col, wisp_a);
		cloud_mask = max(cloud_mask, wisp_a);
	}

	// 4. Radiant Mie Scattering & Sun Disc Aureole
	float sd_safe = max(sun_dot, 1e-4);
	float sun_wide = pow(sd_safe, 5.0);
	float sun_mid = pow(sd_safe, 28.0);
	float sun_core = pow(sd_safe, 280.0);
	float above_horizon = smoothstep(-0.04, 0.08, h);
	col += sun_glow_color * (sun_wide * 0.24 + sun_mid * 0.58) * sun_halo_strength * above_horizon;
	col += mix(sun_glow_color, vec3(1.0, 0.99, 0.96), 0.65) * sun_core * sun_disc_strength * above_horizon;

	// Subtle luminous horizon scattering band
	float horizon_glow = exp(-abs(h - 0.015) * 14.0);
	col += horizon_color * horizon_glow * (0.14 + 0.18 * sun_wide) * smoothstep(-0.06, 0.04, h);

	// 5. Crisp twinkling star field (night & upper twilight)
	if (star_strength > 0.01 && h > 0.06) {
		float star_az = (abs(dir.x) + abs(dir.z) <= 1e-5) ? 0.0 : atan(dir.z, dir.x);
		vec2 suv = vec2(star_az * 64.0, asin(clamp(h, -1.0, 1.0)) * 128.0);
		vec2 cell = floor(suv);
		vec2 f = fract(suv) - 0.5;
		float rnd = hash21(cell);
		float star = (1.0 - smoothstep(0.0, 0.11, length(f))) * step(0.962, rnd);
		float twinkle = 0.72 + 0.28 * sin(TIME * (1.8 + rnd * 3.4) + rnd * 47.0);
		float star_fade = smoothstep(0.08, 0.45, h) * (1.0 - clamp(cloud_mask * 0.9, 0.0, 1.0));
		col += vec3(0.90, 0.95, 1.0) * star * twinkle * star_fade * star_strength;
	}

	COLOR = col;
}
