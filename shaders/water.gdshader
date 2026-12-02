shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// River: flowing ripples, clear in the shallows, darker where deep.

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.25, 0.38, 0.32);
uniform vec3 deep_color : source_color = vec3(0.04, 0.12, 0.14);
uniform float flow_speed = 0.06;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = wpos.xz * 0.06 + vec2(0.0, TIME * flow_speed);
	vec2 uv2 = wpos.xz * 0.11 + vec2(TIME * 0.02, TIME * flow_speed * 1.7);
	vec3 n1 = texture(ripple, uv1).xyz * 2.0 - 1.0;
	vec3 n2 = texture(ripple, uv2).xyz * 2.0 - 1.0;
	vec3 tn = normalize(vec3(n1.xy + n2.xy, 2.0));
	vec3 wn = normalize(vec3(tn.x, tn.z, -tn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 floor_pos = upos.xyz / upos.w;
	float water_depth = clamp((VERTEX.z - floor_pos.z) * 0.6, 0.0, 1.0);
	ALBEDO = mix(shallow_color, deep_color, water_depth);
	ALPHA = mix(0.35, 0.92, water_depth);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
	METALLIC = 0.0;
}
