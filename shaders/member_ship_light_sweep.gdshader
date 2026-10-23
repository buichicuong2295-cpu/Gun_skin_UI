// LightSweep2.fsh + AnimationUtils.lightSweep (client_master) — a light band sweeping across the node, again and
// again (Con Bang member names, MemberShipNameEffect). One sweep = u_time_each s (pivot -1 -> 2), then u_delay s.
// uv = the node's local position / u_size.
shader_type canvas_item;

uniform vec2 u_size = vec2(100.0, 30.0);
uniform vec2 u_origin = vec2(0.0);  // the local rect origin (a spine: its bounds)
uniform float u_time_offset = 0.0;
uniform float u_time_each = 1.5;
uniform float u_delay = 1.0;
uniform float u_angle = 60.0;
uniform float u_width = 1.0;  // 0..1
uniform float u_bright = 0.7;  // 0..1

varying vec2 v_local;

void vertex() {
	v_local = (VERTEX - u_origin) / max(u_size, vec2(1.0));
}

void fragment() {
	float t = mod(TIME + u_time_offset, u_time_each + u_delay);
	float pivot = 3.0 * (t / max(u_time_each, 0.001)) - 1.0;
	float angle = -radians(u_angle);
	float w = u_width / abs(cos(angle));
	float dx = 0.5 - pivot;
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
