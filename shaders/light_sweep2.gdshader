// LightSweep2.fsh (client_master, ShaderUtils.lightSweep2) — one light band through u_pivot (0.5 = the centre),
// tilted u_angle, u_width wide (0..1), u_bright (0..1). AnimationUtils.lightSweep moves u_pivot -1 -> 2.
// uv = the node's local position / u_size (v_transformTexCoord: the sprite frame, y down).
shader_type canvas_item;

uniform vec2 u_size = vec2(100.0, 100.0);
uniform vec2 u_origin = vec2(0.0);  // the local rect origin (a centred Sprite2D: -size / 2)
uniform float u_pivot = 0.5;
uniform float u_angle = 60.0;
uniform float u_width = 1.0;
uniform float u_bright = 0.7;

varying vec2 v_local;

void vertex() {
	v_local = (VERTEX - u_origin) / max(u_size, vec2(1.0));
}

void fragment() {
	float angle = -radians(u_angle);
	float w = u_width / abs(cos(angle));
	float dx = 0.5 - u_pivot;
	float c_x = v_local.y - ((v_local.x + dx) - 0.5) * tan(angle);
	float max_x = 0.5 + w * 0.5;
	float min_x = 0.5 - w * 0.5;
	if (c_x <= min_x || c_x >= max_x) {
		c_x = 0.0;
	} else {
		c_x = (c_x - min_x) / w;
	}
	float col = sin(radians(c_x * 180.0));
	col *= col * col * col;
	col = clamp(col, 0.0, 1.0) * u_bright;
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(tex.rgb + vec3(col) * tex.a, tex.a);
}
