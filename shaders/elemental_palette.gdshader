shader_type canvas_item;
render_mode unshaded;

uniform vec4 edge_color : source_color = vec4(0.0, 0.6, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.15, 1.0, 1.0, 1.0);
uniform bool dual_tone = false;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float peak = max(source.r, max(source.g, source.b));
	float value = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	float low = min(source.r, min(source.g, source.b));
	float white_core = pow(low / max(peak, 0.001), 5.0) * smoothstep(0.65, 1.0, value);
	float blend = smoothstep(0.25, 0.95, value);
	if (dual_tone) {
		blend = mix(blend, smoothstep(0.15, 0.85, UV.x), 0.65);
	}
	vec3 palette = mix(edge_color.rgb, core_color.rgb, blend);
	vec3 rgb = mix(palette * value, vec3(value), white_core * 0.65);
	COLOR = vec4(rgb * vertex_tint.rgb, source.a * vertex_tint.a);
}
