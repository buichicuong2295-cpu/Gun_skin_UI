shader_type canvas_item;

// The artwork of a collection whose base gun is not owned yet: drained of colour, so that it reads at a glance as
// "not yours yet" next to the full-colour ones.
uniform float amount : hint_range(0.0, 1.0) = 0.92;
uniform float brightness : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(grey), amount) * brightness;
}
