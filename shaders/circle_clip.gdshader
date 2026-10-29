// Avatar: the round picture clip without clip_children (on GLES3 a clip_children item is a canvas group, which
// copies the back buffer every frame: ~1.2 ms a frame on the Galaxy A10 for the 4 seats of a room).
// The ellipse is in the item's local space: center / radius (half the clip size), soft edge as the old radial mask
// (alpha 1 -> 0 from 0.985 to 1.0 of the radius).
shader_type canvas_item;

uniform vec2 center;
uniform vec2 radius = vec2(1.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float r = length((local_pos - center) / radius);
	COLOR.a *= 1.0 - smoothstep(0.985, 1.0, r);
}
