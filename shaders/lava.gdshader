shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Molten lava: dark cooled crust with thin glowing veins that slowly flow.
// Only the brightest veins exceed the glow threshold, so the bloom stays subtle.

uniform vec3 col_crust : source_color = vec3(0.05, 0.008, 0.0);
uniform vec3 col_glow : source_color = vec3(0.95, 0.32, 0.03);
uniform vec3 col_hot : source_color = vec3(1.0, 0.80, 0.30);
uniform float flow_speed = 0.06;
uniform float emission_boost = 0.85;
uniform float tiling = 14.0;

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
	vec2 uv = UV * tiling;
	float t = TIME * flow_speed;
	float n = vnoise(uv + vec2(t, t * 0.5));
	n += 0.5 * vnoise(uv * 2.1 - vec2(t * 1.4, t * 0.9));
	n /= 1.5;
	float vein = smoothstep(0.60, 0.78, n);
	float hot = smoothstep(0.80, 0.95, n);
	vec3 col = mix(col_crust, col_glow, vein);
	col = mix(col, col_hot, hot);
	ALBEDO = col;
	EMISSION = col * emission_boost;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
