shader_type sky;
// Late afternoon over the arena: a warm horizon, high streaked cloud lit from
// the sun's side, and the sun's own glow. LIGHT0 is the scene's sun. No TIME in here:
// a moving sky would rebuild its ambient light every frame.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color = vec3(0.16, 0.33, 0.60);
uniform vec3 mid_sky : source_color = vec3(0.45, 0.62, 0.78);
uniform vec3 horizon : source_color = vec3(0.86, 0.77, 0.66);
uniform vec3 ground : source_color = vec3(0.46, 0.38, 0.30);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.86, 0.68);
uniform vec3 cloud_dark : source_color = vec3(0.52, 0.50, 0.58);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.46;
uniform float energy = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 c = mix(horizon, mid_sky, smoothstep(0.0, 0.26, h));
	c = mix(c, zenith, smoothstep(0.22, 0.95, h));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.62, 0.30) * (pow(s, 6.0) * 0.22 + pow(s, 48.0) * 0.5);
	if (d.y > 0.02) {
		vec2 p = d.xz / (d.y + 0.16);
		vec2 q = p * 0.11;
		float a = texture(noise_tex, q).r;
		float b = texture(noise_tex, q * vec2(0.8, 3.1) + 0.37).g;
		float f = texture(noise_tex, q * 3.7).b;
		float cov = a * 0.62 + b * 0.30 + f * 0.16;
		float cl = smoothstep(1.0 - cloud_cover - 0.02, 1.0 - cloud_cover + 0.22, cov);
		// Lit on the side toward the sun: one step of the same noise that way.
		float a2 = texture(noise_tex, q + normalize(LIGHT0_DIRECTION.xz + 0.0001) * 0.018).r;
		float lit = clamp(0.62 + (a - a2) * 3.2 + pow(s, 5.0) * 0.6, 0.0, 1.3);
		vec3 cc = mix(cloud_dark, cloud_lit, lit) * (0.85 + 0.5 * pow(s, 8.0));
		c = mix(c, cc, cl * 0.88 * smoothstep(0.02, 0.20, h));
	}
	if (d.y < 0.0) {
		c = mix(horizon, ground, smoothstep(0.0, -0.12, d.y));
	}
	c *= energy;
	if (!AT_CUBEMAP_PASS && s > 0.99988) {
		c += LIGHT0_COLOR * 18.0;
	}
	COLOR = c;
}
