shader_type canvas_item;

// Clip the car where a near rail sits in front of it.
// rail_local_y is the rail depth expressed in the sprite's local Y.
uniform float rail_local_y = 10000.0;
uniform float clip_enabled = 0.0;

void fragment() {
	vec4 col = texture(TEXTURE, UV) * COLOR;
	if (clip_enabled > 0.5 && VERTEX.y > rail_local_y) {
		col.a = 0.0;
	}
	COLOR = col;
}
