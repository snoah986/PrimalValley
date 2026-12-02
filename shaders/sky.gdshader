shader_type sky;
// Sky gradient, sun disc and soft clouds. Colours are set by the day/night script.

uniform vec3 top_color : source_color = vec3(0.25, 0.45, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.7, 0.78, 0.85);
uniform vec3 ground_color : source_color = vec3(0.2, 0.2, 0.18);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform float cloud_cover = 0.45;
uniform vec2 cloud_offset = vec2(0.0);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.45));
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
	}
	if (LIGHT0_ENABLED) {
		float sd = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		vec3 lc = LIGHT0_COLOR * LIGHT0_ENERGY;
		col += lc * (smoothstep(0.9994, 0.9997, sd) * 12.0 + pow(sd, 300.0) * 0.8 + pow(sd, 10.0) * 0.12);
	}
	if (h > 0.0) {
		vec2 uv = dir.xz / (h + 0.12) * 0.18 + cloud_offset;
		float n = texture(cloud_noise, uv).r * 0.65 + texture(cloud_noise, uv * 2.9 + vec2(0.31, 0.77)).r * 0.35;
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n) * smoothstep(0.0, 0.12, h);
		vec3 cc = cloud_color * mix(0.72, 1.05, smoothstep(0.4, 0.9, n));
		if (LIGHT0_ENABLED) {
			float sd = max(dot(dir, LIGHT0_DIRECTION), 0.0);
			cc += LIGHT0_COLOR * pow(sd, 6.0) * 0.35 * LIGHT0_ENERGY;
		}
		col = mix(col, cc, c * 0.92);
	}
	COLOR = col;
}
