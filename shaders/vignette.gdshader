shader_type canvas_item;

// Subtle cinematic vignette + very light film-grain, drawn over the 3D view
// (on a CanvasLayer below the UI). Purely a post-process tint; no screen texture.

uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float softness : hint_range(0.0, 1.0) = 0.55;
uniform vec3 tint : source_color = vec3(0.0, 0.0, 0.03);
uniform float grain : hint_range(0.0, 0.2) = 0.03;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float d = distance(SCREEN_UV, vec2(0.5)) * 1.41421356;
	float edge = smoothstep(softness, 1.0, d);
	float g = (hash(SCREEN_UV * 800.0 + fract(TIME)) - 0.5) * grain;
	COLOR = vec4(tint + g, edge * strength);
}
