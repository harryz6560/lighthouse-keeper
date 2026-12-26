shader_type sky;
uniform float storm = 0.3;
uniform float flash = 0.0;
uniform float dawn = 0.0;
uniform float wtime = 0.0;
uniform vec3 moon_dir = vec3(-0.17, 0.40, 0.9);
uniform vec3 sun_dir = vec3(-0.5, 0.06, 0.8);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 night = mix(vec3(0.040, 0.078, 0.118), vec3(0.008, 0.018, 0.040), pow(h, 0.45));
	vec3 morn = mix(vec3(0.95, 0.40, 0.17), vec3(0.09, 0.20, 0.42), pow(h, 0.5));
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	morn += vec3(1.0, 0.5, 0.2) * pow(sd, 6.0) * 0.5 + vec3(1.0, 0.8, 0.5) * pow(sd, 900.0) * 12.0;
	vec3 md = normalize(moon_dir);
	float m = max(dot(d, md), 0.0);
	float disc = smoothstep(0.99955, 0.99968, m);
	float mark = texture(noise, d.xy * 5.0).r;
	night += vec3(0.75, 0.82, 0.92) * disc * (0.8 + 0.9 * mark) * 1.7;
	night += vec3(0.10, 0.14, 0.20) * pow(m, 60.0) * 0.8 + vec3(0.04, 0.06, 0.09) * pow(m, 8.0) * 0.6;
	vec3 cell = floor(d * 190.0);
	float st = hash(cell);
	vec3 fp = fract(d * 190.0) - 0.5;
	night += vec3(0.8, 0.88, 1.0) * step(0.9965, st) * smoothstep(0.45, 0.0, length(fp)) * (0.6 + 0.4 * sin(wtime * 2.0 + st * 900.0)) * smoothstep(0.02, 0.3, h) * (1.0 - disc);
	vec3 col = mix(night, morn, dawn);
	if (d.y > 0.005) {
		vec2 uv = d.xz / (d.y + 0.14) * 0.11;
		float c = texture(noise, uv + wtime * vec2(0.0016, 0.0009)).r * 0.62;
		c += texture(noise, uv * 2.7 - wtime * vec2(0.0012, -0.002)).r * 0.27;
		c += texture(noise, uv * 7.1 + wtime * 0.003).r * 0.11;
		float cover = smoothstep(0.62 - storm * 0.34, 0.86 - storm * 0.26, c) * smoothstep(0.0, 0.16, d.y);
		vec3 cc = mix(vec3(0.010, 0.017, 0.029), vec3(0.065, 0.085, 0.115), smoothstep(0.35, 0.8, c));
		cc += vec3(0.16, 0.2, 0.26) * pow(m, 14.0) * (1.0 - storm * 0.6) * (1.0 - cover * 0.6);
		cc = mix(cc, mix(vec3(0.32, 0.22, 0.30), vec3(1.0, 0.58, 0.38), smoothstep(0.3, 0.75, c)) , dawn);
		cc += vec3(0.55, 0.65, 0.9) * flash * (0.25 + c * 0.9);
		col = mix(col, cc, cover * mix(0.96, 0.7, dawn));
	}
	COLOR = col;
}
