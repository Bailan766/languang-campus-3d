shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float campus_wetness;
global uniform float campus_night_glow;
global uniform float campus_dusk;

uniform bool has_albedo = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_normal = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_rough = false;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool has_interior = false;
uniform sampler2D interior_tex : source_color, filter_linear_mipmap;

uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.02, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.65;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.85;
uniform float base_emission : hint_range(0.0, 5.0) = 0.0;
uniform vec3 emission_color : source_color = vec3(1.0, 0.94, 0.80);

uniform bool is_glass = false;
uniform bool is_lamp_bulb = false;
uniform bool is_ground = false;

varying vec3 world_pos;
varying vec3 world_norm;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 base = albedo_tint;
	if (has_albedo) {
		base *= texture(albedo_tex, UV);
	}

	float rough = roughness_val;
	if (has_rough) {
		rough *= texture(rough_tex, UV).g;
	}

	float ao = mix(1.0, clamp(COLOR.r, 0.42, 1.0), ao_strength);
	vec3 col = base.rgb * ao;
	// v5.0.3 low-poly grade: flatten texture noise into posterized colour
	// blocks and push saturation (strongest at dusk, mild by day).
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	float lum0 = dot(col, vec3(0.299, 0.587, 0.114));
	col = clamp(mix(vec3(lum0), col, 1.0 + 0.38 * dusk + 0.12), 0.0, 1.2);
	vec3 poster = floor(col * 7.0 + 0.5) / 7.0;
	col = mix(col, poster, 0.45 + 0.30 * dusk);
	float met = metallic_val;

	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).xyz;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	// CS2 Rain / Wetness puddles + raindrop micro-ripples
	float wet = clamp(campus_wetness, 0.0, 1.0);
	if (wet > 0.01 && !is_glass && !is_lamp_bulb) {
		float up_face = smoothstep(0.45, 0.92, world_norm.y);
		float n_puddle = value_noise(world_pos.xz * 0.14) * 0.65 + value_noise(world_pos.xz * 0.42) * 0.35;
		float puddle = up_face * smoothstep(0.44 - wet * 0.24, 0.66 - wet * 0.18, n_puddle) * wet;
		// Darken wet masonry/stone & sharpen puddle SSR reflection
		col *= mix(1.0, 0.68, up_face * wet * 0.72 + (1.0 - up_face) * wet * 0.25);
		rough = mix(rough, 0.05, puddle * 0.94);
		rough = mix(rough, max(0.18, rough * 0.55), wet * 0.55 * (1.0 - puddle));
		if (puddle > 0.15) {
			float r1 = sin(length(fract(world_pos.xz * 1.4) - 0.5) * 32.0 - TIME * 7.5);
			float r2 = sin(length(fract(world_pos.xz * 1.9 + 0.37) - 0.5) * 28.0 - TIME * 6.2);
			vec3 n_rip = normalize(vec3((r1 + r2) * 0.04 * puddle, (r1 - r2) * 0.04 * puddle, 1.0));
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n_rip.x, 1.0, n_rip.y, 0.0)).xyz, 0.18 * puddle));
		}
	}

	// v5.0.3: damp ground mirrors the pink-violet sky (fake reflection
	// gradient + puddle sparkle, cheap enough for mobile).
	if (dusk > 0.01 && !is_glass && !is_lamp_bulb) {
		float up_face2 = smoothstep(0.45, 0.92, world_norm.y);
		float sheen_n = value_noise(world_pos.xz * 0.10) * 0.6 + value_noise(world_pos.xz * 0.33) * 0.4;
		float sheen = up_face2 * smoothstep(0.38, 0.78, sheen_n) * dusk;
		vec3 sky_mirror = mix(vec3(0.55, 0.30, 0.52), vec3(0.98, 0.50, 0.55), sheen_n);
		col = mix(col, sky_mirror * (0.55 + 0.45 * lum0), sheen * 0.42);
		rough = mix(rough, 0.16, sheen * 0.75);
	}

	// Glass Interior Mapping depth + Evening Self-Study Night Glow (#校园晚自习)
	vec3 em = emission_color * base_emission;
	float night = clamp(campus_night_glow, 0.0, 1.0);
	if (is_glass) {
		vec3 room_sample = vec3(0.86, 0.84, 0.76);
		if (has_interior) {
			vec3 v_dir = normalize(world_pos - CAMERA_POSITION_WORLD);
			vec2 cell_uv = vec2((world_pos.x + world_pos.z) * 0.24, world_pos.y * 0.29);
			vec2 par_uv = fract(cell_uv) * 0.5 + floor(mod(cell_uv, 2.0)) * 0.5;
			par_uv += vec2(v_dir.x + v_dir.z, -v_dir.y) * 0.035;
			room_sample = texture(interior_tex, fract(par_uv)).rgb;
		}
		float lit_var = 0.65 + 0.35 * step(0.18, hash21(floor(vec2(world_pos.x + world_pos.z, world_pos.y) * 0.28)));
		col = mix(col, room_sample * 0.45, 0.25 + 0.35 * night);
		em += room_sample * (0.04 + night * 1.35 * lit_var);
		rough = mix(0.06, 0.03, wet);
	} else if (is_lamp_bulb) {
		em += vec3(1.0, 0.74, 0.40) * (0.15 + night * 4.5);
	}

	ALBEDO = col;
	ALPHA = 1.0;
	ROUGHNESS = clamp(rough, 0.03, 0.99);
	METALLIC = met;
	EMISSION = em;
}
