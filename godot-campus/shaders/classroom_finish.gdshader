shader_type spatial;
render_mode unshaded, cull_disabled;

// All teaching shells instance the same Cycles UVs and local 101 coordinates.
// Sample the original lightmap once, keeping contact detail independent of its resolution.
uniform sampler2D irradiance : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec2 plan_origin;
uniform float metres;
global uniform float campus_night_glow;
global uniform float campus_dusk;
varying vec3 local_pos;
varying vec3 local_norm;
varying float room_tone;

void vertex() {
	local_pos = VERTEX;
	local_norm = NORMAL;
	room_tone = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.893, 0.392, 0.127)));
}

float contact(vec2 offset, vec2 extent) {
	vec2 q = offset / extent;
	return exp(-dot(q, q));
}

float seat_shadow(vec2 p) {
	// Positions and row offset match classroom_details._room_props.
	float z = p.y < 766.95 ? 764.2 : (p.y < 773.65 ? 769.7 : (p.y < 779.75 ? 777.6 : 781.9));
	float x = p.x + (z > 780.0 ? 2.6 : 0.0);
	float col = clamp(floor((x - 487.0) / 6.0), 0.0, 2.0);
	vec2 d = vec2(x - 490.0 - 6.0 * col, p.y - z) * metres;
	vec2 c = d - vec2(0.50 + 0.017 * col, 0.0);
	float shade = 0.31 * contact(d, vec2(0.41, 0.51)) + 0.27 * contact(c, vec2(0.28, 0.32));
	shade += 0.40 * contact(abs(d) - vec2(0.20, 0.34), vec2(0.063, 0.071));
	shade += 0.37 * contact(abs(c) - vec2(0.14, 0.157), vec2(0.058, 0.063));
	return max(0.23, 1.0 - shade);
}

void fragment() {
	vec3 color = texture(irradiance, UV).rgb;
	vec2 p = local_pos.xz / metres + plan_origin;
	float night = clamp(campus_night_glow, 0.0, 1.0);
	float dusk = clamp(campus_dusk, 0.0, 1.0);
	float daylight = 1.0 - night * 0.80;
	float window_fill = (1.0 - smoothstep(760.5, 782.0, p.y)) * daylight;
	// Neutral slightly-warm ambient shadow side -> crisp sunlit daylight or warm golden dusk by the window
	vec3 cool_side = mix(vec3(0.92, 0.92, 0.91), vec3(0.86, 0.83, 0.88), dusk);
	vec3 warm_side = mix(vec3(1.06, 1.03, 0.97), vec3(1.16, 0.92, 0.74), dusk);
	color *= mix(cool_side, warm_side, window_fill);
	color *= mix(0.97, 1.035, room_tone);
	color *= mix(vec3(1.0), vec3(0.91, 0.80, 0.66), night);
	if (local_pos.y < 0.09 && local_norm.y > 0.8) {
		vec2 tile = local_pos.xz / 0.60;
		vec2 edge = abs(fract(tile + 0.5) - 0.5);
		vec2 width = max(fwidth(tile), vec2(0.002));
		vec2 joint = (1.0 - smoothstep(vec2(0.001), width + 0.006, edge)) * min(vec2(1.0), 0.009 / width);
		float grit = texture(grain, tile * 0.28).r;
		float mottling = texture(grain, tile * 0.044).r;
		float finish = clamp(1.0 + (grit - 0.90) * 1.35 + (mottling - 0.90) * 0.84, 0.73, 1.15);
		// Indirect window light reaches the nearer rows and falls off before the central aisle.
		float bay = abs(abs(p.x - 496.5 - (p.y - 760.5) * 0.44) - 6.0);
		float spill = (1.0 - smoothstep(3.65, 5.1, bay)) * smoothstep(0.1, 0.65, bay);
		spill *= smoothstep(762.2, 763.8, p.y) * (1.0 - smoothstep(769.0, 771.0, p.y));
		vec3 spill_tint = mix(vec3(0.38, 0.30, 0.18), vec3(0.56, 0.28, 0.10), dusk);
		color *= vec3(0.86, 0.89, 0.91) * finish * (1.0 - 0.27 * max(joint.x, joint.y));
		color *= (1.0 + spill * daylight * spill_tint) * seat_shadow(p);
	}
	ALBEDO = color;
}
