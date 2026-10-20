// Spine "multiply" slots. Godot's blend_mul ignores alpha, so a multiply slot keyed to
// alpha 0 still darkens what's behind it. Fade toward white instead: white * dst = dst.
shader_type canvas_item;
render_mode blend_mul;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(vec3(1.0), c.rgb, c.a), 1.0);
}
