// Trackside steelwork: painted metal with grime and streaks in world space, and the neon of the
// barrier catching its edges, so it reads against a night sky.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 paint : source_color = vec3(0.24, 0.26, 0.32);
uniform vec3 neon : source_color = vec3(0.1, 0.9, 1.0);
uniform float spill = 0.5;

varying vec3 world;
varying vec3 wnormal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = abs(wnormal.y) > 0.7 ? world.xz : vec2(world.x + world.z, world.y);
	float grime = noise(p * 0.7) * 0.6 + noise(p * vec2(3.1, 0.6)) * 0.4;   // runs downwards
	vec3 c = paint * COLOR.rgb * mix(0.62, 1.12, grime);
	float rust = smoothstep(0.66, 0.82, noise(p * 1.9 + 7.0)) * 0.22;
	c = mix(c, vec3(0.20, 0.09, 0.04), rust);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = c;
	METALLIC = 0.35;
	ROUGHNESS = mix(0.42, 0.8, grime);
	EMISSION = (neon * rim * 0.45 + c * 0.22) * spill;
}
