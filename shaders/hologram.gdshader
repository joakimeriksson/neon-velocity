// A projected ship: bright at its edges, drawn in scan lines that climb it, with a band that
// rolls through and the odd slip of the picture. With `beam`, the projector's cone of light.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.3, 0.9, 1.0);
uniform float strength = 1.0;
uniform bool beam = false;

varying vec3 world;

float hash(float x) {
	return fract(sin(x * 91.7) * 43758.5);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!beam) {
		float slip = step(0.93, hash(floor(TIME * 7.0))) * step(0.5, hash(floor(world.y * 1.5) + floor(TIME * 20.0)));
		VERTEX.x += slip * 0.18;
	}
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float fw = fwidth(world.y);
	if (beam) {
		float rays = 0.6 + 0.4 * sin(UV.x * 80.0 + TIME * 0.7) * sin(UV.x * 33.0 - TIME);
		ALBEDO = color * strength;
		ALPHA = pow(UV.y * 2.0, 1.5) * 0.16 * facing * rays;
	} else {
		float line = mix(0.5 + 0.5 * sin(world.y * 34.0 - TIME * 5.0), 0.5, smoothstep(0.05, 0.16, fw));
		float edge = pow(1.0 - facing, 1.6);
		float band = pow(1.0 - fract(world.y * 0.08 - TIME * 0.22), 12.0);
		float flicker = 0.92 + 0.08 * sin(TIME * 53.0);
		ALBEDO = mix(color, vec3(1.0), 0.25 * edge + 0.4 * band) * strength * 1.4;
		ALPHA = clamp((0.10 + 0.50 * edge + 0.30 * band) * (0.35 + 0.65 * line) * flicker, 0.0, 1.0);
	}
}
