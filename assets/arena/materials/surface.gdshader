shader_type spatial;
// The arena's masonry, metal and wood: a tiling texture in metres (UVs are
// metres), aged in world space so nothing repeats: per-stone tones, stains
// that run down from the ledges, blown sand at the foot and on the ledges.
// Vertex colour: R = baked occlusion, G = the stone's tone.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arh_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(0.5);
uniform vec3 tint : source_color = vec3(1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float rough_scale : hint_range(0.0, 2.0) = 1.0;
uniform float normal_strength : hint_range(0.0, 3.0) = 1.0;
uniform float tone_range : hint_range(0.0, 1.0) = 0.22;
uniform float stain : hint_range(0.0, 1.0) = 0.5;
uniform vec3 stain_color : source_color = vec3(0.16, 0.12, 0.085);
uniform float dust : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dust_color : source_color = vec3(0.72, 0.60, 0.44);
uniform float ao_light : hint_range(0.0, 1.0) = 0.25;
uniform float ao_power : hint_range(0.2, 3.0) = 1.0;
// Sunlit sand lights what faces it from below (no GI in the scene).
uniform vec3 bounce_color : source_color = vec3(1.0, 0.78, 0.54);
uniform float bounce = 0.09;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = vec2(UV.x, UV.y - 1.0) * uv_scale;  // glTF flips v: back to metres
	vec3 albedo = texture(albedo_tex, uv).rgb * tint;
	vec3 arh = texture(arh_tex, uv).rgb;
	vec3 n = normalize(wnormal);
	float ao = pow(clamp(COLOR.r, 0.0, 1.0), ao_power);

	// One slow noise for the whole building, one stretched down the walls.
	vec2 side = vec2(wpos.x + wpos.z, wpos.y);
	float macro = texture(noise_tex, vec2(side.x * 0.021, wpos.y * 0.045 + wpos.z * 0.013)).r;
	float run = texture(noise_tex, vec2(side.x * 0.23, wpos.y * 0.018)).g;
	float spot = texture(noise_tex, side * 0.11).b;

	albedo *= 1.0 + (COLOR.g - 0.5) * tone_range * 2.0;
	albedo *= mix(vec3(0.97, 0.98, 1.03), vec3(1.04, 1.0, 0.94), COLOR.g);
	albedo *= 0.78 + 0.46 * macro;

	float wall = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	float streak = smoothstep(0.50, 0.78, run + (1.0 - ao) * 0.22 + (macro - 0.5) * 0.4) * wall;
	float grime = clamp(streak * 0.8 + smoothstep(0.75, 0.15, ao) * 0.55, 0.0, 1.0) * stain;
	albedo = mix(albedo, albedo * stain_color * 4.0 * 0.6 + stain_color * 0.15, grime * 0.75);

	float foot = smoothstep(1.15, 0.0, wpos.y + (spot - 0.5) * 1.5) * step(-1.0, wpos.y);
	float ledge = smoothstep(0.72, 0.97, n.y) * smoothstep(0.35, 0.68, spot * 0.6 + macro * 0.5 + (1.0 - ao) * 0.2);
	float d = clamp(foot * 0.75 + ledge * 0.8, 0.0, 1.0) * dust;
	d *= smoothstep(0.15, 0.75, 1.0 - arh.b + d * 0.6);
	albedo = mix(albedo, dust_color * (0.85 + 0.3 * spot), d * 0.85);

	ALBEDO = albedo;
	METALLIC = metallic * (1.0 - d);
	ROUGHNESS = clamp(mix(arh.g * rough_scale, 0.95, d), 0.05, 1.0);
	SPECULAR = 0.4;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - d * 0.5);
	AO = ao * arh.r;
	AO_LIGHT_AFFECT = ao_light;
	float low = exp(-max(wpos.y, 0.0) * 0.16);
	EMISSION = ALBEDO * (1.0 - METALLIC) * bounce_color * bounce * low * ao * (0.55 - 0.45 * n.y);
}
