shader_type canvas_item;
uniform vec3 palette : source_color = vec3(1.0);
void fragment() {
	vec4 texel = COLOR;
	float light = dot(texel.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(texel.rgb, mix(palette * light, vec3(1.0), smoothstep(0.45, 1.0, light)), 0.72), texel.a);
}