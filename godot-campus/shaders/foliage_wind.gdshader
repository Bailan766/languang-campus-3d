shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float campus_autumn;
global uniform float campus_wind;
global uniform float campus_wetness;
global uniform float campus_dusk;

uniform bool has_albedo = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.82;
uniform float sway_amp : hint_range(0.0, 0.4) = 0.08;
uniform bool is_foliage = true;
uniform bool is_flag = false;
uniform bool is_bunting = false;

varying vec3 v_world;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = w;
	float t = TIME * 1.85;
	float w_str = max(0.0, campus_wind);
	if (is_flag) {
		float wave = sin(UV.x * 8.0 - TIME * 5.2) * 0.14 + sin(UV.x * 15.0 - TIME * 7.8) * 0.05;
		float pin = smoothstep(0.04, 0.95, UV.x);
		VERTEX.z += wave * pin * w_str;
		VERTEX.y += cos(UV.x * 6.0 - TIME * 4.1) * 0.04 * pin * w_str;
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

void fragment() {
	vec4 tex = albedo_tint;
	if (has_albedo) {
		tex *= texture(albedo_tex, UV);
	}
	vec3 col = tex.rgb * COLOR.rgb;
	if (is_foliage && campus_autumn > 0.01) {
		// Douyin real autumn ginkgo / amber foliage tint
		float h_var = fract(sin(dot(floor(v_world.xz * 0.25), vec2(12.9898, 78.233))) * 43758.5453);
		vec3 gold_leaf = mix(vec3(0.92, 0.72, 0.16), vec3(0.84, 0.42, 0.14), h_var * 0.65);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, gold_leaf * (0.68 + lum * 0.75), campus_autumn * 0.86);
	}
	// v5.0.3: saturated deep-green canopy blocks against the dusk sky.
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	if (is_foliage) {
		float lum1 = dot(col, vec3(0.299, 0.587, 0.114));
		col = clamp(mix(vec3(lum1), col, 1.45), 0.0, 1.15);
		vec3 deep_green = vec3(0.05, 0.30, 0.12) * (0.55 + lum1 * 1.15);
		col = mix(col, deep_green, (0.38 * dusk + 0.12) * (1.0 - clamp(campus_autumn, 0.0, 1.0) * 0.85));
		col = mix(col, floor(col * 6.0 + 0.5) / 6.0, 0.5);
	}
	ALBEDO = col * mix(1.0, 0.82, clamp(campus_wetness, 0.0, 1.0) * 0.5);
	ROUGHNESS = mix(roughness_val, 0.36, clamp(campus_wetness, 0.0, 1.0) * 0.7);
	METALLIC = 0.0;
}
