// ShaderUtils.outlineColor (yellowOutline: color (1, 1, 0), width 3): a solid outline around the opaque pixels of a
// sprite / spine attachment. The outline sits where the pixel is transparent but a neighbour within `width` texels is
// not; the opaque pixels keep their colour. (In Godot 4 the fragment COLOR already holds texture x vertex colour.)
// Spine meshes are cut tight around their pictures, so like in Cocos the outline only shows inside each attachment.
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 0.0, 1.0);
uniform float width = 3.0;

void fragment() {
	vec4 base = COLOR;
	vec2 px = TEXTURE_PIXEL_SIZE * width;
	float a = 0.0;
	for (int i = 0; i < 8; i++) {
		float ang = float(i) * 0.7853982;
		a = max(a, texture(TEXTURE, UV + vec2(cos(ang), sin(ang)) * px).a);
	}
	vec4 o = vec4(outline_color.rgb, outline_color.a * a);
	COLOR = mix(o, base, base.a);
}
