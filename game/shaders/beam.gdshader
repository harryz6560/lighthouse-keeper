shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.6);
uniform float strength = 0.2;
uniform float wtime = 0.0;
uniform sampler2D noise : repeat_enable;
varying float along;
varying vec3 wp;
void vertex() { along = UV.y; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = clamp(along, 0.0, 1.0); // edge-on triangles can overshoot, and pow() of a negative is NaN
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = texture(noise, wp.xz * 0.035 + vec2(wtime * 0.02, wp.y * 0.05)).r;
	float a = pow(f, 1.8) * (0.4 + 1.0 * n) * mix(1.0, 0.24, pow(t, 0.45)) * smoothstep(1.0, 0.92, t) * smoothstep(0.0, 4.5, wp.y);
	ALBEDO = color * a * strength;
}
