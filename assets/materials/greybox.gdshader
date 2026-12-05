// Greybox surface: world-space 1 m grid (triplanar), so distances and speeds
// read at a glance. Every 5th line is darker.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.46, 0.47, 0.5);
uniform vec3 line_color : source_color = vec3(0.32, 0.33, 0.36);
uniform float line_width = 0.015;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid(vec2 uv, float cell, float width) {
	vec2 g = abs(fract(uv / cell - 0.5) - 0.5) * cell;
	float d = min(g.x, g.y);
	float aa = fwidth(d);
	return 1.0 - smoothstep(width - aa, width + aa, d);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = n.y > max(n.x, n.z) ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	float l = max(grid(uv, 1.0, line_width), grid(uv, 5.0, line_width * 2.5));
	ALBEDO = mix(base_color, line_color, l);
	ROUGHNESS = 0.92;
}
