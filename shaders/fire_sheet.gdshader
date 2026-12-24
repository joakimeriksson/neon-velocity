// Simulated fire and smoke on a camera-facing card, played from an 8x8 sheet (assets/fx, baked
// from a gas simulation by Dirtrace's tools/fx/bake_fire.py). The smoke sheet says how much
// light reaches each bit of smoke from the right, from above and from the left; the fire sheet
// is heat. The card is upright whatever its node does.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D smoke_sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D fire_sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 to_sun = vec3(0.4, 0.5, 0.3);   // world space, set by FireCard.set_sky
uniform vec3 sun_light = vec3(0.6, 0.65, 0.8);
uniform vec3 sky_light = vec3(0.25, 0.26, 0.34);
uniform vec3 soot : source_color = vec3(0.17, 0.172, 0.19);
uniform bool loops = false;

uniform float frame = 0.0;
uniform float mirror = 1.0;     // -1 turns the picture round
uniform float fade = 1.0;
uniform float heat = 1.0;
uniform float thick = 1.0;

varying float eye;      // how far off it is, in its own heights

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 foot = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 up = normalize(mix((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, vec3(0.0, 1.0, 0.0), 0.35));
	vec3 at = foot + vec3(1.0, 0.0, 0.0) * VERTEX.x * size.x + up * (VERTEX.y + 0.3) * size.y;
	eye = length(foot + up * size.y * 0.3) / size.y;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = at;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

vec2 cell(vec2 uv, float f) {
	return (vec2(mod(f, 8.0), floor(f / 8.0)) + clamp(uv, 0.006, 0.994)) / 8.0;
}

void fragment() {
	vec2 uv = vec2(mirror > 0.0 ? UV.x : 1.0 - UV.x, UV.y);
	float f = loops ? mod(frame, 64.0) : clamp(frame, 0.0, 63.0);
	float f0 = floor(f);
	float f1 = loops ? mod(f0 + 1.0, 64.0) : min(f0 + 1.0, 63.0);
	float k = f - f0;
	vec4 s = mix(texture(smoke_sheet, cell(uv, f0)), texture(smoke_sheet, cell(uv, f1)), k);
	float h = mix(texture(fire_sheet, cell(uv, f0)).r, texture(fire_sheet, cell(uv, f1)).r, k);

	vec3 sun = normalize((VIEW_MATRIX * vec4(to_sun, 0.0)).xyz);
	float right = mirror > 0.0 ? s.r : s.b;
	float left = mirror > 0.0 ? s.b : s.r;
	float lit = (sun.x > 0.0 ? right : left) * abs(sun.x) + s.g * max(sun.y, 0.0) + (right + left + s.g) * 0.3 * max(sun.z, 0.0);
	float a = 1.0 - pow(1.0 - clamp(s.a, 0.0, 0.995), thick);
	vec3 smoke = soot * (sun_light * lit * 1.25 + sky_light * (0.35 + 0.75 * s.g));

	// What a flame's heat looks like: dull red, orange, then yellow and white where it is thick.
	float t = h * heat;
	vec3 fire = vec3(1.5, 0.2, 0.015) * smoothstep(0.02, 0.4, t)
		+ vec3(1.5, 0.72, 0.07) * smoothstep(0.28, 0.75, t)
		+ vec3(1.6, 1.5, 0.75) * smoothstep(0.7, 1.15, t);
	smoke += vec3(0.5, 0.13, 0.02) * smoothstep(0.0, 0.25, t);

	float depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	float gap = VERTEX.z - behind.z / behind.w;
	// A card the camera flies into melts away instead of filling the screen.
	float show = fade * clamp(gap / 0.8, 0.0, 1.0) * smoothstep(0.42, 1.0, eye);
	ALBEDO = (smoke * a + fire) * show;
	ALPHA = a * show;
}
