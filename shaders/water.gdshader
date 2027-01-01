shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.12, 0.45, 0.55);
uniform vec3 deep_color : source_color = vec3(0.03, 0.12, 0.24);
uniform float wave_scale = 0.0;
uniform float wave_speed = 0.55;
uniform float fresnel_power = 3.0;
uniform float opacity = 0.82;

varying vec3 wpos;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float waves(vec2 p) {
	float t = TIME * wave_speed;
	float w = (vn(p * 0.35 + vec2(t * 0.5, t * 0.2)) - 0.5) * 1.1;
	w += (vn(p * 0.9 - vec2(t * 0.7, -t * 0.4)) - 0.5) * 0.55;
	w += (vn(p * 2.3 + vec2(t, t * 0.9)) - 0.5) * 0.22;
	return w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(wpos.xz) * wave_scale;
}

void fragment() {
	float w = waves(wpos.xz);
	float dx = waves(wpos.xz + vec2(0.35, 0.0)) - w;
	float dz = waves(wpos.xz + vec2(0.0, 0.35)) - w;
	float calm = 1.0 / (1.0 + distance(CAMERA_POSITION_WORLD, wpos) * 0.02);
	vec3 n = normalize(vec3(-dx * 0.9 * calm, 1.0, -dz * 0.9 * calm));

	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), fresnel_power);

	vec3 col = mix(deep_color, shallow_color, clamp(w * 0.5 + 0.5, 0.0, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	ALPHA = clamp(opacity * (0.65 + fres * 0.55), 0.0, 1.0);
}
