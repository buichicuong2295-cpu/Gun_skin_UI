shader_type canvas_item;

uniform vec2 face_size = vec2(310.0, 96.0);
uniform float border_width = 3.9;
const vec2 PADDING = vec2(10.0, 15.0);

float face_alpha(sampler2D artwork, vec2 point) {
	vec2 uv = point / face_size;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(artwork, uv).a;
}

float expanded_face(sampler2D artwork, vec2 point, float width) {
	float alpha = face_alpha(artwork, point);
	for (int i = 0; i < 12; i++) {
		float angle = TAU * float(i) / 12.0;
		alpha = max(alpha, face_alpha(artwork, point + vec2(cos(angle), sin(angle)) * width));
	}
	return alpha;
}

void fragment() {
	vec2 point = UV * (face_size + PADDING * 2.0) - PADDING;
	float rim = expanded_face(TEXTURE, point, border_width);
	float depth = expanded_face(TEXTURE, point - vec2(0.0, 5.0), border_width);
	float shadow = expanded_face(TEXTURE, point - vec2(0.0, 9.0), border_width + 1.0);
	vec3 ink = mix(vec3(0.25, 0.08, 0.27), vec3(0.065, 0.025, 0.075), rim);
	COLOR = vec4(ink, max(max(rim, depth), shadow * 0.47));
}