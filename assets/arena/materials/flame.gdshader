shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A standing flame on a quad that turns about the vertical to face the camera.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 core : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 edge : source_color = vec3(1.0, 0.24, 0.03);
uniform float energy = 5.0;
uniform float speed = 1.0;
instance uniform float phase = 0.0;

void vertex() {
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0),
			vec4(normalize(cross(right, up)) * sx, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * speed + phase * 7.0;
	float n = texture(noise_tex, vec2(uv.x * 0.55 + phase, uv.y * 0.35 - t * 0.55)).r;
	float m = texture(noise_tex, vec2(uv.x * 1.3 - phase, uv.y * 0.8 - t * 0.95)).g;
	float sway = (n - 0.5) * 0.75 * uv.y;
	float x = abs(uv.x + sway) * 2.0;
	float wide = 0.62 * pow(max(1.0 - uv.y, 0.0), 0.75) * smoothstep(-0.02, 0.16, uv.y);
	float body = smoothstep(wide, wide * 0.25, x + (m - 0.5) * 0.65 * (0.3 + uv.y));
	body *= smoothstep(1.0, 0.45, uv.y + (n - 0.5) * 0.9);
	float hot = smoothstep(0.35, 1.0, body) * smoothstep(0.85, 0.1, uv.y);
	ALBEDO = mix(edge, core, hot) * energy * body;
	ALPHA = clamp(body, 0.0, 1.0);
}
