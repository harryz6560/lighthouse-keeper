shader_type spatial;
// Sum-of-sines swell. Must match World.wave_height().
uniform float swell = 1.0;
uniform float wtime = 0.0;
uniform float rain = 0.0;
uniform vec3 aim = vec3(0.0, 0.0, 0.0);
uniform float pool_r = 5.0;
uniform float pool_on = 1.0;
uniform vec3 pool_color : source_color = vec3(1.0, 0.86, 0.6);
uniform vec3 buoy = vec3(0.0, 0.0, 0.0); // x, z, radius
uniform float flash = 0.0;
uniform float dawn = 0.0;
uniform vec4 spots[32]; // x, z, r, kind: 0 rock, 1 reef, 2 bar, 3 whirlpool
uniform int spot_count = 0;
uniform sampler2D nrm_a : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wake_map : repeat_disable, filter_linear;
uniform sampler2D shore_map : repeat_disable, filter_linear;
varying vec3 wp;
varying float crest;

const vec4 W[4] = vec4[4](vec4(0.8, 0.6, 0.22, 0.28), vec4(-0.5, 0.866, 0.37, 0.16), vec4(0.98, -0.17, 0.61, 0.09), vec4(0.2, 0.98, 1.05, 0.045));
const float S[4] = float[4](0.9, 1.25, 1.7, 2.4);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = 0.0;
	for (int i = 0; i < 4; i++) h += W[i].w * sin(dot(W[i].xy, wp.xz) * W[i].z + wtime * S[i]);
	crest = h;
	h *= swell;
	for (int i = 0; i < spot_count; i++) {
		if (spots[i].w > 2.5) {
			float d = distance(wp.xz, spots[i].xy) / spots[i].z;
			h -= 2.2 * exp(-d * d * 7.0);
		}
	}
	VERTEX.y += h;
	wp.y += h;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 g = vec2(0.0);
	for (int i = 0; i < 4; i++) g += W[i].xy * W[i].z * W[i].w * cos(dot(W[i].xy, p) * W[i].z + wtime * S[i]);
	g *= swell;
	float far = smoothstep(30.0, 160.0, length(VERTEX));
	vec2 n1 = texture(nrm_a, p * 0.045 + vec2(wtime * 0.012, wtime * 0.008)).xy - 0.5;
	vec2 n2 = texture(nrm_a, p * 0.11 - vec2(wtime * 0.016, -wtime * 0.011)).xy - 0.5;
	vec2 n3 = texture(nrm_a, p * 0.33 + vec2(-wtime * 0.05, wtime * 0.04)).xy - 0.5;
	vec2 det = n1 * 0.75 + n2 * 0.5 + n3 * (0.18 + 0.35 * rain);
	det *= mix(1.0, 0.45, far) * (1.0 - 0.45 * dawn);

	float f1 = texture(foam_tex, p * 0.09 + n1 * 0.12 + vec2(wtime * 0.01, 0.0)).r;
	float f2 = texture(foam_tex, p * 0.21 - n2 * 0.1 - vec2(0.0, wtime * 0.013)).r;
	float web = smoothstep(0.42, 0.78, f1 * 0.6 + f2 * 0.55);

	float foam = 0.0;
	float shallow = 0.0;
	vec3 tint = vec3(0.0);
	float dark = 0.0;
	float pool_d = distance(p, aim.xz);
	float pool = (1.0 - smoothstep(pool_r * 0.55, pool_r, pool_d)) * pool_on;
	float bpool = buoy.z > 0.0 ? 1.0 - smoothstep(buoy.z * 0.4, buoy.z, distance(p, buoy.xy)) : 0.0;
	float reveal = clamp(flash * 1.4 + pool + bpool, 0.0, 1.0);

	for (int i = 0; i < spot_count; i++) {
		vec4 s = spots[i];
		vec2 q = p - s.xy;
		float d = length(q);
		float wob = (f1 - 0.5) * 1.3;
		if (s.w < 0.5) {
			float ring = 1.0 - smoothstep(0.0, 1.9 + 0.5 * sin(wtime * 1.1 + s.x), d - s.z * 0.95 + wob);
			foam = max(foam, ring * (0.35 + 0.9 * web));
			shallow = max(shallow, 1.0 - smoothstep(0.0, 3.5, d - s.z));
		} else if (s.w < 1.5) {
			float body = 1.0 - smoothstep(-0.7, 0.5, d - s.z + wob);
			float ring = smoothstep(1.1, 0.0, abs(d - s.z + wob * 0.8));
			foam = max(foam, ring * web * (0.10 + 1.3 * reveal));
			dark = max(dark, body * reveal * 0.85);
			tint += vec3(0.10, 0.05, 0.03) * body * reveal;
		} else if (s.w < 2.5) {
			float body = 1.0 - smoothstep(-1.8, 0.8, d - s.z + wob);
			tint += vec3(0.20, 0.165, 0.105) * body * (0.35 + 0.3 * f2);
			foam = max(foam, smoothstep(0.9, 0.0, abs(d - s.z * 0.93 + wob)) * web * 0.8);
		} else {
			float k = d / s.z;
			float a = atan(q.y, q.x);
			float arms = 0.5 + 0.5 * sin(a * 3.0 + log(max(k, 0.03)) * 7.0 - wtime * 2.4 + f1 * 2.5);
			float m = (1.0 - smoothstep(0.75, 1.05, k)) * smoothstep(0.03, 0.2, k);
			foam = max(foam, pow(arms, 3.0) * m * (0.35 + 0.75 * web));
			dark = max(dark, exp(-k * k * 14.0));
			vec2 od = q / max(d, 0.001);
			g += od * 2.2 * 14.0 * k / s.z * exp(-k * k * 7.0);
			g += vec2(-od.y, od.x) * (arms - 0.5) * m * 0.5;
		}
	}
	vec2 suv = (p - vec2(-60.0, -10.0)) / vec2(120.0, 60.0);
	if (suv.x > 0.0 && suv.y > 0.0 && suv.x < 1.0 && suv.y < 1.0) {
		float h = texture(shore_map, suv).r * 4.0 - 3.0; // metres above the sea
		float near = smoothstep(-2.2, -0.1, h);
		float bands = 0.5 + 0.5 * sin(h * 5.0 + wtime * 1.2 + f1 * 3.0);
		foam = max(foam, near * (0.25 + 0.9 * web * bands));
		shallow = max(shallow, near);
	}
	vec2 wuv = (p - vec2(-42.0, -46.0)) / 84.0;
	if (wuv.x > 0.0 && wuv.y > 0.0 && wuv.x < 1.0 && wuv.y < 1.0) {
		float w = texture(wake_map, wuv + n2 * 0.004).r;
		foam = max(foam, w * (0.45 + 0.75 * web));
		float wx = texture(wake_map, wuv + vec2(0.0025, 0.0)).r - w;
		float wz = texture(wake_map, wuv + vec2(0.0, 0.0025)).r - w;
		g += vec2(wx, wz) * 0.8;
	}
	foam = max(foam, smoothstep(0.22, 0.52, crest + (f1 - 0.5) * 0.35) * web * (0.2 + 0.5 * clamp(swell - 0.6, 0.0, 1.0)) * smoothstep(0.30, 0.62, texture(foam_tex, p * 0.013 + wtime * 0.002).r + n1.x * 0.6));
	foam = clamp(foam * (1.0 - 0.35 * dawn), 0.0, 1.0);

	vec3 wn = normalize(vec3(-g.x - det.x, 1.0, -g.y - det.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(dot(wn, wv), 0.0, 1.0);

	vec3 deep = mix(vec3(0.010, 0.042, 0.066), vec3(0.02, 0.085, 0.12), dawn);
	vec3 shal = mix(vec3(0.022, 0.12, 0.14), vec3(0.06, 0.24, 0.26), dawn);
	vec3 col = mix(deep, shal, clamp(shallow * 0.7 + max(crest, 0.0) * 0.45, 0.0, 1.0));
	col = mix(col + tint * 0.6, vec3(0.003, 0.007, 0.012), dark);
	ALBEDO = mix(col, vec3(0.62, 0.7, 0.74), foam);
	ROUGHNESS = mix(mix(0.2, 0.12, dawn) + 0.1 * far + 0.05 * rain, 0.85, foam);
	SPECULAR = 0.5;
	METALLIC = 0.0;

	// Light scattered up through the water where the lamp falls.
	vec3 scatter = mix(vec3(0.03, 0.30, 0.31), pool_color * 0.5, 0.25);
	if (pool_color.g < 0.4) scatter = vec3(0.42, 0.02, 0.015);
	float slope = 0.55 + 1.5 * clamp(crest + 0.22, 0.0, 1.0) + det.x * 0.8;
	vec3 e = scatter * pool * slope * 0.62 * (1.0 - dark * 0.7);
	e += pool_color * foam * pool * 0.5;
	float edge = smoothstep(0.55, 0.0, abs(pool_d - pool_r + 0.25 + (f1 - 0.5) * 0.25)) * pool_on;
	e += pool_color * edge * 0.13;
	e += pool_color * pow(pool, 2.0) * (0.03 + 0.22 * smoothstep(0.45, 0.8, f2)) * (1.0 - dark);
	vec3 body = mix(vec3(0.0035, 0.0165, 0.027), vec3(0.012, 0.06, 0.07), clamp(0.35 + crest * 1.3 + shallow * 0.5 + det.x * 0.9, 0.0, 1.0));
	e += body * (1.0 - dark * 0.8) * (1.0 - foam) * (1.0 - dawn * 0.5);
	e += (vec3(0.30, 0.17, 0.05) * slope * 0.6 + foam * vec3(0.4, 0.24, 0.1)) * bpool;
	e += vec3(0.16, 0.22, 0.32) * flash * (0.12 + 0.5 * foam + 0.25 * (1.0 - facing));
	e += vec3(0.05, 0.08, 0.105) * foam * 0.8; // moonlit foam stays readable
	EMISSION = e;
}
