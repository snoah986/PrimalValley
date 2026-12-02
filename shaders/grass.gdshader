shader_type spatial;
render_mode cull_disabled;
// Grass blades: colour comes from the mesh (dark base, light tip), bends in the wind.

uniform vec3 base_color : source_color = vec3(0.12, 0.2, 0.05);
uniform vec3 tip_color : source_color = vec3(0.45, 0.55, 0.2);
global uniform float wind_strength;
global uniform float dryness;

varying float tip;

void vertex() {
	tip = UV.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.6 + wp.x * 0.15 + wp.z * 0.11;
	float wave = sin(t) * 0.6 + sin(t * 2.7 + wp.x) * 0.25;
	VERTEX.x += wave * 0.18 * tip * tip * wind_strength;
	VERTEX.z += wave * 0.09 * tip * tip * wind_strength;
}

void fragment() {
	vec3 col = mix(base_color, tip_color, tip) * COLOR.rgb;
	col = mix(col, col * vec3(1.5, 1.2, 0.55), dryness);
	ALBEDO = col;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = col * 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
