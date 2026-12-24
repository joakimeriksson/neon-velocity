// Track barrier, built from 4 m modules: armour plate, louvred vents, pipework and team ticker
// boards, all sunk into a frame, with a segmented light tube clamped along the top and amber
// chevrons that march along the outside wall of a tight corner. UV.x is height (0 at the road,
// 1 at the top), UV.y runs along in wall heights. COLOR.r = how hard the corner ahead is
// (0..1), on the outside wall only.
shader_type spatial;
render_mode cull_disabled;

uniform float wall_height = 2.5;
uniform vec3 base_color : source_color = vec3(0.17, 0.175, 0.21);
uniform vec3 neon : source_color = vec3(0.1, 0.9, 1.0);
uniform vec3 warn : source_color = vec3(1.0, 0.62, 0.12);
uniform float glow = 1.0;
uniform float wet = 0.0;

varying float corner;

const float MODULE = 4.0;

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

float box(vec2 p, vec2 half_size) {   // signed distance to a rectangle
	vec2 d = abs(p) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Height of the surface in metres (0 = frame, negative = sunk in). `c` is the module's own
// coordinates, centred; `kind` its hash.
float relief(vec2 c, float kind) {
	float well = box(c, vec2(1.86, 0.74));
	float h = -0.07 * smoothstep(0.03, -0.03, well);
	if (kind < 0.42) {          // armour: two plates standing in the well
		float plate = min(box(c - vec2(-0.93, 0.0), vec2(0.86, 0.66)), box(c - vec2(0.93, 0.0), vec2(0.86, 0.66)));
		h += 0.055 * smoothstep(0.025, -0.025, plate);
	} else if (kind < 0.64) {   // louvres
		float slat = abs(fract(c.y / 0.2) - 0.5) * 2.0;
		h += mix(-0.05, 0.05, slat) * smoothstep(0.0, -0.05, well);
	} else if (kind < 0.8) {    // three pipes running through
		float q = (fract(c.y / 0.46 + 0.5) - 0.5) * 0.46;
		h += sqrt(max(0.028 - q * q, 0.0)) * 0.6 * smoothstep(0.0, -0.05, well);
	}
	return h;
}

void vertex() {
	corner = COLOR.r;
}

void fragment() {
	float h = UV.x;
	float along = UV.y * wall_height;   // metres
	float up = h * wall_height;
	float fw_a = fwidth(along);
	float fw_h = fwidth(h);
	float detail = 1.0 - smoothstep(0.05, 0.45, fw_a);   // relief dissolves with distance
	float far_detail = 1.0 - smoothstep(0.3, 1.6, fw_a);

	// The wall's own axes in view space, from how the metres run across the screen.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 mx = dFdx(vec2(along, up));
	vec2 my = dFdy(vec2(along, up));
	float det = mx.x * my.y - my.x * mx.y;
	vec3 t_along = normalize((px * my.y - py * mx.y) * sign(det) + vec3(1e-7));
	vec3 t_up = normalize((py * mx.x - px * my.x) * sign(det) + vec3(1e-7));

	// Look into the recesses: slide the picture by the depth found there.
	vec3 v = vec3(dot(VIEW, t_along), dot(VIEW, t_up), max(dot(VIEW, NORMAL), 0.22));
	vec2 m = vec2(along, up);
	float id = floor(m.x / MODULE);
	float kind = hash21(vec2(id, 7.0));
	vec2 centre = vec2((id + 0.5) * MODULE, 1.17);
	float depth = relief(m - centre, kind);
	m += v.xy / v.z * depth * detail;
	vec2 c = m - centre;
	float e = 0.012 + fw_a * 0.5;
	float r0 = relief(c, kind);
	vec2 slope = vec2(relief(c + vec2(e, 0.0), kind) - r0, relief(c + vec2(0.0, e), kind) - r0) / e;
	slope = clamp(slope, vec2(-1.6), vec2(1.6)) * detail;
	float sunk = clamp(-r0 / 0.07, 0.0, 1.0);

	float tone = hash21(vec2(id, 3.0));
	float grime = vnoise(m * vec2(0.9, 2.3)) * 0.6 + vnoise(m * vec2(5.0, 1.1)) * 0.4;
	vec3 albedo = base_color * mix(0.75, 1.3, tone * far_detail) * (0.7 + 0.6 * grime);
	float rough = 0.42 + 0.3 * grime;
	float metal = 0.45;
	vec3 emission = vec3(0.0);
	float in_well = step(box(c, vec2(1.86, 0.74)), 0.0);

	if (kind < 0.42) {
		// Paint: a team stripe low on some plates, bolts at the corners.
		vec3 stripe = mix(neon, vec3(0.8), 0.25) * 0.42;
		float band = step(abs(c.y + 0.36), 0.12) * step(0.5, tone) * in_well;
		albedo = mix(albedo, stripe, band * (0.55 + 0.45 * smoothstep(0.35, 0.6, grime)));
		vec2 b = abs(abs(c) - vec2(0.93, 0.0)) - vec2(0.74, 0.55);
		float bolt = smoothstep(0.05, 0.03, length(b)) * detail;
		albedo = mix(albedo, vec3(0.35), bolt);
		metal = mix(metal, 0.9, bolt);
	} else if (kind < 0.64) {
		// Something hot and lit works behind the louvres.
		float slot = smoothstep(0.55, 0.1, abs(fract(c.y / 0.2) - 0.5) * 2.0) * in_well;
		emission += neon * slot * (0.12 + 0.1 * sin(TIME * 3.0 + tone * 40.0)) * glow;
	} else if (kind < 0.8) {
		albedo = mix(albedo, mix(vec3(0.34, 0.2, 0.1), vec3(0.24, 0.26, 0.28), tone), in_well * 0.8);
		metal = mix(metal, 0.8, in_well);
		float cuff = step(abs(fract(c.x / 1.3) - 0.5), 0.045) * in_well * detail;
		albedo *= 1.0 - 0.6 * cuff;
	} else {
		// Ticker: columns of light scrolling the way the lap goes. Off where chevrons march.
		vec2 cell = vec2((m.x - TIME * 3.0) / 0.16, c.y / 0.16);
		float lamp = smoothstep(0.46, 0.3, length(fract(cell) - 0.5));
		vec2 word = vec2(floor(cell.x / 6.0), floor(TIME * 0.05));
		float on = step(0.42, hash21(floor(cell) + word * 3.0)) * step(0.28, hash21(word)) * step(abs(c.y), 0.48);
		vec3 tint = mix(neon, warn, step(0.6, hash21(vec2(id, 9.0))));
		float lit = mix(0.35, lamp, detail) * mix(0.4, on, far_detail);
		albedo = mix(albedo, vec3(0.012), in_well);
		emission += tint * lit * in_well * 0.95 * glow * (1.0 - corner);
		rough = mix(rough, 0.18, in_well);
	}
	// The frame between modules, and dirt gathering in what is sunk.
	albedo *= 1.0 - 0.55 * sunk * 0.6;
	float joint = smoothstep(0.03 + fw_a, 0.0, abs(abs(c.x) - 2.0)) * far_detail;
	albedo *= 1.0 - 0.7 * joint;

	// Kick plate: hazard paint scraped off by everyone who got it wrong.
	float kick = 1.0 - smoothstep(0.30, 0.30 + fw_h * wall_height, up);
	float hazard = smoothstep(-0.1, 0.1, sin((along + up) * 5.2)) * detail + 0.5 * (1.0 - detail);
	float scrape = smoothstep(0.42, 0.62, vnoise(vec2(along * 0.55, up * 11.0)));
	vec3 kick_col = mix(mix(vec3(0.03), warn * 0.34, hazard), vec3(0.3, 0.3, 0.32), scrape * 0.8);
	albedo = mix(albedo, kick_col * (0.6 + 0.5 * grime), kick);
	// Long scars at hull height.
	float scar = smoothstep(0.74, 0.8, vnoise(vec2(along * 0.16, up * 17.0))) * step(up, 1.5) * detail;
	albedo = mix(albedo, vec3(0.4, 0.4, 0.42), scar * 0.6);
	metal = mix(metal, 0.9, max(scar, kick * scrape));

	// Tube along the top: 2 m lamps held by dark clamps, hot in the middle, a pulse every 60 m.
	float tube = smoothstep(0.905 - fw_h, 0.905 + fw_h, h);
	float y = clamp((h - 0.905) / 0.095, 0.0, 1.0);
	float clamp_ = smoothstep(0.11 + fw_a, 0.11, abs(fract(along / 2.0) - 0.5) * 2.0) * far_detail;
	float core = exp(-pow((y - 0.5) / 0.23, 2.0));
	float pulse = pow(1.0 - fract(along / 60.0 - TIME * 1.4), 6.0);
	float tired = step(0.965, hash21(vec2(floor(along / 2.0 + 0.5), 1.0))) * step(0.5, fract(sin(floor(TIME * 13.0)) * 91.7)) * 0.7;
	vec3 light = neon * (0.45 + 0.75 * core) + vec3(0.35) * core;
	emission += light * tube * (1.0 - clamp_) * (0.85 + 1.8 * pulse) * (1.0 - tired) * glow;
	albedo = mix(albedo, vec3(0.05), tube);
	slope *= 1.0 - tube;
	// It lights the ledge below it, and the road's edge strips light the foot.
	float wash = exp(-(0.905 - h) * 5.0) * (1.0 - tube) * 0.5 + (1.0 - smoothstep(0.0, 0.45, h)) * 0.4;
	emission += neon * wash * (albedo * 2.2 + 0.03) * clamp(1.0 + slope.y * 0.7, 0.2, 2.2) * glow;

	// Corner warning: >>> marching the way the track turns, on lamps of its own.
	float body = smoothstep(0.16, 0.2, h) * (1.0 - smoothstep(0.78, 0.82, h));
	float arrow = fract((along - abs(h - 0.47) * wall_height * 1.1) / 2.4 - TIME * 2.2);
	float chevrons = step(arrow, 0.42) * body * corner;
	vec2 dot_ = fract(vec2(along, up) / 0.11) - 0.5;
	float led = mix(1.0, smoothstep(0.5, 0.28, length(dot_)) * 1.5, detail);
	emission += warn * chevrons * 2.0 * led * glow;
	albedo = mix(albedo, warn * 0.5, chevrons * 0.7);

	NORMAL = normalize(NORMAL - (t_along * slope.x + t_up * slope.y) * 0.8);
	ALBEDO = albedo;
	ROUGHNESS = clamp(mix(rough, rough * 0.45, wet), 0.08, 1.0);
	METALLIC = metal;
	EMISSION = emission;
}
