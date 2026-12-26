shader_type spatial;
render_mode blend_add, cull_back, unshaded, shadows_disabled;
uniform float vis = 0.1;
uniform float wtime = 0.0;
uniform sampler2D noise : repeat_enable;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.4);
	float n = texture(noise, lp.xy * 0.2 + vec2(wtime * 0.05, -wtime * 0.08)).r;
	ALBEDO = vec3(0.35, 0.75, 0.95) * (0.25 + f * 1.3) * (0.45 + n) * vis;
}
