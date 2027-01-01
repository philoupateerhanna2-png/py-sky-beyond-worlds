shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// Meadow grass: wind sway, root-to-tip gradient, shrinks away with distance.
uniform vec3 base_color : source_color = vec3(0.10, 0.17, 0.05);
uniform vec3 tip_color : source_color = vec3(0.45, 0.60, 0.20);
uniform float fade_start = 30.0;
uniform float fade_end = 42.0;
uniform float wind = 0.11;
uniform vec3 fog_color : source_color = vec3(0.6, 0.72, 0.86);
uniform float fog_density = 0.0045;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying float h;
varying vec3 tintv;
varying float fogf;
varying float patchv;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, d);
	h = UV.y;
	float t = TIME * 1.6 + wp.x * 0.35 + wp.z * 0.27;
	VERTEX.x += sin(t) * wind * h * h;
	VERTEX.z += cos(t * 0.8) * wind * 0.6 * h * h;
	tintv = COLOR.rgb;
	// broad dry/wet patches across the meadow, plus fine clump-to-clump break-up
	float pn = vnoise(wp.xz * 0.055) * 0.62 + vnoise(wp.xz * 0.17 + 7.0) * 0.38;
	patchv = pn;
	float cd = distance(wp, CAMERA_POSITION_WORLD);
	fogf = clamp(1.0 - exp(-pow(cd * fog_density, 1.35)), 0.0, 0.9);
}

void fragment() {
	vec3 c = mix(base_color, tip_color, h) * tintv;
	// patch tint: dry straw in the sunlit patches, deep green in the hollows
	vec3 dry = c * vec3(1.22, 1.04, 0.62);
	vec3 lush = c * vec3(0.72, 0.92, 0.78);
	c = mix(lush, dry, smoothstep(0.36, 0.72, patchv));
	c *= 0.88 + 0.24 * patchv;
	ALBEDO = mix(c, fog_color, fogf);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	BACKLIGHT = c * 0.3;
}
