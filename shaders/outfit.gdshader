shader_type canvas_item;
// Colors an NPC's clothes (Outfit, scripts/outfit.gd). `mask` says where:
// red = the top, green = the bottom, flood-filled from the NPC's seeds.
// White clothes take the color and keep their black lines. Clothes drawn
// black (top_dark / bottom_dark) take it too, and their white fold lines
// turn black. A color's alpha is how much of it shows (0: as drawn).
// The node's modulate still applies on top.

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 top_color : source_color = vec4(0.0);
uniform vec4 bottom_color : source_color = vec4(0.0);
uniform bool top_dark = false;
uniform bool bottom_dark = false;

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

vec3 dye(vec3 c, vec4 color, bool dark, float amount) {
	return mix(c, color.rgb * (dark ? vec3(1.0) - c : c), amount * color.a);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 m = smoothstep(0.3, 0.7, texture(mask, UV).rg);
	c.rgb = dye(c.rgb, top_color, top_dark, m.r);
	c.rgb = dye(c.rgb, bottom_color, bottom_dark, m.g);
	COLOR = c * modulate;
}
