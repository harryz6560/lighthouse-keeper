shader_type spatial;
// Rock and terrain: stone on slopes, grass on top when `grass` is set, wet near the water.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float grass = 0.0;
uniform float dawn = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 tri(sampler2D t, vec3 p, vec3 b) { return texture(t, p.zy).rgb * b.x + texture(t, p.xz).rgb * b.y + texture(t, p.xy).rgb * b.z; }
void fragment() {
	vec3 b = pow(abs(normalize(wn)), vec3(4.0));
	b /= b.x + b.y + b.z;
	float n = tri(noise, wp * 0.13, b).r;
	float n2 = tri(noise, wp * 0.55, b).r;
	vec3 d = tri(nrm, wp * 0.35, b) - 0.5;
	vec3 d2 = tri(nrm, wp * 1.1, b) - 0.5;
	vec3 N = normalize(wn + vec3(d.x, d.z * 0.2, d.y) * 1.5 + vec3(d2.x, 0.0, d2.y) * 0.7);
	float strata = 0.5 + 0.5 * sin(wp.y * 5.0 + n * 9.0);
	vec3 stone = mix(vec3(0.13, 0.135, 0.145), vec3(0.36, 0.34, 0.32), n * 0.65 + n2 * 0.35) * (0.75 + 0.35 * strata);
	float top = smoothstep(0.62, 0.86, N.y + (n - 0.5) * 0.35);
	vec3 moss = mix(vec3(0.035, 0.055, 0.025), vec3(0.10, 0.12, 0.05), n2);
	vec3 turf = mix(vec3(0.030, 0.055, 0.024), vec3(0.12, 0.135, 0.055), n * 0.5 + n2 * 0.5);
	vec3 sand = vec3(0.24, 0.205, 0.155) * (0.7 + 0.5 * n2);
	vec3 c = mix(stone, moss, top * 0.5);
	c = mix(c, mix(sand, turf, smoothstep(0.7, 1.7, wp.y + (n - 0.5) * 1.6)), top * grass);
	float wet = 1.0 - smoothstep(0.25, 1.3, wp.y + (n - 0.5) * 0.9);
	c *= mix(1.0, 0.5, wet);
	ALBEDO = c;
	ROUGHNESS = mix(0.88, 0.28, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	AO = 0.55 + 0.45 * n;
}
