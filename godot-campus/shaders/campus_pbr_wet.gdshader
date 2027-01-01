shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// v6.0.0 Photorealistic Campus Shader (Desktop Forward+):
// Macro weathering detail layer + genuine daylight PBR + real rain puddles + warm evening interior glass.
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
uniform sampler2D room_atlas : source_color, filter_linear_mipmap;
uniform bool has_rooms = false;
uniform bool is_lamp_bulb = false;

global uniform float campus_wetness;
global uniform float campus_night_glow;
global uniform float campus_autumn;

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
	float macro_mod = mix(1.0, det.r, detail_strength * 1.4);
	vec3 base = tex_col * tint_color.rgb * macro_mod * mix(vec3(1.0), COLOR.rgb, 0.68);
	if (wet_susceptibility > 0.5 && wnorm.y > 0.7) {
		float age = value_noise(wpos.xz*0.092) * 0.63 + value_noise(wpos.xz*0.39)*0.37;
		float grit = value_noise(wpos.xz*2.4);
		base *= mix(vec3(0.79,0.81,0.83), vec3(1.19,1.13,1.05), age) * (0.91+0.18*grit);
	}

	if (campus_autumn > 0.01 && wet_susceptibility > 0.45) {
		float f_up = smoothstep(0.65, 0.92, wnorm.y);
		float n_leaf = value_noise(wpos.xz * 0.55);
		float leaf_mask = f_up * smoothstep(0.76, 0.92, n_leaf) * campus_autumn * 0.45;
		base = mix(base, vec3(0.82, 0.62, 0.16), leaf_mask);
	}

	float raw_r = clamp(has_rough ? texture(rough_tex, uv).r : rough_val, 0.04, 0.98);
	float wet_f = campus_wetness * wet_susceptibility;
	float puddle = 0.0;
	if (wet_f > 0.01) {
		float flat_up = smoothstep(0.72, 0.96, wnorm.y);
		float n = value_noise(wpos.xz * 0.14) * 0.65 + value_noise(wpos.xz * 0.45) * 0.35;
		puddle = flat_up * smoothstep(0.42, 0.68, n) * wet_f;
		base = mix(base, base * 0.52, wet_f * 0.55);
		raw_r = mix(raw_r, 0.045, puddle * 0.94);
	}

	float window_light = 0.0;
	vec3 room = vec3(0.0);
	if (is_glass) {
		vec2 horizontal = abs(wnorm.zx);
		vec2 bay = vec2(dot(wpos.xz, horizontal), wpos.y);
		vec2 frame = bay / vec2(1.64, 1.53);
		float pane = hash21(floor(frame));
		float room_id = hash21(floor(frame * 0.5));
		vec3 sight = normalize(CAMERA_POSITION_WORLD - wpos);
		float edge = pow(1.0 - abs(dot(sight, wnorm)), 3.0);
		vec2 shift = vec2(dot(sight.xz, horizontal), sight.y) * 0.26;
		vec2 coord = clamp(fract(frame*0.5) - shift, vec2(0.015), vec2(0.985));
		vec2 cell = vec2(step(0.5, room_id), step(0.5, fract(room_id*2.0)));
		if (has_rooms) { room = texture(room_atlas, (cell+coord)*0.5).rgb; }
		float high = smoothstep(1.0, 25.0, wpos.y);
		base *= mix(0.63, 0.96, pane) * mix(0.63, 1.20, high);
		base += room * vec3(0.055, 0.073, 0.079) * (1.0-edge);
		raw_r = mix(0.14, 0.23, pane);
		window_light = smoothstep(0.28, 0.55, room_id);
	}
	ALBEDO = base;
	ROUGHNESS = raw_r;
	METALLIC = metal_val;
	SPECULAR = is_glass ? 0.47 : mix(0.48, 0.90, puddle);
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = mix(normal_strength, 0.05, puddle);
	}
	AO = mix(1.0, COLOR.r, 0.22);
	AO_LIGHT_AFFECT = 0.70;

	if (is_lamp_bulb) {
		EMISSION = emission_color * (0.25 + base_emission * campus_night_glow);
	} else if (is_glass && campus_night_glow > 0.05) {
		EMISSION = (room+vec3(0.06)) * vec3(1.0, 0.74, 0.43) * campus_night_glow * window_light;
	} else if (base_emission > 0.01) {
		EMISSION = emission_color * base_emission;
	}
}
