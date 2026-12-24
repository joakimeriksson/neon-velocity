// Track surface: composite panels with seams, a dashed centre line, edge lines and forward
// chevrons in the circuit's neon, and standing water on the wet circuits (smooth patches that
// carry the reflections). UV.x runs across the road 0..1, UV.y along it in track widths.
shader_type spatial;
render_mode cull_disabled;

uniform float width = 18.0;
uniform vec3 base_color : source_color = vec3(0.13, 0.13, 0.16);
uniform vec3 neon : source_color = vec3(0.1, 0.9, 1.0);
uniform float roughness_base = 0.35;
uniform float metallic_base = 0.4;
uniform float line_glow = 1.0;   // how much the painted lines emit (night) rather than just show (day)
uniform float wet = 1.0;         // 0 = dry, 1 = rain-soaked
uniform float wall_height = 2.5;
uniform vec3 city_a : source_color = vec3(1.0, 0.2, 0.75);   // what the city adds to the reflections
uniform vec3 city_b : source_color = vec3(1.0, 0.55, 0.18);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 on a line every `period`, `half` wide either side, antialiased by the pixel footprint `fw`.
float grid_line(float x, float period, float half, float fw) {
	float d = abs(fract(x / period + 0.5) - 0.5) * period;
	return 1.0 - smoothstep(half - fw, half + fw, d);
}

float band(float x, float centre, float half, float fw) {
	return 1.0 - smoothstep(half - fw, half + fw, abs(x - centre));
}

// Rings spreading from raindrops: returns a slope across and along the road.
vec2 ripples(vec2 p) {
	vec2 slope = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (1.6 + float(k) * 0.9) + float(k) * 17.3;
		vec2 id = floor(q);
		float phase = hash21(id + 3.1);
		float t = fract(TIME * (1.1 + phase * 0.6) + phase);
		vec2 c = fract(q) - 0.5 - (vec2(hash21(id), hash21(id + 9.7)) - 0.5) * 0.4;
		float d = length(c);
		float ring = sin((d - t * 0.42) * 48.0) * smoothstep(0.07, 0.0, abs(d - t * 0.42)) * (1.0 - t);
		slope += c / max(d, 0.02) * ring;
	}
	return slope;
}

void fragment() {
	vec2 m = vec2((UV.x - 0.5) * width, UV.y * width);   // metres: across, along
	vec2 fw = fwidth(m);
	float footprint = max(fw.x, fw.y);
	// Fine detail dissolves with distance instead of shimmering.
	float detail = 1.0 - smoothstep(0.12, 0.7, footprint);

	// Panels: 8 m long, staggered between the three lanes.
	float lane = floor((m.x / width + 0.5) * 3.0);
	float seams = grid_line(m.y + lane * 2.7, 8.0, 0.035, fw.y);
	seams = max(seams, grid_line(m.x + width * 0.5, width / 3.0, 0.035, fw.x));
	float mottle = vnoise(m * 0.33) * 0.6 + vnoise(m * 1.7) * 0.4;
	float grain = hash21(floor(m * 14.0));

	vec3 albedo = base_color * (0.78 + 0.4 * mottle) * (1.0 + (grain - 0.5) * 0.16 * detail);
	albedo *= 1.0 - 0.5 * seams * detail;
	// Every slab has weathered its own way, some have been replaced, and the racing line is
	// burnished by the hover fields: smears dragged along the road.
	vec2 slab = vec2(lane, floor((m.y + lane * 2.7) / 8.0 + 0.5));
	float tone = hash21(slab + 0.5);
	float mid_detail = 1.0 - smoothstep(0.5, 2.5, footprint);
	albedo *= mix(1.0, 0.72 + 0.5 * tone + 0.45 * step(0.93, tone), mid_detail);
	float smear = vnoise(vec2(m.x * 2.6, m.y * 0.045)) * 0.6 + vnoise(vec2(m.x * 7.0, m.y * 0.11)) * 0.4;
	float line_wear = exp(-pow(m.x / (width * 0.27), 2.0)) * smoothstep(0.35, 0.75, smear);
	albedo *= 1.0 - 0.45 * line_wear;
	// Expansion joints every 32 m: a steel comb across the whole road.
	float jy = (fract(m.y / 32.0) - 0.5) * 32.0;
	float comb = band(jy + 0.09 * sign(fract(m.x / 0.36) - 0.5), 0.0, 0.13, fw.y) * mid_detail;
	albedo = mix(albedo, vec3(0.3, 0.31, 0.33), comb * 0.8);
	// Drains along both sides, a grating over the dark.
	float side_m = width * 0.5 - abs(m.x);
	float drain = band(side_m, 1.5, 0.15, fw.x) * mid_detail;
	albedo = mix(albedo, vec3(0.012), drain * mix(0.7, step(0.4, fract(m.y / 0.16)), detail));

	// Paint.
	float half_w = width * 0.5;
	float centre = band(m.x, 0.0, 0.07, fw.x) * step(fract(m.y / 12.0), 0.5);
	float edges = band(abs(m.x), half_w - 1.9, 0.05, fw.x);
	// A chevron every 48 m, pointing the way the lap runs.
	float cy = (fract(m.y / 48.0) - 0.5) * 48.0;
	float chev = band(cy + abs(m.x) * 0.9, 0.0, 0.1, fw.y + fw.x) * (1.0 - smoothstep(1.7, 1.9, abs(m.x)));
	chev = max(chev, band(cy + 1.3 + abs(m.x) * 0.9, 0.0, 0.1, fw.y + fw.x) * (1.0 - smoothstep(1.7, 1.9, abs(m.x))));
	// Marker lights set into the road by the drains; a wave runs along them with the lap.
	float stud = band(side_m, 2.25, 0.07, fw.x) * band((fract(m.y / 6.0) - 0.5) * 6.0, 0.0, 0.16, fw.y);
	float run = pow(1.0 - fract(m.y / 90.0 - TIME * 1.3), 5.0);
	float paint = clamp(centre * 0.8 + edges * 0.5 + chev * 0.45, 0.0, 1.0);
	// Paint wears: it thins where the mottle is dark.
	paint *= 0.55 + 0.45 * smoothstep(0.25, 0.6, mottle);
	paint *= mix(0.35, 1.0, detail);

	vec3 paint_color = mix(vec3(0.9), neon, 0.55);
	albedo = mix(albedo, paint_color * 0.75, paint * 0.8);

	// Standing water gathers in the low-frequency hollows.
	float puddle = smoothstep(0.52, 0.72, vnoise(m * 0.07 + 11.0) * 0.7 + vnoise(m * 0.21) * 0.3) * wet;

	// A film of water everywhere in the rain, deep in the puddles.
	float film = wet * (0.45 + 0.55 * puddle);
	vec3 n = NORMAL;
	vec3 mirror = vec3(0.0);
	if (wet > 0.01 && FRONT_FACING) {
		// The road's own axes in view space, from how the metres run across the screen.
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 mx = dFdx(m);
		vec2 my = dFdy(m);
		float det = mx.x * my.y - my.x * mx.y;
		vec3 across = normalize((px * my.y - py * mx.y) * sign(det) + vec3(1e-7));
		vec3 ahead = normalize((py * mx.x - px * my.x) * sign(det) + vec3(1e-7));
		float near = 1.0 - smoothstep(0.02, 0.22, footprint);
		vec2 slope = ripples(m) * 0.09 * near;
		slope += (vec2(vnoise(m * 2.3), vnoise(m * 2.3 + 31.0)) - 0.5) * 0.05 * (1.0 - puddle * 0.7);
		n = normalize(NORMAL + (across * slope.x + ahead * slope.y) * wet);
		// Screen-space reflections only know what is on the screen, and the web has none, so
		// the barriers' light tubes are traced by hand: follow the reflected ray to the wall it
		// meets and see how high it lands.
		vec3 r = reflect(-VIEW, n);
		float rx = dot(r, across);
		float ru = max(dot(r, NORMAL), 0.0);
		// Straight down the road the ray never meets a wall: keep the distance finite, or one bad
		// pixel blooms into a white disc.
		float to_side = rx < 0.0 ? -1.0 : 1.0;
		float t = clamp((half_w * to_side - m.x) / (to_side * max(abs(rx), 0.002)), 0.0, 600.0);
		float hit = t * ru;
		float at = m.y + t * dot(r, ahead);
		// The rougher and farther, the more the light smears.
		float blur = 0.10 + t * mix(0.055, 0.012, puddle);
		float off = (hit - wall_height * 0.95) / (0.16 + blur);
		float low = hit / (0.22 + blur);
		float tube = exp(-off * off) * (0.16 / (0.16 + blur) * 1.6 + 0.25);
		float foot = exp(-low * low) * 0.3;
		mirror = neon * (tube + foot) * 1.5;
		// Over the wall stands the city: tall smears of sign light.
		float col_id = floor(at / 9.0);
		float lit = step(0.52, hash21(vec2(col_id, to_side * 5.0)));
		vec3 sign_light = mix(city_a, city_b, step(0.5, hash21(vec2(col_id, 2.0))));
		float over = smoothstep(wall_height, wall_height * 1.8, hit) * exp(-hit * 0.045);
		mirror += sign_light * lit * over * 0.35 * smoothstep(0.0, 0.25, fract(at / 9.0)) * smoothstep(1.0, 0.75, fract(at / 9.0));
		float grazing = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
		mirror = clamp(mirror * (0.05 + 0.95 * grazing) * film * exp(-t * 0.012), vec3(0.0), vec3(8.0));
	}
	NORMAL = n;
	ALBEDO = albedo * (1.0 - 0.45 * film);
	ROUGHNESS = clamp(mix(roughness_base + (mottle - 0.5) * 0.18 - line_wear * 0.12 + (tone - 0.5) * 0.12 * mid_detail, 0.05, max(puddle * 0.9 * step(0.01, wet), wet * 0.45)), 0.03, 1.0);
	SPECULAR = mix(0.5, 0.35, wet);
	METALLIC = clamp(metallic_base + puddle * 0.25 + comb * 0.4, 0.0, 1.0);
	EMISSION = neon * paint * line_glow * 0.4 + mirror * line_glow + mix(neon, vec3(1.0), 0.35) * stud * (0.9 + 3.0 * run) * (0.4 + 0.6 * line_glow);
}
