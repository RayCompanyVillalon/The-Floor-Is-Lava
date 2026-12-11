shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Surface for the rising hazard. Three looks share this shader via uniforms:
//   wave_mode = 0 : blocky molten cells (lava / acid)
//   wave_mode = 1 : rolling blue waves with foam (water)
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
	vec3 col;
	vec3 emis;
	float rough;

	if (wave_mode > 0.5) {
		// Rolling beach waves: drifting crests with foam lines.
		float t = TIME * 0.45;
		float band = sin(UV.y * 26.0 - t * 3.2 + sin(UV.x * 7.0 + t * 0.8) * 0.7);
		float crest = smoothstep(0.35, 0.95, band);
		float foam = smoothstep(0.80, 1.0, band);
		col = mix(col_dark, col_red, crest);
		col = mix(col, col_orange, smoothstep(0.70, 0.98, band));
		col = mix(col, col_yellow, foam);
		emis = col * emission_boost + col_yellow * foam * 0.6;
		rough = 0.18;
	} else {
		// Molten / acid: blocky cells with dark crust and glowing embers.
		vec2 flow = vec2(TIME * flow_speed, TIME * flow_speed * 0.4);
		vec2 uv = UV * cells + flow * cells;
		vec2 cell = floor(uv);
		float n = hash21(cell);
		float region = vnoise(uv * 0.06);
		float v = mix(n, region, 0.5);

		col = col_red;
		if (v < 0.30) {
			col = col_dark;
		} else if (v > 0.88) {
			col = col_yellow;
		} else if (v > 0.60) {
			col = col_orange;
		}

		float ember = step(1.0 - ember_rate, n);
		col = mix(col, col_yellow, ember);
		emis = col * emission_boost + col_yellow * ember * 1.8;
		rough = 0.9;
	}

	ALBEDO = col;
	EMISSION = emis;
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
