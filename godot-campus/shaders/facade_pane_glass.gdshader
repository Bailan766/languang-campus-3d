shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Dedicated transparent clerestory glass shader for the 108 teaching-wing panes
// (Mat_FacadePane): Fresnel sky/sun glint with translucent ALPHA so classroom interiors remain visible.
uniform vec4 tint_color : source_color = vec4(0.32, 0.47, 0.58, 0.46);
uniform float base_alpha : hint_range(0.05, 0.95) = 0.46;
uniform float rough_val : hint_range(0.02, 0.50) = 0.08;

global uniform float campus_night_glow;
global uniform float campus_dusk;
global uniform vec3 campus_sun_dir;
global uniform vec3 campus_sky_tint;
global uniform vec3 campus_horizon_tint;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 sight = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 n = dot(sight, wnorm) >= 0.0 ? normalize(wnorm) : -normalize(wnorm);
	float ndv = clamp(dot(sight, n), 0.0, 1.0);
	float fresnel = pow(clamp(1.0 - ndv, 1e-4, 1.0), 3.0);

	vec3 sun_d = normalize(campus_sun_dir);
	vec3 refl = reflect(-sight, n);
	float rh = clamp(refl.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 sky_refl = mix(campus_horizon_tint, campus_sky_tint, smoothstep(0.38, 0.85, rh));

	float dusk = clamp(campus_dusk, 0.0, 1.0);
	float night = clamp(campus_night_glow, 0.0, 1.0);
	float sun_glint = pow(max(dot(refl, sun_d), 1e-4), 42.0);
	vec3 glint_col = mix(vec3(1.0, 0.96, 0.86), vec3(1.0, 0.68, 0.42), dusk);

	vec3 glass_col = mix(tint_color.rgb * 0.78, sky_refl * 0.85, clamp(0.18 + 0.62 * fresnel, 0.0, 0.85) * (1.0 - night * 0.70));

	ALBEDO = glass_col;
	ROUGHNESS = rough_val;
	METALLIC = 0.15;
	SPECULAR = 0.88;
	EMISSION = (sky_refl * (0.08 + 0.22 * fresnel) + glint_col * sun_glint * 0.95) * (1.0 - night * 0.80);
	ALPHA = clamp(mix(base_alpha * 0.78, 0.76, fresnel * 0.75 + sun_glint * 0.25), 0.34, 0.76);
}
