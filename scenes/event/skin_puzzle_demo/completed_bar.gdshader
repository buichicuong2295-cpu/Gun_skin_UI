shader_type canvas_item;
render_mode unshaded;

uniform float speed = 0.45;
uniform vec4 glow_color : source_color = vec4(0.55, 1.0, 0.28, 1.0);

void fragment() {
	vec2 point = UV * vec2(534.0, 62.0) - vec2(267.0, 31.0);
	vec2 corner = abs(point) - vec2(236.0, 0.0);
	float distance = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - 19.0;
	float inside = 1.0 - smoothstep(-1.0, 0.7, distance);
	float phase = TIME * speed;
	float pulse = 0.78 + 0.22 * sin(phase * TAU);
	float halo = exp(-max(distance, 0.0) / 4.0) * (1.0 - inside) * 0.65 * pulse;
	float sweep_position = fract(phase * 0.65) * 1.5 - 0.25;
	float sweep = 1.0 - smoothstep(0.0, 0.075, abs(UV.x + (UV.y - 0.5) * 0.035 - sweep_position));
	float shine = inside * sweep * 0.27;
	COLOR = vec4(mix(glow_color.rgb, vec3(1.0), inside), (halo + shine) * glow_color.a);
}
