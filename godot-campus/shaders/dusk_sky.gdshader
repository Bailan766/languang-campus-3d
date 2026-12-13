shader_type sky;
// v5.0.3 low-poly dusk sky: pink-violet sunset band -> purple -> deep-blue
// star field, with slow procedural cloud wisps. Original procedural shader;
// palette inspired by the user's reference stills, no copied assets.
render_mode use_half_res_pass;

uniform vec3 horizon_color : source_color = vec3(0.98, 0.45, 0.55);
uniform vec3 mid_color : source_color = vec3(0.45, 0.30, 0.62);
uniform vec3 zenith_color : source_color = vec3(0.03, 0.06, 0.22);
uniform vec3 ground_color : source_color = vec3(0.16, 0.12, 0.24);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.52, 0.58);
uniform vec3 cloud_shadow_color : source_color = vec3(0.30, 0.20, 0.48);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.62, 0.42);
uniform float star_strength : hint_range(0.0, 2.0) = 1.0;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.62;
uniform vec3 sun_direction = vec3(-0.72, 0.10, -0.45);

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
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;

	// Vertical gradient: warm pink horizon, violet mid band, deep blue zenith.
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.28, h));
	col = mix(col, zenith_color, smoothstep(0.22, 0.75, h));
	col = mix(ground_color, col, smoothstep(-0.12, 0.015, h));

	// Low sun glow hugging the horizon.
	vec3 sd = normalize(sun_direction);
	float sun_amt = pow(max(dot(dir, sd), 0.0), 18.0);
	float sun_core = pow(max(dot(dir, sd), 0.0), 220.0);
	col += sun_glow_color * (sun_amt * 0.55 + sun_core * 0.9) * smoothstep(-0.05, 0.10, h);

	// Procedural cloud layer projected on a plane above the viewer.
	// Stretched horizontally so wisps streak like the reference stills.
	if (h > -0.02) {
		vec2 cuv = dir.xz / (abs(h) + 0.22);
		cuv = vec2(cuv.x * 0.55 + cuv.y * 0.22, cuv.y * 1.35 - cuv.x * 0.10);
		cuv += vec2(TIME * 0.004, TIME * 0.0015);
		float n = fbm(cuv * 1.6);
		float n2 = fbm(cuv * 4.2 + 31.7);
		float density = smoothstep(1.0 - cloud_amount, 1.15 - cloud_amount, n * 0.78 + n2 * 0.34);
		// Clouds are densest near the horizon band, thinning to wisps overhead.
		float band = mix(1.0, 0.35, smoothstep(0.05, 0.65, h));
		float cloud_a = clamp(density * band, 0.0, 0.92);
		// Lit pink undersides near horizon, violet shadow higher up.
		vec3 cloud_col = mix(cloud_lit_color, cloud_shadow_color, smoothstep(0.0, 0.55, h));
		cloud_col *= 0.82 + 0.36 * n2;
		cloud_col += sun_glow_color * sun_amt * 0.35;
		col = mix(col, cloud_col, cloud_a * smoothstep(-0.02, 0.06, h));

		// Stars fade in above the sunset band, twinkling gently.
		vec2 suv = vec2(atan(dir.z, dir.x) * 57.0, asin(clamp(h, -1.0, 1.0)) * 114.0);
		vec2 cell = floor(suv);
		vec2 f = fract(suv) - 0.5;
		float rnd = hash21(cell);
		float star = smoothstep(0.10, 0.0, length(f)) * step(0.965, rnd);
		float twinkle = 0.75 + 0.25 * sin(TIME * (1.5 + rnd * 3.0) + rnd * 40.0);
		float star_fade = smoothstep(0.12, 0.55, h) * (1.0 - cloud_a);
		col += vec3(0.92, 0.95, 1.0) * star * twinkle * star_fade * star_strength;
	}

	COLOR = col;
}
