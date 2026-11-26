shader_type canvas_item;
render_mode unshaded;

uniform float outline_width : hint_range(0.0, 6.0) = 3.0;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
	mat4 local_to_canvas = CANVAS_MATRIX * MODEL_MATRIX;
	vec2 scale = max(vec2(length(local_to_canvas[0].xy), length(local_to_canvas[1].xy)), vec2(0.0001));
	VERTEX += (UV * 2.0 - 1.0) * outline_width / scale;
}

float source_alpha(sampler2D art, vec2 uv) {
	vec2 valid = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return texture(art, clamp(uv, vec2(0.0), vec2(1.0))).a * valid.x * valid.y;
}

void fragment() {
	vec2 margin = fwidth(UV) * outline_width;
	vec2 uv = (UV - margin) / max(vec2(1.0) - 2.0 * margin, vec2(0.001));
	vec2 screen_pixel = fwidth(uv);
	vec4 source = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	source.a = source_alpha(TEXTURE, uv);
	float expanded_alpha = source.a;
	for (int i = 0; i < 12; i++) {
		float angle = TAU * float(i) / 12.0;
		vec2 offset = vec2(cos(angle), sin(angle)) * screen_pixel * outline_width;
		expanded_alpha = max(expanded_alpha, source_alpha(TEXTURE, uv + offset));
		expanded_alpha = max(expanded_alpha, source_alpha(TEXTURE, uv + offset * 0.5));
	}
	float ink = expanded_alpha * (1.0 - source.a) * outline_color.a;
	float alpha = source.a + ink;
	vec3 rgb = (source.rgb * source.a + outline_color.rgb * ink) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha) * vertex_tint;
}
