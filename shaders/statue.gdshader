shader_type spatial;
render_mode cull_back;
#include "res://shaders/statue.gdshaderinc"
uniform sampler2D nrm_tex : filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear_mipmap;

void fragment() {
	vec3 t = texture(nrm_tex, UV).rgb;
	vec2 xy = t.rg * 2.0 - 1.0;
	vec4 mask = texture(mask_tex, UV);
	vec2 d = (texture(base_nrm, UV2).rg * 2.0 - 1.0) * 0.35 * (1.0 - max(mask.g, mask.b));
	xy += d;
	vec3 n = vec3(xy, sqrt(max(0.05, 1.0 - dot(xy, xy))));
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
	surface(mask, UV2, t.b, dot(NORMAL, VIEW), ALBEDO, ROUGHNESS, METALLIC, EMISSION);
	AO = mask.r;
	AO_LIGHT_AFFECT = 0.25;
	SPECULAR = 0.55;
}
