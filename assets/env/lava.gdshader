shader_type spatial;
render_mode unshaded;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D crust_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 hot = vec3(1.55, 0.72, 0.13);
uniform vec3 warm = vec3(0.80, 0.115, 0.012);
uniform vec2 flow = vec2(0.012, 0.007);
uniform float crust = 0.62;
uniform vec3 haze = vec3(0.5);
uniform vec3 haze_range = vec3(20.0, 50.0, 0.0);
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 d = vec2(texture(noise_tex, UV * 0.5 + TIME * flow).g, texture(noise_tex, UV * 0.43 - TIME * flow.yx).g) - 0.3;
	float a = texture(noise_tex, UV * 0.8 + d * 0.5 + TIME * flow * 1.6).g;
	float b = texture(noise_tex, UV * 2.1 - d * 0.35 + TIME * flow * 0.7).g;
	float h = smoothstep(0.24, 0.78, a * 0.75 + b * 0.35);
	vec3 c = mix(warm, hot, smoothstep(0.62, 1.05, h));
	float k = smoothstep(crust + 0.10, crust - 0.16, h);
	vec3 rock = texture(crust_tex, UV * 1.7 + d * 0.2).rgb * vec3(0.62, 0.42, 0.40) + vec3(0.07, 0.008, 0.0);
	ALBEDO = mix(c * (0.45 + 0.75 * h), rock, k * 0.92) * mix(0.45, 1.0, COLOR.r) + warm * (1.0 - COLOR.r) * 0.35;
	ALBEDO = mix(ALBEDO, haze, smoothstep(haze_range.x, haze_range.y, length(wpos.xz)) * haze_range.z);
}
