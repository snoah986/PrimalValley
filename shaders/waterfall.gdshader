shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Falling water: streaks scroll downward, foamy and bright where it's fast.

uniform sampler2D streaks : filter_linear_mipmap, repeat_enable;
uniform float speed = 1.6;

void fragment() {
	vec2 uv = vec2(UV.x * 2.0, UV.y * 3.0 - TIME * speed);
	float a = texture(streaks, uv).r;
	float b = texture(streaks, uv * vec2(1.7, 0.6) + vec2(0.3, -TIME * speed * 0.4)).r;
	float foam = smoothstep(0.35, 0.8, a * 0.6 + b * 0.5);
	float edge = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	ALBEDO = mix(vec3(0.45, 0.58, 0.6), vec3(0.95, 0.97, 1.0), foam);
	ALPHA = clamp((0.45 + foam * 0.55) * edge, 0.0, 1.0);
	ROUGHNESS = 0.2;
	SPECULAR = 0.5;
}
