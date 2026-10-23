// LightSweep.fsh (client_master, ShaderUtils.lightSweep) — a diagonal light band (a = y + 2x) that keeps running
// across the node: col = sin(a - 4 t)^3 * 0.6, clamped 0..0.7 (CC_SinTime[3] rotated 3 times = sin / cos of 4 t).
// uv = the node's local position / u_size (v_transformTexCoord: the sprite frame, y down).
shader_type canvas_item;

uniform vec2 u_size = vec2(100.0, 100.0);
uniform vec2 u_origin = vec2(0.0);  // the local rect origin (a centred Sprite2D: -size / 2)

varying vec2 v_local;

void vertex() {
	v_local = (VERTEX - u_origin) / max(u_size, vec2(1.0));
}

void fragment() {
	float a = v_local.y + v_local.x * 2.0;
	float col = sin(a - 4.0 * TIME);
	col *= col * col * 0.6;
	col = clamp(col, 0.0, 0.7);
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(tex.rgb + vec3(col) * tex.a, tex.a);
}
