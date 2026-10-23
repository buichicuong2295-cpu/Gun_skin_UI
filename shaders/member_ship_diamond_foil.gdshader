// DiamondFoil.fsh (client_master res/shaders) — the iridescent diamond foil on the Than Long member names
// (MemberShipNameEffect). uv = the node's local position / u_size (the whole label, not per glyph).
shader_type canvas_item;

uniform vec2 u_size = vec2(100.0, 30.0);
uniform vec2 u_origin = vec2(0.0);  // the local rect origin (a spine: its bounds)
uniform float u_time_offset = 0.0;
uniform float u_speed = 0.25;
uniform float u_bands = 22.0;
uniform float u_specSharp = 16.0;
uniform float u_sat = 0.5;  // 0 = white, 1 = full rainbow
uniform float u_bright = 1.0;

varying vec2 v_local;

void vertex() {
	v_local = (VERTEX - u_origin) / max(u_size, vec2(1.0));
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	// (Cocos uv is bottom-up)
	vec2 uv = vec2(v_local.x, 1.0 - v_local.y);
	float t = (TIME + u_time_offset) * u_speed;
	float h = fract(uv.x * 0.75 - uv.y * 0.35 + t);
	vec3 iri = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	iri = mix(vec3(0.90, 0.95, 1.0), iri, u_sat);
	float band = sin((uv.x + uv.y * 0.4) * u_bands - t * 9.0);
	float spec = pow(max(band, 0.0), u_specSharp);
	float shade = mix(0.72, 1.18, uv.y) * u_bright;
	// the glyph colour masks it: white glyph -> foil, black outline stays black
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb = iri * shade * tex.rgb + vec3(spec) * lum;
	COLOR = vec4(rgb, tex.a);
}
