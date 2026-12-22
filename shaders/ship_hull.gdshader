// Racer bodywork. The mesh brings UV.x = plate rim, UV.y = baked occlusion, UV2.x = a tone per
// plate (tools/blender/shipkit.py); this adds paint chipped to bare metal along the rims,
// dirt in the seams, streaks swept back by the wind, rain, and scorching as energy runs out.
shader_type spatial;

uniform vec3 paint : source_color = vec3(0.8, 0.78, 0.72);
uniform float metal = 0.1;
uniform float rough = 0.38;
uniform float wear = 1.0;      // how much of the finish can chip (0 for bare metal)
uniform float wet = 0.0;       // 1 = racing in the rain
uniform vec3 rim_light : source_color = vec3(0.35, 0.75, 1.0);
uniform float rim_strength = 0.25;
instance uniform float damage = 0.0;   // 0..1

varying vec3 opos;
varying vec3 onormal;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	onormal = NORMAL;
}

void fragment() {
	vec3 p = opos + 20.0;
	float rim = UV.x;
	float ao = clamp(UV.y, 0.0, 1.0);
	float big = noise3(p * 5.0);
	float fine = noise3(p * 34.0);
	// Air drags the dirt aft: noise stretched along the hull.
	float streak = noise3(p * vec3(26.0, 26.0, 2.2));

	vec3 col = paint * mix(0.86, 1.08, UV2.x) * mix(0.9, 1.06, big);
	float r = rough + (fine - 0.5) * 0.14 + (streak - 0.5) * 0.12;
	float m = metal;

	float chip = smoothstep(0.62, 0.72, rim * 0.62 + fine * 0.42 + (big - 0.5) * 0.35 + damage * 0.22) * wear;
	chip = max(chip, smoothstep(0.80, 0.83, noise3(p * 21.0) * 0.72 + big * 0.3 + damage * 0.2) * wear * 0.9);
	col = mix(col, vec3(0.36, 0.37, 0.39), chip);
	m = mix(m, 0.85, chip);
	r = mix(r, 0.36, chip);

	float grime = (1.0 - ao) * 0.75 + smoothstep(0.55, 0.9, streak) * 0.3;
	col *= 1.0 - 0.62 * clamp(grime, 0.0, 1.0);
	r = mix(r, 0.75, clamp(grime, 0.0, 1.0) * 0.5);

	// Scorching spreads from noise islands; the deepest of it still glows.
	float soot = noise3(p * 2.3) * 0.65 + big * 0.35;
	float burn = smoothstep(0.86 - damage * 0.42, 1.0 - damage * 0.36, soot + (streak - 0.5) * 0.25) * step(0.02, damage);
	col = mix(col, vec3(0.015), burn * 0.88);
	r = mix(r, 0.9, burn);
	// Embers creep along the edge of the burnt patches, not all over them.
	float ember = burn * (1.0 - burn) * 4.0 * smoothstep(0.45, 0.75, fine) * smoothstep(0.45, 0.9, damage);

	// Rain: a clear film on upward faces, beads that scatter highlights.
	float up = clamp(onormal.y * 0.7 + 0.3, 0.0, 1.0) * wet;
	float bead = noise3(p * 95.0 + vec3(0.0, 0.0, -TIME * 9.0));
	vec3 n = NORMAL;
	n += (vec3(bead, noise3(p * 95.0 + 7.0), bead) - 0.5) * 0.16 * up;
	NORMAL = normalize(n);
	r = mix(r, 0.12, up * 0.6 * (1.0 - burn));

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	METALLIC = m;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = rim_light * fres * rim_strength * ao + vec3(1.0, 0.25, 0.04) * ember * (0.5 + sin(TIME * 9.0) * 0.15);
}
