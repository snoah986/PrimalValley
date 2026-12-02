shader_type canvas_item;
// Tunnel vision for the terror system: blur and darken the edges, drain colour,
// pulse with the heartbeat.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fear : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.6, 1.0));
	float edge = smoothstep(0.2, 0.8, r);
	float squeeze = pulse * fear * 0.012;
	uv -= c * squeeze;
	float blur = fear * edge * 3.5 + pulse * fear * 0.8;
	vec3 col = textureLod(screen_tex, uv, blur).rgb;
	float grey = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(grey), fear * 0.6 * edge);
	float dark = clamp(fear * 1.15, 0.0, 1.0) * smoothstep(0.32 - fear * 0.15, 0.95, r);
	col *= 1.0 - dark;
	col.r += pulse * fear * 0.06 * edge;
	COLOR = vec4(col, 1.0);
}
