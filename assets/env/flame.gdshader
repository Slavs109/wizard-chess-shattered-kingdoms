shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One quad per flame in a MultiMesh; INSTANCE_CUSTOM.x = phase, y = 1 for a soft halo.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 core = vec3(1.7, 1.25, 0.6);
uniform vec3 outer = vec3(1.5, 0.42, 0.06);
varying flat vec2 data;
void vertex() {
	data = INSTANCE_CUSTOM.xy;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 up = mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, INSTANCE_CUSTOM.y);
	vec3 right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	vec3 fwd = cross(right, up);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * s, 0.0), vec4(up * s, 0.0), vec4(fwd * s, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	float t = TIME + data.x * 17.0;
	if (data.y > 0.5) {
		float d = length(UV - 0.5) * 2.0;
		float f = pow(clamp(1.0 - d, 0.0, 1.0), 2.4) * (0.85 + 0.15 * sin(t * 9.0 + sin(t * 5.3) * 2.0));
		ALBEDO = outer * 0.42;
		ALPHA = f;
	} else {
		float y = 1.0 - UV.y;
		float n = texture(noise_tex, vec2(UV.x * 0.45 + data.x, UV.y * 0.55 + t * 0.55)).g;
		float n2 = texture(noise_tex, vec2(UV.x * 0.9 - data.x, UV.y * 0.9 + t * 0.95)).g;
		float x = (UV.x - 0.5) * 2.0 + (n - 0.3) * y * 1.3;
		float w = mix(0.50, 0.05, y) * smoothstep(-0.02, 0.18, y) + 0.05;
		float body = smoothstep(w, w * 0.25, abs(x)) * smoothstep(1.0, 0.45, y + n2 * 0.55);
		ALBEDO = mix(outer, core, smoothstep(0.35, 0.95, body * (1.15 - y * 0.7)));
		ALPHA = clamp(body, 0.0, 1.0);
	}
}
