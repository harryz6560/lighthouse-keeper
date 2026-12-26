shader_type canvas_item;
uniform float rain = 0.0;
uniform float wtime = 0.0;
uniform float flash = 0.0;
uniform float vignette = 0.55;
uniform vec2 size = vec2(1600.0, 900.0);
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float layer(vec2 uv, float cols, float speed, float len, float slant, float seed) {
	uv.x += uv.y * slant;
	float cx = floor(uv.x * cols);
	float r = h1(cx + seed);
	float y = uv.y * 1.5 - wtime * speed * (0.8 + 0.5 * r) + r * 31.0;
	float cy = floor(y);
	float r2 = h1(cx * 3.7 + cy * 11.3 + seed);
	float fy = 1.0 - fract(y);
	float fx = abs(fract(uv.x * cols) - 0.2 - 0.6 * r2);
	return step(1.0 - rain * 0.6, r2) * smoothstep(0.10, 0.0, fx) * smoothstep(len, 0.0, fy) * smoothstep(0.0, 0.02, fy);
}
void fragment() {
	vec2 uv = UV * vec2(size.x / size.y, 1.0);
	float r = 0.0;
	if (rain > 0.01) {
		r += layer(uv, 95.0, 3.3, 0.16, 0.16, 1.0) * 0.20;
		r += layer(uv, 58.0, 4.3, 0.22, 0.18, 7.0) * 0.17;
		r += layer(uv, 30.0, 5.6, 0.30, 0.21, 13.0) * 0.11;
	}
	vec2 c = UV - 0.5;
	float v = smoothstep(0.32, 0.95, length(c) * 1.25) * vignette;
	float g = (h1(dot(floor(UV * size), vec2(1.0, 57.0)) * 0.001 + fract(wtime)) - 0.5) * 0.02;
	vec3 rc = vec3(0.68, 0.80, 0.95) * (1.0 + flash);
	float a = clamp(r + v + abs(g), 0.0, 1.0);
	COLOR = vec4(rc * r / max(a, 0.001) + vec3(step(0.0, g)) * abs(g) / max(a, 0.001), a);
}
