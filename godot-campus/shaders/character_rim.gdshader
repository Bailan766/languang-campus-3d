shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform bool has_albedo = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float specular_val : hint_range(0.0, 1.0) = 0.20;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.14;
uniform bool skin = false;
uniform float blink : hint_range(0.0, 1.0) = 0.0;

global uniform vec3 campus_sun_dir;
global uniform float campus_rim_strength;

// The student face is projected over 205 x 220 mm. Compress just the painted
// lids towards the lower lid, holding brows, cheeks and nose in place.
vec2 blink_uv(vec2 uv) {
	float dx = abs(abs(uv.x - 0.5) * 205.0 - 31.5);
	float dy = (uv.y - 0.495) * 220.0 - 8.0;
	float amount = blink * (1.0 - smoothstep(12.0, 18.0, dx));
	float extent = dy < 0.0 ? 10.0 : 5.0;
	float edge = extent + 6.0;
	float lid = extent * (1.0 - 0.93 * amount);
	float mapped = min(abs(dy) / lid, 1.0) * extent;
	mapped += clamp((abs(dy) - lid) / (edge - lid), 0.0, 1.0) * 6.0;
	uv.y += sign(dy) * (mapped - min(abs(dy), edge)) / 220.0;
	return uv;
}

void fragment() {
	vec2 uv = blink > 0.0 ? blink_uv(UV) : UV;
	vec3 tex = has_albedo ? texture(albedo_tex, uv).rgb : vec3(1.0);
	ALBEDO = tex * albedo_tint.rgb * COLOR.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = specular_val;

	// Use the interpolated, skinned view-space normal, including nonuniform scale.
	vec3 n = normalize(NORMAL);
	vec3 world_n = mat3(INV_VIEW_MATRIX) * n;
	if (skin) {
		// Tilt vertical surfaces slightly towards skylight. Keep the chin and
		// brow contours, real cast shadows and night-time darkness intact.
		float wrap = 0.13 * (1.0 - abs(world_n.y));
		n = normalize(n + mat3(VIEW_MATRIX) * vec3(0.0, wrap, 0.0));
	}
	NORMAL = n;
	// The built-in rim follows light colour and attenuation, never self-lights.
	float sun_side = smoothstep(-0.12, 0.65, dot(world_n, campus_sun_dir));
	RIM = skin ? 0.0 : rim_amount * sun_side * clamp(campus_rim_strength, 0.0, 1.0);
	RIM_TINT = 0.72;
}
