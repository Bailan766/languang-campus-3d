shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Opaque character & NPC shader with Skeleton3D skinning support and
// sun-direction warm rim lighting (Ref #5) compatible with forward_plus and gl_compatibility.
uniform bool has_albedo = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float specular_val : hint_range(0.0, 1.0) = 0.22;
uniform float rim_power : hint_range(1.0, 8.0) = 2.6;
uniform float rim_amount : hint_range(0.0, 2.0) = 0.65;

global uniform vec3 campus_sun_dir;
global uniform vec3 campus_rim_color;
global uniform float campus_rim_strength;
global uniform vec3 campus_sky_tint;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = has_albedo ? texture(albedo_tex, UV) : vec4(1.0);
	vec3 col = tex.rgb * albedo_tint.rgb * COLOR.rgb;

	vec3 sight = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 wn = normalize(wnorm);
	if (dot(sight, wn) < 0.0) {
		wn = -wn;
	}
	vec3 sun_d = normalize(campus_sun_dir);

	float ndv = clamp(dot(sight, wn), 0.0, 1.0);
	float fresnel = pow(clamp(1.0 - ndv, 1e-4, 1.0), rim_power);
	float sun_side = smoothstep(-0.35, 0.65, dot(wn, sun_d));
	float up_bias = smoothstep(-0.45, 0.55, wn.y);
	float backlit = pow(max(dot(-sight, sun_d), 1e-4), 2.0);
	float rim_mask = fresnel * (0.42 + 0.58 * sun_side) * (0.65 + 0.35 * up_bias) * (1.0 + 0.35 * backlit);

	vec3 rim_light = campus_rim_color * rim_mask * rim_amount * clamp(campus_rim_strength, 0.0, 2.0);
	vec3 sky_bounce = campus_sky_tint * fresnel * (1.0 - sun_side) * 0.04;

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = specular_val;
	EMISSION = rim_light + sky_bounce;
}
