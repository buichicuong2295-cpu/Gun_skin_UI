shader_type canvas_item;
uniform vec3 gem_color : source_color = vec3(0.24, 0.95, 0.22);
varying vec4 item_tint;
void vertex() {
	item_tint = COLOR;
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float mask = smoothstep(0.025, 0.18, tex.g - max(tex.r, tex.b));
	float brightness = max(tex.r, max(tex.g, tex.b));
	vec3 colored = mix(gem_color * brightness, vec3(brightness), pow(min(tex.r, tex.b), 2.0));
	COLOR = vec4(mix(tex.rgb, colored, mask), tex.a) * item_tint;
}
