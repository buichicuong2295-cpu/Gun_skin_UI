shader_type canvas_item;
render_mode unshaded;

uniform sampler2D backdrop : source_color, filter_linear_mipmap;
uniform vec4 accent : source_color = vec4(0.57, 0.34, 1.0, 1.0);

uniform bool use_rarity_colors = false;
uniform vec4 rim_accent : source_color = vec4(1.0);
uniform float sparkle = 0.0;
uniform float sparkle_speed = 1.3;
uniform float emphasis = 0.0;
uniform bool bold_outline_style = false;
uniform float color_saturation : hint_range(0.0, 1.0) = 1.0;

float rounded_edge(vec2 point, vec2 half_size, float radius) {
	vec2 corner = abs(point) - half_size + vec2(radius);
	return length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - radius;
}

float crystal_glint(vec2 delta, float phase) {
	vec2 point = abs(delta);
	float flicker = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(TIME * sparkle_speed + phase), 3.0);
	float rays = exp(-5.5 * min(point.x, point.y)) * (1.0 - smoothstep(0.0, 11.0, length(point)));
	return rays * flicker;
}

void fragment() {
	vec2 pixel_size = 1.0 / max(fwidth(UV), vec2(0.00001));
	float depth = use_rarity_colors ? pixel_size.y * 0.052 : 0.0;
	vec2 half_size = (pixel_size - vec2(0.0, depth)) * 0.5 - 1.0;
	vec2 center = (UV - 0.5) * pixel_size + vec2(0.0, depth * 0.5);
	float distance = rounded_edge(center, half_size, 14.0);
	float face = 1.0 - smoothstep(-0.8, 0.7, distance);
	float alpha = face;
	float rim = smoothstep(-2.2, -0.5, distance);

	vec3 art = texture(backdrop, UV).rgb;
	vec2 glow_center = (UV - vec2(0.78, 0.46)) * vec2(3.25, 1.8);
	float light = exp(-dot(glow_center, glow_center) * 2.3) * smoothstep(0.36, 0.69, UV.x);
	vec3 surface = art + accent.rgb * (light * 0.33 + 0.035);
	float lower_shade = smoothstep(0.68, 1.0, UV.y);
	surface *= 1.0 - 0.31 * lower_shade;
	vec3 rim_color = accent.rgb * 0.72 + vec3(0.07);
	if (use_rarity_colors) {
		float texture_light = dot(art, vec3(0.299, 0.587, 0.114));
		float field = 0.15 + texture_light * 1.1 + light * 0.43;
		surface = mix(surface, accent.rgb * field, 0.81);
		rim_color = mix(accent.rgb, rim_accent.rgb, smoothstep(0.14, 0.84, UV.x));
		float bevel = smoothstep(-6.0, -1.4, distance);
		float top_light = 1.0 - smoothstep(0.12, 0.58, UV.y);
		surface += rim_color * bevel * (0.06 + top_light * 0.17);
		rim = smoothstep(-3.1, -0.5, distance);
		rim_color = mix(rim_color, vec3(1.0, 0.96, 0.89), 0.32 * emphasis);
		if (sparkle > 0.0) {
			float glints = crystal_glint((UV - vec2(0.58, 0.16)) * pixel_size, 0.1)
				+ crystal_glint((UV - vec2(0.91, 0.30)) * pixel_size, 1.9)
				+ crystal_glint((UV - vec2(0.58, 0.79)) * pixel_size, 2.8)
				+ crystal_glint((UV - vec2(0.94, 0.81)) * pixel_size, 4.3);
			float facets = smoothstep(0.55, 0.64, fract(UV.x * 6.0 + UV.y * 0.55));
			facets *= 1.0 - smoothstep(0.72, 0.93, fract(UV.x * 6.0 + UV.y * 0.55));
			surface += rim_accent.rgb * (glints * 0.63 + facets * light * 0.19) * sparkle;
		}
	}
	surface = mix(surface, rim_color, rim * (0.78 + 0.17 * emphasis));
	if (use_rarity_colors) {
		float base_distance = rounded_edge(center - vec2(0.0, depth), half_size, 14.0);
		float base = 1.0 - smoothstep(-0.8, 0.7, base_distance);
		float exposed = base * (1.0 - face);
		alpha = face + exposed;
		float bottom = smoothstep(-3.4, 0.2, base_distance);
		vec3 base_color = mix(rim_color * 0.33 + vec3(0.028), vec3(0.026, 0.019, 0.050), bottom);
		surface = (surface * face + base_color * exposed) / max(alpha, 0.001);
	}
	if (bold_outline_style) {
		float field = mix(0.45, 1.12, smoothstep(0.02, 0.94, UV.x));
		float facet = step(0.58, UV.x + UV.y * 0.18) * 0.08;
		vec3 face_color = accent.rgb * (field + facet + emphasis * 0.09);
		float inner_edge = 1.0 - smoothstep(0.7, 1.8, abs(distance + 6.8));
		face_color = mix(face_color, accent.rgb * 1.2, inner_edge * 0.48);
		float luminance = dot(face_color, vec3(0.2126, 0.7152, 0.0722));
		face_color = mix(vec3(luminance), face_color, color_saturation);
		float ink_edge = smoothstep(-4.7, -3.4, distance);
		face_color = mix(face_color, vec3(0.012, 0.014, 0.021), ink_edge);
		surface = (face_color * face + vec3(0.012, 0.014, 0.021) * (alpha - face)) / max(alpha, 0.001);
	}
	COLOR = vec4(surface, alpha);
}
