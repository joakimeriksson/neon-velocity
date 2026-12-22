// Afterburner plume, on a cone. Drawn as if it were a volume: bright where the eye looks
// through the most gas (faces turned to the camera), gone at the silhouette, so there is no
// hard cone edge. White-hot at the nozzle, then the plume colour, then embers. Shock diamonds
// stand in the core and tighten on a boost. `intensity` follows throttle, `boost` flares it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float boost : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec3 hot_color : source_color = vec3(0.70, 0.90, 1.0);
uniform vec3 mid_color : source_color = vec3(0.16, 0.42, 1.0);
uniform vec3 tail_color : source_color = vec3(0.55, 0.16, 0.95);

varying float along;

void vertex() {
	// Cylinder mesh: nozzle at the bottom (v = 1), tail at the top (v = 0).
	along = 1.0 - UV.y;
	float swell = sin(along * 34.0 - TIME * 3.0) * 0.06 * (1.0 - along);
	// Gathers to the nozzle, so the plume leaves from inside the petals.
	VERTEX.xz *= mix(0.68, 1.0, smoothstep(0.0, 0.16, along));
	VERTEX.xz *= 1.0 + swell + 0.05 * sin(TIME * 47.0 + along * 9.0) * along;
}

void fragment() {
	float n = texture(noise, vec2(UV.x + TIME * 0.1, along * 0.30 - TIME * 1.5)).r;
	float n2 = texture(noise, vec2(UV.x - TIME * 0.07, along * 0.7 - TIME * 2.6)).r;
	float turb = n * 0.6 + n2 * 0.4;

	// How square a face can get to the eye depends on how far off its axis the plume is seen;
	// from the chase camera, nearly end-on, that is not much. Measure against the best there is.
	vec3 axis = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float best = max(length(cross(axis, VIEW)), 0.12);
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)) / best, 0.0, 1.0);
	float volume = pow(facing, 1.6);
	float core = pow(facing, 6.0) * (1.0 - smoothstep(0.15, 0.75 + 0.2 * boost, along));

	vec3 col = mix(hot_color * 2.2, mid_color * 2.2, smoothstep(0.0, 0.22 + 0.2 * boost, along));
	col = mix(col, tail_color * 1.3, smoothstep(0.4, 1.0, along));
	col += hot_color * core * 2.6;
	float diamonds = pow(0.5 + 0.5 * sin(along * 34.0 - TIME * 3.0), 5.0);
	col += hot_color * 3.0 * diamonds * core * (0.7 + boost);

	// The tail breaks up into tongues.
	float torn = smoothstep(along - 0.25, along + 0.35, turb + 0.25);
	float body = pow(1.0 - along, 1.25) * torn;
	// The first hand's breadth is clear, so the nozzle shows through.
	body *= mix(0.06, 1.0, smoothstep(0.0, 0.12, along));
	float alpha = body * volume * (0.8 + 0.5 * turb) * intensity;

	// Blending multiplies by alpha, so the colour goes in whole.
	ALBEDO = col * 1.5;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
