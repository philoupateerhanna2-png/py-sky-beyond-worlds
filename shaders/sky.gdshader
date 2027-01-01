shader_type sky;
render_mode use_debanding;

uniform vec3 sky_top : source_color = vec3(0.09, 0.19, 0.45);
uniform vec3 sky_horizon : source_color = vec3(0.66, 0.79, 0.94);
uniform vec3 ground_haze : source_color = vec3(0.35, 0.33, 0.30);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 mountain_color : source_color = vec3(0.42, 0.48, 0.58);
uniform float sun_size = 0.042;
uniform float star_brightness = 1.0;
uniform float haze_strength = 0.6;
uniform float cloud_amount = 0.30;
uniform float horizon_power = 0.55;
uniform float mountain_height = 0.10;
uniform float mountain_strength = 0.85;
uniform vec3 giant_dir = vec3(0.35, 0.35, -0.87);
uniform float giant_size = 0.20;
uniform float giant_visible = 1.0;
uniform vec3 giant_color : source_color = vec3(0.62, 0.55, 0.62);
uniform vec3 giant_color2 : source_color = vec3(0.38, 0.34, 0.46);
uniform float giant_ring = 1.0;
uniform float giant_ring_tilt = 0.34;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, -1.0, 1.0);
	float up = pow(clamp(h, 0.0, 1.0), horizon_power);
	vec3 col = mix(sky_horizon, sky_top, up);

	float band = exp(-abs(h) * 6.0);
	col = mix(col, sky_horizon * 1.06, band * haze_strength);

	if (h < 0.0) {
		col = mix(sky_horizon * 0.82, ground_haze, clamp(-h * 2.2, 0.0, 1.0));
	}

	// sun disc plus atmospheric bloom around it
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sd = clamp(dot(dir, sun_dir), 0.0, 1.0);
	float disc = smoothstep(1.0 - sun_size, 1.0 - sun_size * 0.55, sd);
	float glow = pow(sd, 380.0) * 1.2 + pow(sd, 24.0) * 0.14 + pow(sd, 5.0) * 0.045;
	col += sun_tint * (disc * 3.2 + glow) * max(LIGHT0_ENERGY, 0.4);

	// cloud bands only above the horizon
	if (h > 0.0) {
		vec2 cp = dir.xz / max(abs(h) + 0.16, 0.02);
		float n = 0.0;
		float amp = 0.5;
		vec2 q = cp * 1.1 + vec2(3.1, 1.7);
		for (int o = 0; o < 5; o++) {
			n += vnoise(q) * amp;
			q = q * 2.17 + vec2(11.3, 7.9);
			amp *= 0.52;
		}
		float cl = smoothstep(0.44, 0.78, n) * smoothstep(0.0, 0.18, h) * cloud_amount;
		// shading: cloud tops catch the sun, undersides stay grey
		float lit_face = smoothstep(0.46, 0.86, n);
		vec3 cloud_col = mix(sky_horizon * 0.92, vec3(1.0), 0.42 + 0.4 * lit_face);
		cloud_col *= 0.82 + 0.4 * pow(sd, 3.0);
		// thin high cirrus streaking across the upper sky
		vec2 hq = dir.xz / max(abs(h) + 0.05, 0.02) * 0.35;
		float cir = vnoise(vec2(hq.x * 0.7, hq.y * 3.4) + 21.0) * 0.6 + vnoise(vec2(hq.x * 1.9, hq.y * 8.0)) * 0.4;
		float cir_a = smoothstep(0.55, 0.86, cir) * smoothstep(0.08, 0.4, h) * cloud_amount * 0.5;
		col = mix(col, mix(sky_horizon, vec3(1.0), 0.55), cir_a);
		col = mix(col, cloud_col, cl);
	}

	// a ringed giant world hanging in the sky
	if (giant_visible > 0.5) {
		vec3 gd = normalize(giant_dir);
		vec3 t1 = normalize(cross(gd, vec3(0.0, 1.0, 0.0)));
		vec3 t2 = normalize(cross(gd, t1));
		vec2 guv = vec2(dot(dir, t1), dot(dir, t2)) / giant_size;
		float gr2 = dot(guv, guv);

		// rings: squashed annulus, drawn behind the disc
		if (giant_ring > 0.5) {
			vec2 ruv = vec2(guv.x, guv.y / giant_ring_tilt);
			float rr = length(ruv);
			float band = smoothstep(1.25, 1.35, rr) * (1.0 - smoothstep(2.05, 2.2, rr));
			float ring_grain = 0.55 + 0.45 * vnoise(vec2(rr * 26.0, 0.5));
			float occ = smoothstep(1.0, 0.98, rr) * step(gr2, 1.0);
			float ring_a = band * ring_grain * (1.0 - occ) * 0.75;
			vec3 ring_col = mix(giant_color, vec3(1.0), 0.35) * (0.6 + 0.4 * clamp(dot(dir, normalize(LIGHT0_DIRECTION)), 0.0, 1.0));
			col = mix(col, ring_col, ring_a);
		}

		if (gr2 < 1.0) {
			float z = sqrt(max(1.0 - gr2, 0.0));
			vec3 n = normalize(t1 * guv.x + t2 * guv.y - gd * z);
			vec3 sun_dir2 = normalize(LIGHT0_DIRECTION);
			// LIGHT0_DIRECTION points at the sun: lit where the normal faces it
			float lam = clamp(dot(n, sun_dir2), 0.0, 1.0);
			float term = smoothstep(0.0, 0.32, lam) * 0.72 + lam * 0.38;
			float bands = vnoise(vec2(guv.y * 8.0, 0.3)) * 0.6 + vnoise(vec2(guv.y * 21.0, 4.0)) * 0.4;
			float storms = vnoise(guv * 5.0 + 3.0) * 0.55 + vnoise(guv * 13.0 + 1.0) * 0.45;
			vec3 surf = mix(giant_color2, giant_color, clamp(bands * 0.6 + storms * 0.5, 0.0, 1.0));
			vec3 lit = surf * (0.16 + 1.15 * term);
			lit += vec3(0.95, 0.62, 0.42) * pow(lam, 2.5) * 0.10;
			// faint cool bounce on the night side so it stays a body, not a hole
			lit += vec3(0.06, 0.09, 0.15) * (0.35 + 0.65 * (1.0 - lam));
			float edge = smoothstep(1.0, 0.93, gr2);
			col = mix(col, lit, edge);
			// atmospheric rim on the lit limb
			float rim = smoothstep(0.80, 0.97, gr2) * (1.0 - smoothstep(1.0, 1.05, gr2));
			col += vec3(0.45, 0.6, 0.9) * rim * 0.55 * (0.25 + lam);
		}
	}

	// distant mountain silhouette so the horizon is never empty
	float az = atan(dir.z, dir.x);
	vec2 ac = vec2(cos(az), sin(az));
	// a farther range drawn first, paler and taller, so the horizon has layers
	float ridge_far = vnoise(ac * 1.5 + 3.0) * 0.6 + vnoise(ac * 4.4 + 9.0) * 0.4;
	float far_line = mountain_height * (0.40 + ridge_far * 1.45);
	if (h < far_line) {
		float fd = smoothstep(far_line, far_line - 0.05, h);
		vec3 fcol = mix(mountain_color * 1.12, sky_horizon, 0.74);
		col = mix(col, fcol, fd * mountain_strength * 0.8);
	}
	float ridge = vnoise(ac * 2.6 + 7.0) * 0.55 + vnoise(ac * 7.5) * 0.3 + vnoise(ac * 19.0) * 0.15;
	float horizon_line = mountain_height * (0.25 + ridge);
	if (h < horizon_line) {
		float depth = smoothstep(horizon_line, horizon_line - 0.045, h);
		vec3 mcol = mix(mountain_color, mountain_color * 1.18, clamp(ridge, 0.0, 1.0));
		mcol = mix(mcol, sky_horizon, 0.35 + 0.25 * (1.0 - depth));
		col = mix(col, mcol, depth * mountain_strength);
	}

	// star field
	if (star_brightness > 0.001 && h > horizon_line) {
		vec3 p = dir * 190.0;
		vec3 cell = floor(p);
		float rnd = hash21(cell.xz + cell.y * 61.0);
		float star = step(0.9968, rnd);
		float tw = 0.55 + 0.45 * sin(TIME * 1.7 + rnd * 60.0);
		float fade = smoothstep(horizon_line, horizon_line + 0.3, h);
		col += vec3(star * tw * fade * star_brightness) * vec3(0.85, 0.92, 1.0) * 1.6;
	}

	COLOR = col;
}
