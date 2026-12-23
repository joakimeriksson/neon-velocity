// Grandstand crowd, drawn procedurally on the steps. UV: u metres along the stand, v two units
// per step (riser 0..0.9, tread 0.9..2). One person per 0.62 m seat: shirt, head, a few empty
// seats, some cheering (bobbing) and the odd camera flash.
shader_type spatial;
render_mode cull_disabled;

uniform float own_light = 0.0;      // at night: enough of their own light to be seen by
uniform float sticks = 0.0;         // light sticks and phones held up, 0..1
uniform vec3 team : source_color = vec3(0.1, 0.9, 1.0);
uniform bool standing = false;      // people only, nothing behind them

uniform vec3 seat : source_color = vec3(0.24, 0.25, 0.3);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float row = floor(UV.y / 2.0);
	float v = mod(UV.y, 2.0);
	float cell_w = 0.62;
	float cell = floor(UV.x / cell_w);
	float cx = fract(UV.x / cell_w);
	float h = hash(vec2(cell, row));
	float present = step(0.12, h);
	float cheer = step(0.72, hash(vec2(cell * 1.3, row + 7.0)));
	float bob = cheer * 0.22 * max(0.0, sin(TIME * 7.0 + h * 40.0));
	float body = step(0.16, cx) * step(cx, 0.84) * step(0.25 + bob, v) * step(v, 1.45 + bob);
	vec2 hp = vec2((cx - 0.5) * 2.4, (v - (1.68 + bob)) * 3.2);
	float head = step(length(hp), 0.65);
	if (standing) {
		// Shoulders, a waist, two legs: a person, not a block.
		float x = abs(cx - 0.5);
		float y = v - bob * 0.5;
		float torso = step(x, mix(0.20, 0.30, smoothstep(0.85, 1.35, y))) * step(0.85, y) * step(y + pow(x * 3.2, 4.0) * 0.2, 1.52);
		float legs = step(abs(x - 0.11), 0.085) * step(y, 0.88);
		// Arms up while cheering.
		float arms = cheer * step(abs(x - 0.33 - 0.05 * sin(TIME * 7.0 + h * 40.0)), 0.05) * step(1.3, y) * step(y, 1.86);
		body = max(max(torso, legs), arms);
		head = step(length(vec2((cx - 0.5) * 2.4, (y - 1.68) * 2.6)), 0.34);
	}
	vec3 shirt = 0.5 + 0.5 * cos(6.2832 * (h * 3.7 + vec3(0.0, 0.33, 0.67)));
	vec3 skin = mix(vec3(0.95, 0.78, 0.62), vec3(0.38, 0.24, 0.16), hash(vec2(cell, row + 3.0)));
	shirt = mix(vec3(dot(shirt, vec3(0.33))), shirt, 0.6) * (standing && v < 0.88 ? 0.35 : 1.0);
	vec3 c = seat;
	c = mix(c, shirt * 0.85, body * present);
	c = mix(c, skin, head * present * (1.0 - body * 0.0));
	float flash = step(0.9985, hash(vec2(cell, row + floor(TIME * 4.0)))) * present * (standing ? head : 1.0);
	// A light stick swayed over the head, in the circuit's colour or the crowd's own.
	float has = step(1.0 - 0.34 * sticks, hash(vec2(cell + 5.0, row + 11.0))) * present;
	float sway = sin(TIME * 3.4 + cell * 0.35 + row) * 0.22;
	float stick = step(abs(cx - 0.5 - sway * (v - 1.0)), 0.09) * step(1.15, v) * step(v, 1.98) * has;
	vec3 stick_col = mix(team, 0.5 + 0.5 * cos(6.2832 * (h * 5.1 + vec3(0.0, 0.33, 0.67))), step(0.6, hash(vec2(cell, row + 23.0))));
	if (standing && max(max(body, head) * present, stick) < 0.5) {
		discard;
	}
	ALBEDO = mix(c, stick_col, stick);
	ROUGHNESS = 0.9;
	EMISSION = vec3(1.0) * flash * 3.0 + c * own_light + stick_col * stick * 2.2;
}
