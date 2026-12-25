shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color = vec3(1.0, 0.8, 0.5);
uniform float energy = 0.25;
uniform vec2 flow = vec2(0.0, 0.02);
uniform float streak = 0.0;
void fragment() {
	float n = texture(noise_tex, UV * vec2(1.4, mix(0.4, 0.55, streak)) + TIME * flow).g;
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float len = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.35, UV.y);
	ALBEDO = color * energy;
	ALPHA = edge * len * mix(0.55 + 0.7 * n, smoothstep(0.12, 0.6, n) * 1.4, streak);
}
