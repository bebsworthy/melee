shader_type spatial;
// The arena floor, in world space (metres): trampled sand at two scales, drifts
// of tone, old stains, and the paving under it that shows where the wind and
// the fighting have cleared it: a round emblem in the middle, flags by the wall.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arh_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pave_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pave_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pave_arh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emblem_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 half_axes = vec2(18.0, 13.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float emblem_radius = 3.1;
// How much of the paving shows (0 = all sand).
uniform float cleared : hint_range(0.0, 1.0) = 0.47;
uniform float blood : hint_range(0.0, 1.0) = 0.55;
uniform vec3 blood_color : source_color = vec3(0.20, 0.045, 0.03);

varying vec3 wpos;

/// The emblem's groove depth and tone at a world point, read from the west gate.
vec2 emblem(vec2 p) {
	return textureLod(emblem_tex, vec2(p.y, -p.x) / emblem_radius * 0.5 + 0.5, 0.7).rg;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// World-space tangents: the UVs used are the world's x and z.
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);  // the maps' v runs up, the world's z down the picture
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 uv = p * 0.25;
	mat2 rot = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));
	vec2 uv2 = rot * p * 0.171 + vec2(0.37, 0.71);
	float pick = smoothstep(0.42, 0.58, texture(noise_tex, p * 0.061).r);
	float macro = texture(noise_tex, p * 0.023 + 0.3).r;
	float mid = texture(noise_tex, p * 0.093 + 0.6).g;
	float fine = texture(noise_tex, p * 0.31).b;

	vec3 albedo = mix(texture(albedo_tex, uv).rgb, texture(albedo_tex, uv2).rgb, pick);
	vec3 arh = mix(texture(arh_tex, uv).rgb, texture(arh_tex, uv2).rgb, pick);
	vec3 n1 = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv2).rgb * 2.0 - 1.0;
	n2.xy = n2.xy * rot;
	// Close up, the same map again a quarter the size: grain and small dents.
	float near = smoothstep(14.0, 3.0, length(VERTEX));
	vec2 n3 = texture(normal_tex, rot * p * 0.93).rg * 2.0 - 1.0;
	vec3 grain = texture(albedo_tex, rot * p * 0.93 + 0.4).rgb;
	vec2 nrm = mix(n1.xy, n2.xy, pick) * 1.7 + n3 * 0.9 * near;
	float rough = arh.g;
	albedo *= mix(1.0, clamp(dot(grain, vec3(0.72)) / 0.98, 0.6, 1.3), near * 0.65);

	float k = length(p / half_axes);
	float edge = (1.0 - k) * half_axes.y * mix(1.0, 1.15, abs(p.x) / half_axes.x);  // ~ metres from the wall
	albedo *= tint * (0.80 + 0.42 * macro);
	albedo = mix(albedo, albedo * vec3(0.86, 0.80, 0.74), smoothstep(0.45, 0.75, mid) * 0.6);
	albedo *= mix(0.80, 1.0, smoothstep(0.0, 1.8, edge));

	// Old stains, where the fights end: never near the wall.
	float bl = smoothstep(0.64, 0.76, texture(noise_tex, p * 0.052 + vec2(0.13, 0.52)).g * 0.72 + fine * 0.32);
	bl *= smoothstep(1.0, 4.0, edge) * blood;
	albedo = mix(albedo, albedo * (blood_color * 2.6 + 0.12), bl);

	// The paving.
	float r = length(p) / emblem_radius;
	float ring = smoothstep(2.6, 1.6, edge + (mid - 0.5) * 2.4);
	float disc = smoothstep(1.02, 0.98, r);
	float bare = max(ring * 0.75, disc);
	float cover = macro * 0.35 + mid * 0.55 + fine * 0.30;       // 0.3 .. 0.9: depth of sand
	vec3 pv_arh = texture(pave_arh, p * 0.25).rgb;
	vec3 pv = texture(pave_albedo, p * 0.25).rgb;
	vec2 pn = (texture(pave_normal, p * 0.25).rgb * 2.0 - 1.0).xy;
	float stone_h = pv_arh.b;
	float groove = 0.0;
	if (r < 1.06) {
		vec2 em = emblem(p);
		const float D = 0.018;
		float gx = emblem(p + vec2(D, 0.0)).r - emblem(p - vec2(D, 0.0)).r;
		float gz = emblem(p + vec2(0.0, D)).r - emblem(p - vec2(0.0, D)).r;
		groove = em.r * disc;
		vec3 slab = texture(pave_albedo, p * 0.11 + 0.2).rgb;
		slab = mix(vec3(0.21, 0.165, 0.125), vec3(0.40, 0.33, 0.25), em.g) * (0.55 + 0.9 * dot(slab, vec3(0.333)))
				* (0.8 + 0.4 * mid);
		pv = mix(pv, mix(slab, vec3(0.10, 0.07, 0.05), groove * 0.8), disc);
		pn = mix(pn, vec2(gx, -gz) * 0.9, disc);
		stone_h = mix(stone_h, 0.82 - groove * 0.9, disc);
	}
	float sand_h = cover + (arh.b - 0.5) * 0.35 + (1.0 - bare) * 2.0;
	float shown = smoothstep(-0.06, 0.10, stone_h * 0.45 + cleared * 0.75 - sand_h * 0.92);
	albedo = mix(albedo, pv * (0.85 + 0.3 * fine), shown);
	nrm = mix(nrm, pn, shown);
	rough = mix(rough, pv_arh.g * 0.92, shown);
	albedo *= 1.0 - 0.22 * smoothstep(0.0, 0.5, shown) * (1.0 - shown);  // the sand's thin edge

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL_MAP = vec3(clamp(nrm, -0.95, 0.95) * 0.5 + 0.5, 1.0);
	AO = COLOR.r * mix(arh.r, pv_arh.r, shown);
	AO_LIGHT_AFFECT = 0.15;
}
