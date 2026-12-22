// Advertising panels. Each sign picks one of five designs from its seed (COLOR.a) and draws it
// on a dark screen in the instance colour and a partner to it: brush-like lettering in a neon
// frame, a striped sun, scrolling tickers, marching arrows, and slow target rings.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float strength = 1.0;

varying flat vec4 col;
varying flat vec2 metres;   // size of this panel

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	col = COLOR;
	metres = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
}

float bar(float x, float c, float half_w, float fw) {
	return 1.0 - smoothstep(half_w - fw, half_w + fw, abs(x - c));
}

// An invented character: a few strokes chosen from a small set, so a row reads as writing.
float glyph(vec2 p, float id, float fw) {
	if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) {
		return 0.0;
	}
	float in_x = step(0.12, p.x) * step(p.x, 0.88);
	float in_y = step(0.10, p.y) * step(p.y, 0.90);
	float w = 0.055;
	float g = 0.0;
	g = max(g, step(0.35, hash(vec2(id, 1.0))) * bar(p.y, 0.16, w, fw) * in_x);
	g = max(g, step(0.45, hash(vec2(id, 2.0))) * bar(p.y, 0.50, w, fw) * in_x);
	g = max(g, step(0.35, hash(vec2(id, 3.0))) * bar(p.y, 0.84, w, fw) * in_x);
	g = max(g, step(0.55, hash(vec2(id, 4.0))) * bar(p.x, 0.18, w, fw) * in_y);
	g = max(g, step(0.40, hash(vec2(id, 5.0))) * bar(p.x, 0.50, w, fw) * in_y);
	g = max(g, step(0.55, hash(vec2(id, 6.0))) * bar(p.x, 0.82, w, fw) * in_y);
	g = max(g, step(0.70, hash(vec2(id, 7.0))) * bar(p.x + p.y, 1.1, w * 1.4, fw) * step(0.45, p.y) * in_x * in_y);
	return g;
}

void fragment() {
	// Metres from the lower left corner, whichever side is seen.
	vec2 uv = vec2(FRONT_FACING ? UV.x : 1.0 - UV.x, 1.0 - UV.y);
	vec2 m = uv * metres;
	float seed = floor(col.a * 251.0);
	float fw = max(fwidth(m.x), fwidth(m.y));
	vec3 a = col.rgb;
	vec3 b = mix(vec3(1.0, 0.95, 0.85), a.brg, 0.65);
	bool tall = metres.y > metres.x * 1.15;
	float kind = floor(hash(vec2(seed, 3.0)) * 5.0);
	float small = min(metres.x, metres.y);
	vec3 screen = a * 0.05;
	vec3 lit = vec3(0.0);

	// Neon frame.
	vec2 edge = min(m, metres - m);
	float inset = small * 0.05;
	float frame = bar(min(edge.x, edge.y), inset, small * 0.012 + 0.03, fw);
	float inside = step(inset * 1.8, min(edge.x, edge.y));

	if (kind < 1.0 || tall) {
		// Lettering: one column on tall signs, one or two rows on wide ones.
		float cell = tall ? metres.x - inset * 4.0 : (metres.y - inset * 4.0) * (hash(vec2(seed, 8.0)) > 0.5 ? 1.0 : 0.5);
		cell = max(cell, 0.5);
		vec2 q = (m - inset * 2.0) / cell;
		vec2 id = floor(q);
		vec2 cells = floor((metres - inset * 4.0) / cell + 0.01);
		float on = step(id.x, cells.x - 1.0) * step(id.y, cells.y - 1.0) * step(0.0, min(id.x, id.y));
		float n = id.x + id.y * 13.0 + seed * 3.0;
		float g = glyph(fract(q), n, fw / cell) * on;
		// The letters light one after another, hold, then go out together.
		float order = tall ? cells.y - id.y : id.x + (cells.y - 1.0 - id.y) * cells.x;
		float clock = fract(TIME * 0.09 + hash(vec2(seed, 5.0))) * 1.25;
		float shown = step(order / max(cells.x * cells.y, 1.0), clock * 3.0) * step(clock, 1.18);
		float halo = 0.10;
		lit += mix(a, b, step(0.6, hash(vec2(id.y, seed)))) * g * (0.12 + 0.88 * shown) * 1.7 + a * halo * inside * shown;
	} else if (kind < 2.0) {
		// A striped sun going down over a grid.
		vec2 c = vec2(metres.x * 0.5, metres.y * 0.56);
		float r = length(m - c) / (metres.y * 0.34);
		float y = (m.y - c.y) / (metres.y * 0.34);
		float slots = step(0.12 + max(-y, 0.0) * 0.45, fract(y * 4.5 + TIME * 0.35)) + step(0.1, y);
		vec3 sun = mix(vec3(1.0, 0.25, 0.55), vec3(1.0, 0.8, 0.25), clamp(y * 0.5 + 0.5, 0.0, 1.0));
		lit += sun * (1.0 - smoothstep(0.97, 1.03, r)) * clamp(slots, 0.0, 1.0) * 1.25;
		lit += a * exp(-max(r - 1.0, 0.0) * 2.4) * 0.35 * inside * step(1.0, r);
		float ground = step(m.y, metres.y * 0.24);
		float depth = 1.0 / max(0.27 - m.y / metres.y, 0.03);
		float gx = abs(fract((m.x - c.x) / metres.x * depth * 0.9) - 0.5);
		float gy = abs(fract(depth * 0.7 - TIME * 0.6) - 0.5);
		lit *= 1.0 - ground;
		lit += b * ground * inside * max(smoothstep(0.42, 0.5, gx), smoothstep(0.40, 0.5, gy)) * 0.8;
	} else if (kind < 3.0) {
		// Tickers running opposite ways.
		float rows = 3.0;
		float h = (metres.y - inset * 4.0) / rows;
		float row = floor((m.y - inset * 2.0) / h);
		float dir = mod(row, 2.0) * 2.0 - 1.0;
		vec2 q = vec2(m.x / h + TIME * dir * (0.8 + hash(vec2(row, seed))), fract((m.y - inset * 2.0) / h));
		float g = glyph(vec2(fract(q.x), q.y * 1.3 - 0.15), floor(q.x) + row * 31.0 + seed, fw / h) * inside;
		bool invert = row == 1.0;
		lit += invert ? b * (1.0 - g) * 0.55 * inside : a * g * 1.6;
	} else if (kind < 4.0) {
		// Arrows, marching.
		float s = metres.y;
		float v = abs(uv.y - 0.5) * s;
		float x = fract((m.x + v) / (s * 0.62) - TIME * 0.9);
		float body = step(v, s * 0.34) * inside;
		float level = 0.25 + 0.75 * step(0.5, fract(floor((m.x + v) / (s * 0.62) - TIME * 0.9) * 0.5));
		lit += mix(a, b, level) * smoothstep(0.0, 0.04, x) * (1.0 - smoothstep(0.46, 0.5, x)) * body * 1.5 * level;
	} else {
		// Rings breathing around a mark, with a strip of text underneath.
		vec2 c = vec2(metres.x * 0.5, metres.y * 0.58);
		float r = length(m - c) / (metres.y * 0.30);
		float ring = smoothstep(0.35, 0.5, abs(fract(r * 2.5 - TIME * 0.4) - 0.5)) * (1.0 - smoothstep(0.9, 1.1, r));
		float ang = atan(m.y - c.y, m.x - c.x);
		ring *= 0.35 + 0.65 * step(0.3, fract(ang / 6.2832 * 3.0 + TIME * 0.15 * (floor(r * 2.5) - 1.0)));
		lit += mix(b, a, clamp(r, 0.0, 1.0)) * ring * 1.6 * inside;
		float h = metres.y * 0.16;
		vec2 q = vec2((m.x - inset * 2.0) / h, (m.y - inset * 1.9) / h);
		lit += a * glyph(vec2(fract(q.x), q.y), floor(q.x) + seed, fw / h) * inside * step(q.y, 1.0) * 1.4;
	}

	lit += mix(a, b, 0.25) * frame * 1.7;
	// Up close it is an LED wall; now and then the feed stutters.
	float near = 1.0 - smoothstep(0.02, 0.09, fw);
	vec2 led = abs(fract(m * 5.0) - 0.5);
	lit *= 1.0 - near * 0.55 * smoothstep(0.28, 0.46, max(led.x, led.y));
	float glitch = step(0.985, hash(vec2(floor(TIME * 9.0), seed)));
	lit *= 1.0 - 0.6 * glitch * step(0.5, hash(vec2(floor(m.y * 1.5), floor(TIME * 24.0))));
	lit *= 0.94 + 0.06 * sin(TIME * 40.0 + seed);
	ALBEDO = screen + lit * strength;
}
