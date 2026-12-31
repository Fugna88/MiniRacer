shader_type canvas_item;

// Clip only the car pixels that overlap nearby near-side rail segments.
// Rail endpoints are in the sprite's local space. clip_count == 0 disables clipping.
uniform int clip_count = 0;
uniform vec2 clip_a0 = vec2(0.0);
uniform vec2 clip_b0 = vec2(0.0);
uniform vec2 clip_a1 = vec2(0.0);
uniform vec2 clip_b1 = vec2(0.0);
uniform vec2 clip_a2 = vec2(0.0);
uniform vec2 clip_b2 = vec2(0.0);
uniform vec2 clip_a3 = vec2(0.0);
uniform vec2 clip_b3 = vec2(0.0);
uniform vec2 clip_a4 = vec2(0.0);
uniform vec2 clip_b4 = vec2(0.0);
uniform vec2 clip_a5 = vec2(0.0);
uniform vec2 clip_b5 = vec2(0.0);
uniform float clip_radius = 4.5;

float segment_distance(vec2 point, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float denom = dot(ab, ab);
	float t = 0.0;
	if (denom > 0.0001) {
		t = clamp(dot(point - a, ab) / denom, 0.0, 1.0);
	}
	return distance(point, a + ab * t);
}

bool hits_rail(vec2 point) {
	if (clip_count > 0 && segment_distance(point, clip_a0, clip_b0) <= clip_radius) return true;
	if (clip_count > 1 && segment_distance(point, clip_a1, clip_b1) <= clip_radius) return true;
	if (clip_count > 2 && segment_distance(point, clip_a2, clip_b2) <= clip_radius) return true;
	if (clip_count > 3 && segment_distance(point, clip_a3, clip_b3) <= clip_radius) return true;
	if (clip_count > 4 && segment_distance(point, clip_a4, clip_b4) <= clip_radius) return true;
	if (clip_count > 5 && segment_distance(point, clip_a5, clip_b5) <= clip_radius) return true;
	return false;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV) * COLOR;
	if (clip_count > 0 && hits_rail(VERTEX.xy)) {
		col.a = 0.0;
	}
	COLOR = col;
}
