// Tower facade: procedural window grid with randomly lit, warm/cool, occasionally
// flickering windows, plus grime streaks. Some towers carry neon up their corners, a lit
// crown under the roof line, or a red aircraft beacon that blinks along the parapet.
// Per instance: COLOR = tint, INSTANCE_CUSTOM.x = seed, .y = fraction of windows lit,
// .z = base height.
shader_type spatial;
render_mode cull_back;

uniform float window_w = 2.8;
uniform float window_h = 3.4;
uniform float emission_strength = 1.6;
uniform sampler2D grime : filter_linear, repeat_enable;
uniform float ground_y = 0.0;
// Daylight circuits: a lighter concrete body and dark blue glass in the unlit windows.
uniform float body_brightness = 1.0;
uniform vec3 glass : source_color = vec3(0.015, 0.015, 0.02);
uniform float glass_roughness = 0.8;
// How much of the tower dressing (corner neon, crowns, beacons) shows: 1 at night, low by day.
uniform float dressing = 1.0;

varying vec3 wpos;
varying vec3 wnormal;
varying vec4 cdata;
varying vec3 tint;
varying vec3 lpos;
varying vec3 box_size;
varying vec3 lnormal;
varying flat vec3 axis_x;
varying flat vec3 axis_z;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	cdata = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	lpos = VERTEX;
	lnormal = NORMAL;
	axis_x = normalize(MODEL_MATRIX[0].xyz);
	axis_z = normalize(MODEL_MATRIX[2].xyz);
	box_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

vec3 sign_colour(float h) {
	vec3 c = mix(vec3(0.1, 0.9, 1.0), vec3(1.0, 0.25, 0.8), step(0.33, h));
	return mix(c, vec3(1.0, 0.6, 0.15), step(0.66, h));
}

void fragment() {
	vec3 n = abs(wnormal);
	vec3 albedo = tint * 0.3 * body_brightness;
	float window_glass = 0.0;
	vec3 emission = vec3(0.0);
	vec2 pc;
	if (n.y > 0.5) {
		pc = wpos.xz;
		albedo *= 0.6;
	} else {
		// The tower's own faces, not the world's: towers stand at any angle, and reading the
		// wrong axis lit whole walls of the turned ones as if they were all corner.
		bool x_face = abs(lnormal.x) > abs(lnormal.z);
		pc = vec2(x_face ? lpos.z * box_size.z : lpos.x * box_size.x, wpos.y);
		float side = x_face ? sign(lnormal.x) : sign(lnormal.z);
		vec2 cell = floor(pc / vec2(window_w, window_h));
		vec2 f = fract(pc / vec2(window_w, window_h));
		// Window edges soften with distance, and far towers settle into an even glow
		// instead of crawling.
		vec2 fw = fwidth(pc / vec2(window_w, window_h));
		float inside = smoothstep(0.18 - fw.x, 0.18 + fw.x, f.x) * (1.0 - smoothstep(0.82 - fw.x, 0.82 + fw.x, f.x))
				* smoothstep(0.22 - fw.y, 0.22 + fw.y, f.y) * (1.0 - smoothstep(0.78 - fw.y, 0.78 + fw.y, f.y));
		float far = smoothstep(0.35, 1.2, max(fw.x, fw.y));
		inside = mix(inside, 0.36, far);
		float seed = cdata.x * 97.0 + (x_face ? 13.0 : 29.0) * side;
		float r = hash(cell + seed);
		// Whole floors go dark now and then (empty offices, power cuts).
		float floor_dark = step(0.78, hash(vec2(cell.y, seed)));
		float lit = step(r, cdata.y) * (1.0 - floor_dark);
		float warmth = hash(cell * 1.7 + seed + 5.0);
		vec3 wc = mix(vec3(0.45, 0.8, 1.0), vec3(1.0, 0.7, 0.4), step(0.55, warmth));
		wc = mix(wc, vec3(0.6, 1.0, 0.7), step(0.93, warmth));
		float flick = 1.0;
		if (hash(cell + seed + 9.0) > 0.94) {
			flick = 0.4 + 0.6 * step(0.5, fract(TIME * (1.5 + r * 5.0)));
		}
		// Rooms: follow the eye through the glass to the back wall, a side wall, the ceiling or
		// the floor of a box behind each window. Far off it is just the window's colour.
		float room = 1.0 - smoothstep(0.05, 0.22, max(fw.x, fw.y));
		if (room > 0.0 && lit > 0.5) {
			vec3 ray = normalize(wpos - CAMERA_POSITION_WORLD);
			vec3 d = vec3(dot(ray, x_face ? axis_z : axis_x), ray.y, max(-dot(ray, wnormal), 0.02));
			vec3 size = vec3(window_w, window_h, 3.6);
			vec3 o = vec3(f * size.xy, 0.0);
			vec3 to = (mix(vec3(0.0), size, step(vec3(0.0), d)) - o) / (abs(d) + 1e-4) * sign(d + vec3(1e-6));
			float t = min(to.x, min(to.y, to.z));
			vec3 at = (o + d * t) / size;
			float shade;
			if (t == to.z) {
				// Back wall: a picture or a doorway, and whoever is still at work.
				shade = 0.62;
				float px = hash(cell + seed + 21.0);
				shade -= 0.34 * step(abs(at.x - 0.2 - px * 0.6), 0.10) * step(at.y, 0.62) * step(0.4, px);
				shade -= 0.42 * step(at.y, 0.30) * step(abs(at.x - px), 0.28);
			} else if (t == to.y) {
				shade = d.y > 0.0 ? 0.75 + 1.6 * step(abs(at.x - 0.5), 0.12) : 0.30;   // strip light, carpet
			} else {
				shade = 0.46;
			}
			shade *= mix(1.15, 0.65, at.z);
			// Some have the blinds half down.
			float blind = step(0.55, hash(cell + seed + 33.0)) * step(0.25 + 0.5 * hash(cell + seed + 35.0), f.y);
			shade = mix(shade, 0.42 + 0.18 * step(0.5, fract(f.y * 14.0)), blind);
			wc *= mix(1.0, shade * 1.35, room);
		}
		float glow = inside * mix(lit, cdata.y * 0.78, far) * flick * (0.5 + 0.5 * hash(cell + seed + 3.0));
		emission = wc * glow;
		// Dressing, in metres from the tower's own edges.
		float h1 = hash(vec2(cdata.x * 31.0, 4.0));
		float h2 = hash(vec2(cdata.x * 57.0, 9.0));
		float across = x_face ? lpos.z * box_size.z : lpos.x * box_size.x;
		float half_w = (x_face ? box_size.z : box_size.x) * 0.5;
		float to_corner = half_w - abs(across);
		float to_top = (0.5 - lpos.y) * box_size.y;
		float tall = smoothstep(60.0, 140.0, box_size.y);
		vec3 trim = sign_colour(h2);
		// Neon tubes up the corners of one tower in four.
		emission += trim * step(0.75, h1) * (1.0 - smoothstep(0.25, 0.5, to_corner)) * 2.2 * dressing;
		// A lit crown under the roof line of the tall ones.
		emission += trim * step(h1, 0.4) * tall * smoothstep(7.0, 6.5, to_top) * smoothstep(1.2, 1.7, to_top)
				* (0.6 + 0.4 * step(0.5, fract(across / 3.0))) * 1.4 * dressing;
		// Aircraft warning: the parapet of the tallest blinks red.
		float blink = step(0.55, fract(TIME * 0.7 + h2 * 3.0));
		emission += vec3(1.0, 0.08, 0.04) * tall * step(0.5, h2) * (1.0 - smoothstep(0.5, 0.8, to_top)) * blink * 3.0 * max(dressing, 0.5);
		albedo = mix(albedo, glass, inside * (1.0 - lit));
		window_glass = inside * (1.0 - lit);
	}
	// Grime: streaky dirt running down the facade, heavier near the ground.
	float g = texture(grime, pc * vec2(0.03, 0.006) + cdata.x).r;
	// INSTANCE_CUSTOM.z is the tower's base height (its own ground on landscape circuits).
	float low = clamp(1.0 - (wpos.y - cdata.z) / 40.0, 0.0, 1.0);
	albedo *= mix(0.45, 1.1, g) * (1.0 - 0.4 * low);
	// Sodium haze creeping up from street level.
	emission += vec3(0.5, 0.22, 0.06) * low * low * 0.25 * mix(0.6, 1.0, g);
	emission *= mix(0.7, 1.0, g);
	ALBEDO = albedo;
	EMISSION = emission * emission_strength;
	ROUGHNESS = mix(0.8, glass_roughness, window_glass);
	METALLIC = 0.05;
}
