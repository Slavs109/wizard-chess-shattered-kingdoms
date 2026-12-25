shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color = vec3(0.5, 0.6, 0.6);
uniform float density = 0.3;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise_tex, wpos.xz * 0.028 + TIME * vec2(0.006, 0.003)).g;
	float m = texture(noise_tex, wpos.xz * 0.061 - TIME * vec2(0.004, 0.008)).g;
	float r = length(wpos.xz);
	ALBEDO = color;
	ALPHA = density * smoothstep(0.22, 0.75, n * 0.7 + m * 0.6) * smoothstep(6.0, 10.0, r) * smoothstep(34.0, 20.0, r);
}
