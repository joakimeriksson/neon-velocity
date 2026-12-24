// Inside of a tunnel: ribs, lining panels, cable trays, lamps down the roof, and rings of light
// that run ahead of the ships. UV.x = metres round the section, UV.y = metres along.
shader_type spatial;
render_mode cull_disabled;

uniform float around = 24.0;    // the whole section, metres
uniform float side_wall = 1.7;  // height of the upright part above the barrier
uniform vec3 neon : source_color = vec3(0.1, 0.9, 1.0);
uniform vec3 lining : source_color = vec3(0.2, 0.205, 0.235);
uniform vec3 lamp_light : source_color = vec3(1.0, 0.86, 0.66);
uniform float glow = 1.0;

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

float ridge(float d, float half_width, float soft) {
	return smoothstep(half_width + soft, half_width - soft, abs(d));
}

void fragment() {
	float along = UV.y;
	float s = min(UV.x, around - UV.x);          // from either barrier up
	float mid = UV.x - around * 0.5;             // across the roof
	float fw = max(fwidth(along), 0.001);
	float fs = max(fwidth(UV.x), 0.001);
	float detail = 1.0 - smoothstep(0.08, 0.7, fw);
	float far_detail = 1.0 - smoothstep(0.6, 3.5, fw);

	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 mx = dFdx(UV);
	vec2 my = dFdy(UV);
	float det = mx.x * my.y - my.x * mx.y;
	vec3 t_round = normalize((px * my.y - py * mx.y) * sign(det) + vec3(1e-7));
	vec3 t_along = normalize((py * mx.x - px * my.x) * sign(det) + vec3(1e-7));

	// Ribs every 4 m, a heavy one every 16.
	float d4 = (fract(along / 4.0 + 0.5) - 0.5) * 4.0;
	float d16 = (fract(along / 16.0 + 0.5) - 0.5) * 16.0;
	float heavy = ridge(d16, 0.55, 0.04 + fw);
	float rib = max(ridge(d4, 0.17, 0.03 + fw), heavy) * far_detail;
	float rib_slope = (ridge(d4 + 0.03, 0.17, 0.05) - ridge(d4 - 0.03, 0.17, 0.05)) * detail;

	vec2 panel = vec2(floor(UV.x / 1.55), floor(along / 4.0 + 0.5));
	float tone = hash21(panel);
	float seam = ridge((fract(UV.x / 1.55) - 0.5) * 1.55 - 0.775, 0.02, 0.01 + fs)
			+ ridge((fract(UV.x / 1.55) - 0.5) * 1.55 + 0.775, 0.02, 0.01 + fs);
	float grime = vnoise(UV * vec2(1.3, 0.35)) * 0.6 + vnoise(UV * vec2(0.4, 2.6)) * 0.4;
	vec3 albedo = lining * mix(0.7, 1.25, tone * far_detail) * (0.55 + 0.75 * grime);
	albedo *= 1.0 - 0.6 * clamp(seam, 0.0, 1.0) * detail;
	// Water has run down from the joints for years.
	albedo *= 1.0 - 0.35 * smoothstep(0.55, 0.8, vnoise(vec2(along * 3.0, s * 0.3)));
	albedo = mix(albedo, lining * 0.75, rib);
	// Rows of perforated sound panels on some of the slope.
	float holes = smoothstep(0.32, 0.2, length(fract(UV / 0.16) - 0.5)) * step(0.62, tone) * step(side_wall + 0.2, s) * (1.0 - rib) * detail;
	albedo *= 1.0 - 0.75 * holes;

	// Cable trays: a bundle either side, just over the shoulder.
	float tray = s - (side_wall + 0.75);
	float bundle = ridge(tray, 0.2, 0.02 + fs);
	float strand = 0.5 + 0.5 * sin(tray * 95.0 + sin(along * 0.8) * 0.8);
	albedo = mix(albedo, mix(vec3(0.02), vec3(0.09, 0.07, 0.06), strand), bundle * (1.0 - rib * 0.6));

	// Lamps: a pair of fittings down the roof every 8 m, and the light they throw on it.
	float d8 = (fract(along / 8.0) - 0.5) * 8.0;
	float off = abs(mid) - 2.3;
	float lamp = ridge(d8, 1.1, 0.04 + fw) * ridge(off, 0.16, 0.02 + fs);
	float dud = step(0.9, hash21(vec2(floor(along / 8.0), sign(mid)))) * step(0.35, fract(sin(floor(TIME * 11.0)) * 57.3));
	float pool = exp(-off * off * 0.55) * exp(-d8 * d8 * 0.16);
	vec3 emission = lamp_light * (lamp * 3.2 + pool * albedo * 1.7) * (1.0 - 0.85 * dud);

	// The ring on each heavy rib lights up as a wave passes, faster than any ship.
	float ring_id = floor(along / 16.0 + 0.5);
	float wave = pow(1.0 - fract(ring_id / 7.0 - TIME * 1.6), 3.0);
	float tube = ridge(d16, 0.09, 0.02 + fw);
	emission += neon * tube * (0.7 + 3.0 * wave) * glow;
	emission += neon * exp(-abs(d16) * 1.1) * (albedo * 1.6 + 0.01) * (0.4 + 2.2 * wave) * glow;
	// Exit signs low on the wall.
	float sign_ = ridge((fract(along / 32.0) - 0.5) * 32.0, 0.42, 0.02 + fw) * ridge(s - 0.95, 0.2, 0.02 + fs);
	emission += vec3(0.1, 1.0, 0.45) * sign_ * 0.9;

	NORMAL = normalize(NORMAL + t_along * rib_slope * 0.9 + t_round * bundle * cos(tray * 95.0) * 0.25 * detail);
	ALBEDO = albedo;
	ROUGHNESS = clamp(0.35 + 0.4 * grime, 0.1, 1.0);
	METALLIC = mix(0.25, 0.7, rib);
	EMISSION = emission;
}
