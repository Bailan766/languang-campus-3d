shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float campus_autumn;
global uniform float campus_wind;
global uniform float campus_wetness;

uniform bool has_albedo = false;
uniform bool alpha_cutout = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.82;
uniform float sway_amp : hint_range(0.0, 0.4) = 0.08;
uniform bool is_foliage = true;
uniform bool is_wood = false;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform bool is_flag = false;
uniform bool is_bunting = false;

varying vec3 v_world;
varying vec2 season;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = w;
	season = INSTANCE_CUSTOM.xy;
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

// Mirror the interior of the scanned bark island. The surrounding atlas
// padding is stretched to the outermost texel and must never be projected.
vec3 sample_bark(vec2 coord) {
	vec2 tile = 1.0 - abs(fract(coord * 0.5) * 2.0 - 1.0);
	return texture(albedo_tex, vec2(0.064,0.47)+tile*vec2(0.102,0.398)).rgb;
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
		// Keep opaque trunks and pennants in the depth pass too.
		if (tex.a < 0.41) { discard; }
	}
	vec3 col = tex.rgb * COLOR.rgb;
	if (is_foliage) {
		float shade = dot(col, vec3(0.30, 0.57, 0.13));
		float sunlit = smoothstep(2.4, 10.5, v_world.y);
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		float petal = smoothstep(0.39, 0.79, min(tex.r, tex.b));
		col = mix(col, tex.rgb*0.96, petal);
		col *= mix(0.88, 1.13, rim);
		col = mix(col, vec3(shade), 0.21) * mix(vec3(1.02, 0.93, 0.84), vec3(1.27, 1.10, 0.91), sunlit);
	} else if (is_wood) {
		vec2 grain_uv = vec2(v_world.x*1.2 + v_world.z*1.7, v_world.y*0.28);
		float grain = texture(grain_tex, grain_uv).r;
		if (has_albedo) {
			vec3 n = abs((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
			vec3 weights = n*n*n*n;
			weights /= max(dot(weights,vec3(1.0)),0.001);
			vec3 q = v_world * vec3(1.9,0.52,1.9);
			q.xz += vec2(2.65,3.8)*(grain-0.90);
			vec3 bark = sample_bark(q.zy)*weights.x + sample_bark(q.xy)*weights.z;
			bark += sample_bark(q.xz)*weights.y;
			col = mix(col, bark * vec3(0.85,0.83,0.77),0.84);
		}
		float pore = texture(grain_tex, grain_uv*vec2(5.4, 2.2)).r;
		col *= clamp(1.0+(pore-0.9)*2.5,0.71,1.27);
		col *= (0.67 + 0.52*grain) * mix(0.42, 1.0, smoothstep(0.0, 0.74, v_world.y));
	}
	if (is_foliage && campus_autumn > 0.01) {
		// Douyin real autumn ginkgo / amber foliage tint
		float h_var = fract(sin(dot(floor(v_world.xz * 0.25), vec2(12.9898, 78.233))) * 43758.5453);
		vec3 gold_leaf = mix(vec3(0.91, 0.62, 0.09), vec3(0.68, 0.19, 0.045), season.y * 0.70 + h_var * 0.30);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, gold_leaf * (0.21 + lum * 1.65), campus_autumn * step(0.5, season.x) * (0.78 + 0.19 * season.y));
	}
	ALBEDO = col * mix(1.0, 0.82, clamp(campus_wetness, 0.0, 1.0) * 0.5);
	if (is_foliage) {
		BACKLIGHT = col * vec3(0.60, 0.49, 0.21) + vec3(0.031, 0.037, 0.008);
	}
	ROUGHNESS = mix(roughness_val, 0.36, clamp(campus_wetness, 0.0, 1.0) * 0.7);
	SPECULAR = is_foliage ? 0.27 : 0.20;
	METALLIC = 0.0;
}
