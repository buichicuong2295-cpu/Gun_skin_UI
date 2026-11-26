shader_type canvas_item;
uniform float sealed : hint_range(0.0, 1.0) = 1.0;
varying vec4 item_tint;
void vertex() {
	item_tint = COLOR;
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float gray = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(tex.rgb, vec3(gray) * vec3(0.81, 0.91, 1.0), sealed * 0.62), tex.a) * item_tint;
}
