shader_type sky;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 top = vec3(0.05, 0.08, 0.2);
uniform vec3 horizon = vec3(0.5, 0.4, 0.4);
uniform vec3 ground = vec3(0.1, 0.1, 0.1);
uniform vec3 cloud_color = vec3(0.8);
uniform vec3 aurora_color = vec3(0.1, 0.9, 0.6);
uniform vec3 ridge_color = vec3(0.2, 0.2, 0.3);
uniform float clouds = 0.5;
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform float ridge = 0.0;
uniform float disc = 0.02;
uniform float halo = 0.5;
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 c = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.55));
	if (stars > 0.0 && h > 0.0) {
		vec3 q = d * 90.0; vec3 i = floor(q); float s = hash(i);
		c += vec3(0.9, 0.95, 1.0) * step(0.985, s) * smoothstep(0.42, 0.05, length(fract(q) - 0.5)) * stars * smoothstep(0.05, 0.3, h);
	}
	float az = atan(d.x, d.z) / 6.28318;
	if (aurora > 0.0) {
		float w = texture(noise_tex, vec2(az * 2.0, 0.3)).g * 0.35;
		float band = smoothstep(0.0, 0.06, h - 0.16 - w) * smoothstep(0.55, 0.0, h - 0.16 - w);
		float ray = texture(noise_tex, vec2(az * 9.0, h * 0.25)).g;
		c += mix(aurora_color, vec3(0.45, 0.2, 0.8), smoothstep(0.1, 0.5, h - w)) * band * (0.25 + ray * 1.3) * aurora;
	}
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += LIGHT0_COLOR * (pow(sd, 6.0) * halo * 0.35 + pow(sd, 60.0) * halo * 0.6);
	c += LIGHT0_COLOR * smoothstep(1.0 - disc * 0.05, 1.0 - disc * 0.035, sd) * 2.0;
	if (clouds > 0.0 && h > 0.0) {
		vec2 u = d.xz / (h + 0.25);
		float n = texture(noise_tex, u * 0.16).g * 0.65 + texture(noise_tex, u * 0.41 + 0.3).g * 0.35;
		float k = smoothstep(0.28, 0.62, n) * clouds * smoothstep(0.0, 0.18, h);
		c = mix(c, cloud_color * (0.75 + 0.5 * n) + LIGHT0_COLOR * pow(sd, 5.0) * 0.4, k);
	}
	if (ridge > 0.0) {
		for (int l = 0; l < 3; l++) {
			float f = float(l);
			float m = texture(noise_tex, vec2(az * (2.0 + f) + f * 0.37, 0.13 + f * 0.21)).g * 0.6 + texture(noise_tex, vec2(az * (7.0 + 3.0 * f), 0.71)).g * 0.14 + texture(noise_tex, vec2(az * 23.0, 0.4)).g * 0.04;
			float top_h = ridge * (m * (0.52 - 0.13 * f)) - 0.02;
			float in_ridge = smoothstep(0.004, -0.004, h - top_h);
			vec3 rc = mix(horizon, ridge_color, 0.35 + 0.3 * f);
			rc = mix(rc, horizon, smoothstep(top_h, top_h - 0.22, h) * 0.6);
			c = mix(c, rc, in_ridge);
		}
	}
	c = mix(c, ground, smoothstep(0.0, -0.12, h));
	COLOR = c;
}
