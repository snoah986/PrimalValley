shader_type spatial;
render_mode cull_disabled;
// Cut-out leaves / needles / fern fronds that sway in the wind.
// Per-instance colour (MultiMesh) tints each plant slightly differently.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut = 0.45;
uniform float sway = 0.04;          // bending per metre of height
uniform float flutter = 0.03;       // small leaf movement
global uniform float wind_strength;
global uniform float dryness;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float t = TIME * 1.1 + wp.x * 0.05 + wp.z * 0.07;
	float bend = (sin(t) * 0.7 + sin(t * 2.3) * 0.3) * sway * h * h * 0.15 * wind_strength;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.5;
	float f = sin(TIME * 5.0 + VERTEX.x * 3.0 + VERTEX.z * 3.0 + wp.x) * flutter * UV.x * wind_strength;
	VERTEX.y += f;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	vec3 col = c.rgb * tint * COLOR.rgb;
	col = mix(col, col * vec3(1.3, 1.05, 0.6), dryness);
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = col * 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
