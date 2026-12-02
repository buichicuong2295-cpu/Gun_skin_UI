shader_type canvas_item;
render_mode blend_add;

// The finish of the top ("Hàng Hiệu") tier. Laid over a card, extended `margin` pixels past its edge:
//  - a soft aura in the tip colour behind sharp tongues of fire licking up round the frame (tallest on top),
//  - a crisp hot line right on the frame with a little bloom,
//  - two comets of light running round the frame (one gold, one in the tip colour), like energy flowing round the skin,
//  - glitter caught in the flames, and every few seconds a light band sweeping across the card.
// Everything breathes slowly. Drawn additively; it takes no input.
// With margin = 0 (the tier heading bar) only what lies on and inside the frame is left.

uniform vec2 size = vec2(204.0, 272.0);   // the whole overlay, margin included
uniform float margin = 16.0;
uniform float radius = 16.0;
uniform float phase = 0.0;        // desynchronises the cards
uniform float sheen_strength = 0.4;
uniform float ring : hint_range(0.0, 1.0) = 1.0;       // the light ring round the frame (hot line + running comets); 0 = none
uniform float strength : hint_range(0.0, 1.0) = 1.0;   // 1 = the top tier; the tier below runs the same fire weaker
uniform vec4 gold : source_color = vec4(1.0, 0.78, 0.26, 1.0);
uniform vec4 violet : source_color = vec4(0.74, 0.32, 1.0, 1.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 half_size = size * 0.5 - vec2(margin);
	float d = rounded_box(p, half_size, radius);   // < 0 inside the card, > 0 outside it
	float inside = step(d, 0.0);
	float outside = 1.0 - inside;
	float seed = phase * 17.0;
	float power = pow(strength, 0.75);             // brightness falls off a little more gently than the size of the fire
	float breathe = 0.88 + 0.12 * sin(TIME * 1.3 + phase * 6.28);

	// --- fire -------------------------------------------------------------------------------------------------
	// noise scrolling upward, stretched vertically and bent sideways by a slower noise: pointed, swaying tongues
	float warp = value_noise(vec2(p.x * 0.045, p.y * 0.03 + TIME * 0.9) + seed) - 0.5;
	float n1 = value_noise(vec2(p.x * 0.12 + warp * 1.6, p.y * 0.05 + TIME * 2.4) + seed) * 0.62
			+ value_noise(vec2(p.x * 0.27 - warp, p.y * 0.1 + TIME * 3.6) + seed + 7.3) * 0.38;
	float n2 = value_noise(vec2(p.x * 0.06 - warp, p.y * 0.035 + TIME * 1.3) + seed + 31.0);
	// tall on top, moderate on the sides, low under the card
	float up = clamp(-p.y / max(half_size.y, 1.0), 0.0, 1.0);
	float down = clamp(p.y / max(half_size.y, 1.0), 0.0, 1.0);
	float side = 0.5 + 0.5 * up * up - 0.2 * down;
	float reach_base = margin * strength * side * breathe;
	float tongue = pow(clamp(n1 * 1.8 - 0.3, 0.0, 1.0), 1.3);
	float reach_front = reach_base * (0.25 + 1.2 * tongue);
	float reach_back = reach_base * (0.6 + 0.9 * n2);
	float front = clamp(1.0 - d / max(reach_front, 0.001), 0.0, 1.0) * outside;
	float back = pow(clamp(1.0 - d / max(reach_back, 0.001), 0.0, 1.0), 1.6) * outside;
	float edge_fade = 1.0 - smoothstep(margin * 0.72, max(margin, 0.001), d);   // never a hard cut at the overlay's edge
	front *= edge_fade;
	back *= edge_fade;
	float flicker = 0.86 + 0.14 * sin(TIME * 7.0 + phase * 6.28 + p.x * 0.07);

	vec3 hot = vec3(1.0, 0.95, 0.78);
	vec3 col = violet.rgb * back * 0.85;                                            // the aura behind
	col += mix(violet.rgb * 1.3, gold.rgb * 1.1, smoothstep(0.3, 0.75, front)) * pow(front, 0.8) * flicker * 1.3;
	col += hot * pow(front, 6.0) * 0.35;                                            // white-hot where it leaves the frame
	// the same fire just inside the frame, kept thin so it never reaches the caption or the badge
	float inner = smoothstep(-6.0, 0.0, d) * inside;
	col += mix(violet.rgb, gold.rgb, 0.5) * inner * inner * (0.3 + 0.4 * n1);
	col *= power;

	// --- the hot line on the frame ----------------------------------------------------------------------------
	float line = exp(-d * d / 0.9);
	float bloom = exp(-abs(d) / mix(2.0, 4.5, outside)) * 0.28;
	col += (mix(gold.rgb, hot, 0.3) * line * (0.4 + 0.3 * n2) + gold.rgb * bloom) * power * breathe * ring;

	// --- two comets running round the frame --------------------------------------------------------------------
	float turn = atan(p.y / max(half_size.y, 1.0), p.x / max(half_size.x, 1.0)) / 6.2831853 + 0.5;
	float lag = fract(TIME * 0.3 + phase - turn);      // 0 at the head, growing along the tail
	float lag2 = fract(lag + 0.5);
	float hug = exp(-abs(d) / 2.6);                    // the tail hugs the frame
	float head_glow = exp(-abs(d) / 5.5);              // the head is a little fatter
	float tail_decay = 7.0 / max(strength, 0.05);     // weaker = shorter tails as well as dimmer ones
	float tail1 = exp(-lag * tail_decay) + exp(-(1.0 - lag) * 90.0);
	float tail2 = exp(-lag2 * tail_decay) + exp(-(1.0 - lag2) * 90.0);
	float head1 = exp(-lag * 70.0) + exp(-(1.0 - lag) * 70.0);
	float head2 = exp(-lag2 * 70.0) + exp(-(1.0 - lag2) * 70.0);
	col += (mix(gold.rgb, hot, 0.5) * (tail1 * hug * 1.1 + head1 * head_glow * 0.9)
			+ mix(violet.rgb, hot, 0.3) * (tail2 * hug * 1.1 + head2 * head_glow * 0.9)) * strength * ring;

	// --- glitter caught in the flames --------------------------------------------------------------------------
	vec2 gp = (p + vec2(0.0, TIME * 9.0)) / 8.0;
	vec2 cell = floor(gp);
	float pick = hash(cell + phase * 31.0);
	vec2 local = fract(gp) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 9.7)) - 0.5) * 0.5;
	float r = length(local);
	float star = smoothstep(0.2, 0.03, r) + smoothstep(0.07, 0.0, min(abs(local.x), abs(local.y))) * smoothstep(0.42, 0.05, r);
	float twinkle = pow(max(0.0, sin(TIME * 3.4 + pick * 40.0)), 10.0);
	float zone = max(max(front, back * 0.8), exp(-abs(d) / 5.0) * 0.7);
	col += hot * step(1.0 - 0.14 * strength, pick) * twinkle * star * zone * 2.0 * power;   // weaker = fewer of them too

	// --- the light band across the card ------------------------------------------------------------------------
	float cycle = fract(TIME / 3.4 + phase);
	float centre = mix(-0.5, 1.7, cycle);
	float along = UV.x + UV.y * 0.55;
	float band = exp(-pow((along - centre) * 7.5, 2.0));
	col += vec3(1.0, 0.93, 0.72) * band * sheen_strength * strength * inside;

	COLOR = vec4(col, 1.0);
}
