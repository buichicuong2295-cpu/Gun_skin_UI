shader_type canvas_item;

uniform float outline_width : hint_range(0.0, 6.0) = 3.0;
varying vec4 item_tint;

void vertex() {
	item_tint = COLOR;
}

void fragment() {
	vec4 artwork = texture(TEXTURE, UV);
	vec2 pixel_x = dFdx(UV);
	vec2 pixel_y = dFdy(UV);
	float silhouette = artwork.a;
	if (artwork.a < 0.995) {
		for (int step = 0; step < 16; step++) {
			float angle = TAU * float(step) / 16.0;
			vec2 offset = (pixel_x * cos(angle) + pixel_y * sin(angle)) * outline_width;
			float neighbor = texture(TEXTURE, UV + offset).a;
			silhouette = max(silhouette, smoothstep(0.25, 0.65, neighbor));
		}
	}
	float alpha = max(artwork.a, silhouette);
	COLOR = vec4(artwork.rgb * artwork.a / max(alpha, 0.001), alpha) * item_tint;
}
