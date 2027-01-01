shader_type sky;

// Deep space: two star layers and a faint nebula.

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float stars(vec3 d, float scale, float threshold) {
	vec3 p = d * scale;
	vec3 c = floor(p);
	float h = hash13(c);
	float dist = length(fract(p) - 0.5);
	return step(threshold, h) * smoothstep(0.45, 0.05, dist) * (h - threshold) / (1.0 - threshold);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float n = 0.0;
	float a = 0.5;
	vec3 q = d * 2.3;
	for (int i = 0; i < 5; i++) {
		n += noise(q) * a;
		q = q * 2.1 + vec3(1.7);
		a *= 0.5;
	}
	vec3 col = vec3(0.004, 0.006, 0.016);
	col += vec3(0.11, 0.03, 0.15) * smoothstep(0.45, 0.85, n);
	col += vec3(0.02, 0.09, 0.14) * smoothstep(0.55, 0.9, noise(d * 4.0 + 9.0) * n * 1.7);
	col += vec3(0.85, 0.9, 1.0) * stars(d, 120.0, 0.965) * 1.6;
	col += vec3(1.0, 0.85, 0.7) * stars(d, 46.0, 0.975) * 2.6;
	COLOR = col;
}
