shader_type spatial;
render_mode cull_disabled;
uniform float wtime = 0.0;
uniform float wind = 0.5;
varying vec3 vc;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = sin(wtime * 1.8 + o.x * 0.5 + o.z * 0.35) + 0.5 * sin(wtime * 4.1 + o.x * 1.7);
	VERTEX.x += s * wind * 0.05 * VERTEX.y * VERTEX.y * 0.3;
	vc = COLOR.rgb * (0.75 + 0.5 * fract(sin(o.x * 12.9 + o.z * 78.2) * 437.5));
}
void fragment() { ALBEDO = vc; ROUGHNESS = 0.95; SPECULAR = 0.2; }
