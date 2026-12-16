shader_type spatial;
render_mode cull_disabled;
// Banners, curtains and the awning: woven cloth that moves where the vertex
// colour's B lets it, and glows when the sun is behind it.

uniform sampler2D weave_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform bool use_picture = false;
uniform vec3 tint : source_color = vec3(0.5, 0.05, 0.05);
uniform vec3 faded : source_color = vec3(0.62, 0.42, 0.30);
uniform float fade : hint_range(0.0, 1.0) = 0.35;
uniform vec2 weave_scale = vec2(2.0);
uniform float through : hint_range(0.0, 1.0) = 0.35;
uniform float wind = 0.16;
uniform float wind_speed = 1.0;
uniform vec3 wind_dir = vec3(0.5, 0.0, 0.35);

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wind_speed;
	float gust = 0.55 + 0.45 * sin(t * 0.37 + w.x * 0.07) * sin(t * 0.23 + w.z * 0.09 + 1.7);
	float a = sin(t * 1.9 + w.x * 0.9 + w.y * 0.7 + w.z * 0.8);
	float b = sin(t * 3.3 - w.y * 2.3 + w.x * 1.7 - w.z * 1.3);
	float k = COLOR.b * wind * gust;
	vec3 push = normalize(wind_dir) * (0.55 + 0.6 * a + 0.28 * b) + vec3(0.0, 0.22 * b, 0.0);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push * k, 0.0)).xyz;
	NORMAL = normalize(NORMAL + (inverse(MODEL_MATRIX) * vec4(normalize(vec3(b, 0.0, a)) * k * 1.4, 0.0)).xyz);
	wpos = w;
}

void fragment() {
	vec3 weave = texture(weave_albedo, UV * weave_scale * (use_picture ? vec2(1.6, 3.0) : vec2(1.0))).rgb;
	float macro = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y) * 0.07).r;
	vec3 c = tint;
	if (use_picture) {
		vec4 pic = texture(picture, UV);
		c = pic.rgb;
		ALPHA = pic.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else {
		c = mix(c, faded, smoothstep(0.35, 0.75, macro) * fade);
	}
	ALBEDO = c * (0.55 + 0.55 * weave.r) * (0.85 + 0.3 * macro);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	NORMAL_MAP = texture(weave_normal, UV * weave_scale * (use_picture ? vec2(1.6, 3.0) : vec2(1.0))).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	BACKLIGHT = ALBEDO * through;
	AO = mix(COLOR.r, 1.0, 0.3);
}
