// Trees: a trunk and cards of foliage cut out by the shader. Vertex colour times the instance
// tint; UV2.x picks the surface (0 bark, 1 pine bough, 2 leaf spray), UV runs across and out
// along a card. They sway in the wind, each on its own phase, boughs a little more than trunks.
shader_type spatial;
render_mode cull_disabled;

uniform float sway = 1.0;

varying vec3 col;
varying float kind;
varying float seed;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	col = COLOR.rgb;
	kind = UV2.x;
	seed = UV2.y;
	vec3 at = MODEL_MATRIX[3].xyz;
	float phase = at.x * 0.05 + at.z * 0.07;
	float bend = max(VERTEX.y - 2.0, 0.0) / 12.0;
	VERTEX.x += sin(TIME * 1.3 + phase) * bend * bend * 0.35 * sway;
	VERTEX.z += cos(TIME * 1.05 + phase) * bend * bend * 0.25 * sway;
	VERTEX.y += sin(TIME * 2.6 + phase * 3.0 + seed * 30.0) * UV.y * step(0.5, kind) * 0.07 * sway;
}

void fragment() {
	float cut = 1.0;
	vec3 c = col;
	if (kind > 1.5) {
		// A spray of leaves: overlapping ovals in a jittered grid, ragged at the rim.
		vec2 p = UV * 7.0 + seed * 13.0;
		vec2 id = floor(p);
		cut = 0.0;
		float shade = 0.0;
		for (int k = 0; k < 4; k++) {
			vec2 g = id + vec2(float(k & 1), float(k >> 1)) - step(fract(p), vec2(0.5));
			float r = hash21(g);
			vec2 d = p - g - 0.5 - (vec2(r, hash21(g + 3.7)) - 0.5) * 0.7;
			float a = r * 6.28;
			d = vec2(d.x * cos(a) + d.y * sin(a), -d.x * sin(a) + d.y * cos(a));
			float leaf = 1.0 - length(d * vec2(1.25, 2.1));
			if (leaf > cut) { cut = leaf; shade = r; }
		}
		cut *= 1.35 - length(UV - 0.5) * 2.1;
		cut = smoothstep(0.0, 0.5, cut);
		c *= 0.7 + 0.65 * shade;
	} else if (kind > 0.5) {
		// A bough: twigs swept outward off a stem, each fringed with needles.
		float x = abs(UV.x - 0.5 + (hash21(vec2(floor(UV.y * 6.0), seed)) - 0.5) * 0.05) * 2.0;
		float y = UV.y;
		float width = pow(1.0 - y, 0.75) * smoothstep(-0.15, 0.2, y) + 0.05;
		float twig = abs(fract((y - x * 0.42) * 9.0 + seed * 5.0) - 0.5) * 2.0;
		float needles = 0.5 + 0.5 * sin((y + x * 0.5) * 210.0);
		float edge = width * (0.72 + 0.28 * hash21(vec2(floor((y - x * 0.42) * 9.0 + seed * 5.0), seed)));
		cut = smoothstep(edge, edge - 0.12, x) * smoothstep(1.02 - 0.12 * needles, 0.6, twig * smoothstep(0.03, 0.2, x));
		c *= mix(0.55, 1.35, smoothstep(0.1, 1.0, y)) * (0.85 + 0.3 * needles);
	} else {
		// Bark, with the dark scars of a birch where the trunk is white.
		c *= 0.7 + 0.5 * hash21(floor(vec2(UV.x * 24.0, UV.y * 40.0)));
		float white = smoothstep(0.4, 0.55, col.g);
		c = mix(c, vec3(0.03), white * step(0.78, hash21(floor(vec2(UV.x * 5.0, UV.y * 46.0)) + 2.0)));
	}
	ALBEDO = c;
	ALPHA = cut;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // the normals point out of the crown, not off the card
	ROUGHNESS = 0.85;
	SPECULAR = 0.18;
	BACKLIGHT = c * step(0.5, kind) * 0.55;
}
