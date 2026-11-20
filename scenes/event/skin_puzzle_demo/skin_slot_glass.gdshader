shader_type canvas_item;
render_mode unshaded;

uniform vec4 upper_tint : source_color = vec4(0.16, 0.44, 0.59, 1.0);
uniform vec4 lower_tint : source_color = vec4(0.13, 0.18, 0.37, 1.0);

uniform vec4 rim_tint : source_color = vec4(0.79, 0.98, 1.0, 1.0);

float rounded_box(vec2 point, vec2 half_size, float radius) {
	vec2 edge = abs(point) - half_size + vec2(radius);
	return length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - radius;
}

void fragment() {
	// Use the rendered pixel size so the bevel remains rounded on both slot heights.
	vec2 pixels = 1.0 / max(vec2(length(dFdx(UV)), length(dFdy(UV))), vec2(0.00001));
	vec2 point = (UV - 0.5) * pixels;
	vec2 half_size = pixels * 0.5 - vec2(3.0, 5.0);
	float radius = min(19.0, pixels.y * 0.20);
	float distance = rounded_box(point + vec2(0.0, 2.0), half_size, radius);
	float face = 1.0 - smoothstep(-0.65, 0.65, distance);
	float base_distance = rounded_box(point - vec2(0.0, 2.0), half_size, radius);
	float depth = (1.0 - smoothstep(-0.65, 0.65, base_distance)) * (1.0 - face);
	float rim = 1.0 - smoothstep(0.5, 2.0, abs(distance));
	float inner_rim = 1.0 - smoothstep(0.0, 2.0, abs(distance + 2.7));

	vec3 glass = mix(upper_tint.rgb, lower_tint.rgb, smoothstep(0.03, 0.94, UV.y));
	float gloss_y = (UV.y - 0.10) * 7.0;
	float upper_gloss = exp(-gloss_y * gloss_y);
	float gloss_x = (UV.x - 0.23) * 3.6;
	float arc = exp(-gloss_x * gloss_x);
	glass = mix(glass, vec3(0.70, 0.94, 1.0), upper_gloss * (0.07 + arc * 0.21));
	glass = mix(glass, vec3(0.52, 0.44, 0.91), pow(UV.x, 3.0) * 0.14);
	vec3 edge = mix(vec3(0.49, 0.54, 0.84), rim_tint.rgb, 1.0 - UV.y);
	glass = mix(glass, edge, rim * 0.66 + inner_rim * (0.06 + upper_gloss * 0.15));
	COLOR = vec4(mix(lower_tint.rgb * 0.57, glass, face), face * 0.75 + depth * 0.68);
}
