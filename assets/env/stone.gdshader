shader_type spatial;
render_mode specular_schlick_ggx;
// Vertex colour: R baked occlusion, G per-part brightness, B glow mask.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D emit_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform vec3 emission = vec3(0.0);
uniform vec3 glow = vec3(0.0);
uniform vec3 cover_tint = vec3(1.0);
uniform float cover = 0.0;
uniform float cover_low = 0.55;
uniform float cover_center = 0.35;
uniform float metal_mul = 1.0;
uniform float metal_add = 0.0;
uniform float rough_mul = 1.0;
uniform float bump = 1.0;
uniform float pulse = 0.0;
uniform float variation = 0.55;
uniform float ao_strength = 0.75;
// Distance haze measured from the board, so the play area stays crisp.
uniform vec3 haze = vec3(0.5);
uniform vec3 haze_range = vec3(20.0, 50.0, 0.0);
varying vec3 wpos;
varying vec3 wnorm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 n = texture(normal_tex, UV).rgb;
	float macro = texture(orm_tex, wpos.xz * 0.037 + wpos.y * 0.021).g;
	a *= tint * mix(0.62, 1.38, COLOR.g) * (1.0 + (macro - 0.5) * variation * 0.5);
	float occ = COLOR.r;
	float r = orm.g * rough_mul;
	float m = clamp(orm.b * metal_mul + metal_add, 0.0, 1.0);
	if (cover > 0.0) {
		vec3 c = texture(cover_tex, wpos.xz * 0.23).rgb;
		float k = smoothstep(cover_low, 0.95, wnorm.y + (macro - 0.5) * 0.9 + (0.5 - orm.r) * 0.5 + (1.0 - occ) * 0.25) * cover * mix(cover_center, 1.0, smoothstep(7.5, 11.5, length(wpos.xz)));
		a = mix(a, c * cover_tint, k);
		r = mix(r, 0.9, k);
		m *= 1.0 - k;
		n = mix(n, vec3(0.5, 0.5, 1.0), k * 0.7);
	}
	float e = texture(emit_tex, UV).r;
	float beat = 1.0 + pulse * sin(TIME * 1.3 + wpos.x * 0.35 + wpos.z * 0.27);
	ALBEDO = a * mix(1.0, occ, ao_strength);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = clamp(r, 0.04, 1.0);
	METALLIC = m;
	AO = min(orm.r, 1.0) * occ;
	AO_LIGHT_AFFECT = 0.35;
	float hz = smoothstep(haze_range.x, haze_range.y, length(wpos.xz)) * haze_range.z;
	ALBEDO *= 1.0 - hz;
	SPECULAR = 0.5 * (1.0 - hz);
	EMISSION = mix(emission * e * beat + glow * COLOR.b * beat, haze, hz);
}
