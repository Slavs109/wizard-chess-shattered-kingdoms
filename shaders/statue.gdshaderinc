uniform sampler2D base_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D base_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D trim_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cloth_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dark_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 base_tint : source_color = vec3(1.0);
uniform vec3 trim_tint : source_color = vec3(1.0);
uniform vec3 cloth_tint : source_color = vec3(1.0);
uniform vec3 dark_tint : source_color = vec3(1.0);
uniform vec3 glow_color : source_color = vec3(0.3, 0.9, 1.0);
uniform vec4 rough = vec4(0.42, 0.32, 0.78, 0.45);
uniform vec4 metal = vec4(0.0, 0.92, 0.0, 0.25);
uniform float glow_power = 1.15;
uniform float vein_glow = 0.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 rim : source_color = vec4(1.0, 0.8, 0.4, 0.0);

void surface(vec4 mask, vec2 uv, float edge, float ndv, out vec3 col, out float r, out float m, out vec3 emit) {
	float glow = smoothstep(0.6, 0.95, min(mask.g, mask.b));
	float trim = mask.g * (1.0 - mask.b);
	float cloth = mask.b * (1.0 - mask.g);
	float dark = mask.a * (1.0 - trim) * (1.0 - cloth);
	vec3 base = texture(base_tex, uv).rgb;
	float vein = base.g;
	col = base * base_tint;
	col = mix(col, texture(cloth_tex, uv * 1.6).rgb * cloth_tint, cloth);
	col = mix(col, texture(dark_tex, uv).rgb * dark_tint, dark);
	col = mix(col, texture(trim_tex, uv).rgb * trim_tint, trim);
	float stone = clamp(1.0 - trim - cloth - dark, 0.0, 1.0);
	r = rough.x * stone + rough.y * trim + rough.z * cloth + rough.w * dark;
	m = metal.x * stone + metal.y * trim + metal.z * cloth + metal.w * dark;
	float ao = mask.r;
	col *= mix(0.32, 1.0, ao);
	col = mix(col, col * 1.45 + 0.04, edge * 0.65);
	r = clamp(r + (1.0 - ao) * 0.25 - edge * 0.08, 0.05, 1.0);
	// cracks open along the darkest veins of the stone
	float line = 1.0 - smoothstep(0.0, 0.05 + crack * 0.07, abs(vein - 0.55 + 0.25 * sin(uv.x * 5.0 + sin(uv.y * 4.0) * 2.0)));
	emit = glow_color * glow * glow_power;
	emit += glow_color * line * crack * 2.6;
	emit += glow_color * vein_glow * line * stone * 1.3;
	col = mix(col, vec3(0.72, 0.88, 1.0), frost * (0.45 + 0.4 * edge));
	r = mix(r, 0.12, frost * 0.7);
	col *= 1.0 - glow;
	float f = pow(1.0 - clamp(ndv, 0.0, 1.0), 2.6);
	emit += rim.rgb * rim.a * f * 2.2 + flash.rgb * flash.a;
}
