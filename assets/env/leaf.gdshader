shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
uniform vec3 dark = vec3(0.05, 0.10, 0.02);
uniform vec3 light = vec3(0.32, 0.42, 0.08);
uniform float sway = 0.05;
uniform vec3 haze = vec3(0.5);
uniform vec3 haze_range = vec3(20.0, 50.0, 0.0);
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += vec3(sin(TIME * 1.1 + wpos.x * 0.7 + wpos.y), 0.3 * sin(TIME * 1.7 + wpos.z), cos(TIME * 0.9 + wpos.z * 0.8)) * sway * COLOR.b;
}
void fragment() {
	// leaves between the lens and the board thin out to nothing
	float near = length(VERTEX);
	if (near < 9.0 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) > smoothstep(4.5, 9.0, near)) {
		discard;
	}
	vec3 c = mix(dark, light, clamp(COLOR.g * 1.1 - 0.05, 0.0, 1.0));
	float hz = smoothstep(haze_range.x, haze_range.y, length(wpos.xz)) * haze_range.z;
	ALBEDO = c * mix(0.55, 1.0, COLOR.r) * (1.0 - hz);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = c * 0.7 * (1.0 - hz);
	ROUGHNESS = 0.8;
	EMISSION = mix(c * c * 0.12 * COLOR.r, haze, hz);
}
