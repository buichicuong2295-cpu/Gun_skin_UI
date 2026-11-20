shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec4 art = COLOR;
	vec2 edge = min(UV, vec2(1.0) - UV);
	float feather = smoothstep(0.0, 0.16, min(edge.x, edge.y));
	float intensity = max(art.r, max(art.g, art.b));
	float opacity = smoothstep(0.05, 0.88, intensity) * feather;
	vec3 gold = (art.rgb / max(intensity, 0.01)) * vec3(1.0, 0.95, 0.68);
	COLOR = vec4(gold, art.a * opacity);
}
