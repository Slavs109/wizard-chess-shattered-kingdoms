shader_type spatial;
// Weapons and broken pieces: material weights live in the vertex colour.
#include "res://shaders/statue.gdshaderinc"
varying vec4 mask;

void vertex() {
	mask = COLOR;
}

void fragment() {
	surface(mask, UV2, 0.0, dot(NORMAL, VIEW), ALBEDO, ROUGHNESS, METALLIC, EMISSION);
	AO = mask.r;
	AO_LIGHT_AFFECT = 0.25;
}
