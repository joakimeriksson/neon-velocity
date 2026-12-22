// Hot air behind the engines: bends what is seen through it. A camera-facing card.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float strength = 0.5;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float mask = smoothstep(1.0, 0.2, length(c));
	vec2 w = vec2(texture(noise, UV * 0.9 + vec2(0.0, TIME * 1.9)).r, texture(noise, UV * 0.9 + vec2(0.37, TIME * 2.3)).r) - 0.5;
	ALBEDO = texture(screen, SCREEN_UV + w * 0.030 * strength * mask).rgb;
	ALPHA = mask * clamp(strength * 1.5, 0.0, 1.0);
}
