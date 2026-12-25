shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.01, 0.09, 0.10);
uniform vec3 shallow = vec3(0.10, 0.38, 0.36);
uniform vec3 sheen = vec3(0.45, 0.62, 0.72);
uniform vec3 emission = vec3(0.0);
uniform vec2 flow = vec2(0.015, 0.01);
uniform float bump = 0.55;
void fragment() {
	vec2 d = vec2(texture(noise_tex, UV * 0.9 + TIME * flow).g, texture(noise_tex, UV * 0.8 - TIME * flow.yx).g);
	vec3 a = texture(normal_tex, UV * 1.2 + TIME * flow + d * 0.12).rgb;
	vec3 b = texture(normal_tex, UV * 2.3 - TIME * flow.yx * 1.3).rgb;
	float n = texture(noise_tex, UV * 2.4 + d * 0.55 + TIME * flow * 0.6).g;
	float caustic = pow(1.0 - abs(n * 2.0 - 0.9), 6.0);
	float shore = smoothstep(0.75, 0.25, COLOR.r);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(deep, shallow, clamp(shore * 0.8 + d.x * 0.5 + caustic * 0.35, 0.0, 1.0)) + sheen * (f * 0.5 + caustic * 0.12);
	NORMAL_MAP = (a + b) * 0.5;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = emission * (0.10 + 0.9 * caustic + 0.5 * shore * n);
}
