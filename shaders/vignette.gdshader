shader_type canvas_item;

// Full-screen post-process: optional black-and-white, optional cinematic vignette.
// Samples the rendered 3D view (drawn below this CanvasLayer).

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float grayscale : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.5;
uniform float vignette_softness : hint_range(0.0, 1.0) = 0.55;
uniform vec3 tint : source_color = vec3(0.0, 0.0, 0.03);

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;

	// black & white
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), grayscale);

	// vignette
	float d = distance(SCREEN_UV, vec2(0.5)) * 1.41421356;
	float edge = smoothstep(vignette_softness, 1.0, d);
	col = mix(col, tint, edge * vignette_strength);

	COLOR = vec4(col, 1.0);
}
