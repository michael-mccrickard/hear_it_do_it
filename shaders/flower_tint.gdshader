shader_type canvas_item;
// Tints the flowers in vase_base.png. The petals are painted one solid key
// color (magenta, #FF00FF); every pixel that is the key, or the key blended
// toward the black outlines, takes flower_color at the same brightness.
// Everything else (outlines, white vase, green leaves, black centers) is
// left as it is. The node's modulate still applies on top.

uniform vec4 flower_color : source_color = vec4(0.92, 0.14, 0.2, 1.0);
uniform vec3 key_color : source_color = vec3(1.0, 0.0, 1.0);
// How far a pixel may stray from "the key, darkened" and still count
// (JPEG noise, filtering against the outlines). Raise it if petal edges
// keep a magenta fringe; lower it if other colors start to tint.
uniform float tolerance : hint_range(0.01, 1.0) = 0.3;

// The modulate on its own. (In fragment(), COLOR already has the texture
// multiplied in, so multiplying by it again would square the texture and
// zero the petals' green: yellow came out red and white magenta.)
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// How much of the key is in this pixel, if it's the key mixed with black.
	float t = clamp(dot(c.rgb, key_color) / dot(key_color, key_color), 0.0, 1.0);
	// What's left over that the key can't explain (white or green, say).
	float off = length(c.rgb - t * key_color);
	float is_key = (1.0 - smoothstep(tolerance * 0.5, tolerance, off)) * step(0.04, t);
	c.rgb = mix(c.rgb, flower_color.rgb * t, is_key);
	COLOR = c * modulate;
}
