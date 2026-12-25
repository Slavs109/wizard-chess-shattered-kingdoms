shader_type spatial;
render_mode unshaded;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float energy = 1.6;
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	ALBEDO = a * tint * energy;
}
