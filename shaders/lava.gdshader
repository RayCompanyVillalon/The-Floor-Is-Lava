shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Surface for the rising hazard. Two looks share this shader via uniforms:
//   wave_mode = 0 : blocky molten cells (lava / acid)
//   wave_mode = 1 : blocky Minecraft-style water (blue, scrolling)
// Colours come from col_dark / col_red / col_orange / col_yellow.

uniform vec3 col_dark : source_color = vec3(0.28, 0.04, 0.0);
uniform vec3 col_red : source_color = vec3(0.72, 0.12, 0.02);
uniform vec3 col_orange : source_color = vec3(1.0, 0.42, 0.05);
uniform vec3 col_yellow : source_color = vec3(1.0, 0.82, 0.26);
uniform float cells = 150.0;
uniform float flow_speed = 0.02;
uniform float ember_rate : hint_range(0.0, 0.2) = 0.035;
uniform float emission_boost = 0.35;
uniform float wave_mode : hint_range(0.0, 1.0) = 0.0;
uniform float water_scale = 5.0;
uniform float water_speed = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	if (wave_mode > 0.5) {
		// Minecraft-style water: blocky blue pixels with scrolling diagonal streaks.
		vec2 px = floor(UV * water_scale * 20.0);
		float t = TIME * water_speed;
		float d1 = sin((px.x + px.y * 1.4) * 0.5 - t * 3.0);
		float d2 = sin((px.x * 1.2 - px.y) * 0.4 + t * 2.3);
		float h = (d1 + d2) * 0.5;
		float q = floor((h * 0.5 + 0.5) * 4.0) / 3.0;   // 0 / .33 / .67 / 1 (blocky levels)

		vec3 col = mix(col_dark, col_red, clamp(q * 1.7, 0.0, 1.0));
		col = mix(col, col_orange, clamp((q - 0.5) * 2.0, 0.0, 1.0));

		// a few bright foam pixels that shimmer as the sheet scrolls
		float sp = hash21(px + floor(t * 6.0));
		if (sp > 0.985) {
			col = col_yellow;
		}

		ALBEDO = col;
		EMISSION = col_yellow * step(0.985, sp) * 0.3;
		ROUGHNESS = 0.55;
		SPECULAR = 0.25;
		METALLIC = 0.0;
	} else {
		// Molten / acid: blocky cells with dark crust and glowing embers.
		vec2 flow = vec2(TIME * flow_speed, TIME * flow_speed * 0.4);
		vec2 uv = UV * cells + flow * cells;
		vec2 cell = floor(uv);
		float n = hash21(cell);
		float region = vnoise(uv * 0.06);
		float v = mix(n, region, 0.5);

		vec3 col = col_red;
		if (v < 0.30) {
			col = col_dark;
		} else if (v > 0.88) {
			col = col_yellow;
		} else if (v > 0.60) {
			col = col_orange;
		}

		float ember = step(1.0 - ember_rate, n);
		col = mix(col, col_yellow, ember);

		ALBEDO = col;
		EMISSION = col * emission_boost + col_yellow * ember * 1.8;
		ROUGHNESS = 0.9;
		METALLIC = 0.0;
	}
}
