shader_type spatial;
// Ground: blends real photo textures (Poly Haven, CC0) using weights stored in the
// vertex colour (r = grass, g = forest floor, b = river gravel, a = dirt).
// Steep slopes become rock, projected from three sides so cliffs don't stretch.

uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.3;
uniform float rock_tile = 0.06;
global uniform float dryness;
global uniform float wetness;
uniform vec3 grass_tint : source_color = vec3(0.92, 1.0, 0.85);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 unpack(vec4 n) { return n.xyz * 2.0 - 1.0; }

void fragment() {
	vec4 w = COLOR;
	vec2 uv = wpos.xz * tile;
	vec2 uv_far = wpos.xz * tile * 0.23 + vec2(0.37, 0.11);
	float macro = texture(macro_noise, wpos.xz * 0.004).r;
	float macro2 = texture(macro_noise, wpos.xz * 0.03 + 0.5).r;

	// ground layers (two scales of grass to hide tiling)
	vec3 g_alb = mix(texture(grass_alb, uv).rgb, texture(grass_alb, uv_far).rgb, 0.4) * grass_tint;
	g_alb = mix(g_alb, g_alb * vec3(1.25, 1.05, 0.55), dryness);
	vec3 g_n = unpack(texture(grass_nrm, uv));
	vec3 alb = g_alb * w.r;
	vec3 tn = g_n * w.r;
	if (w.g > 0.01) {
		alb += texture(forest_alb, uv * 0.8).rgb * w.g;
		tn += unpack(texture(forest_nrm, uv * 0.8)) * w.g;
	}
	if (w.b > 0.01) {
		alb += texture(sand_alb, uv * 1.3).rgb * w.b;
		tn += unpack(texture(sand_nrm, uv * 1.3)) * w.b;
	}
	if (w.a > 0.01) {
		alb += texture(dirt_alb, uv).rgb * w.a;
		tn += unpack(texture(dirt_nrm, uv)) * w.a;
	}
	float wsum = max(w.r + w.g + w.b + w.a, 0.001);
	alb /= wsum;
	tn /= wsum;
	// ground normal in world space (texture X -> world X, texture Y -> world -Z)
	vec3 n_ground = normalize(vec3(tn.x + wnrm.x, wnrm.y, -tn.y + wnrm.z));

	// rock on steep slopes: triplanar
	float rockw = smoothstep(0.82, 0.62, wnrm.y);
	rockw = clamp(rockw + (macro2 - 0.5) * 0.4 * rockw, 0.0, 1.0);
	vec3 n_final = n_ground;
	if (rockw > 0.01) {
		vec3 bw = pow(abs(wnrm), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		vec2 ux = wpos.zy * rock_tile;
		vec2 uy = wpos.xz * rock_tile;
		vec2 uz = wpos.xy * rock_tile;
		vec3 r_alb = texture(rock_alb, ux).rgb * bw.x + texture(rock_alb, uy).rgb * bw.y + texture(rock_alb, uz).rgb * bw.z;
		vec3 nx = unpack(texture(rock_nrm, ux));
		vec3 ny = unpack(texture(rock_nrm, uy));
		vec3 nz = unpack(texture(rock_nrm, uz));
		vec3 n_rock = normalize(vec3(0.0, nx.y, nx.x) * bw.x + vec3(ny.x, 0.0, -ny.y) * bw.y + vec3(nz.x, nz.y, 0.0) * bw.z + wnrm);
		alb = mix(alb, r_alb * 0.9, rockw);
		n_final = normalize(mix(n_ground, n_rock, rockw));
	}
	alb *= mix(0.78, 1.12, macro);
	alb *= mix(1.0, 0.62, wetness);       // wet ground is darker...
	ALBEDO = alb;
	ROUGHNESS = mix(0.92, 0.3, wetness);  // ...and shinier
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_final, 0.0)).xyz);
}
