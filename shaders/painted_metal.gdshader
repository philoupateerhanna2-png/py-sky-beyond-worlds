shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Painted metal: triplanar panel detail and wear from the CC0 plate set,
// applied as luminance only so the paint colour survives untouched.

uniform vec3 tint : source_color = vec3(0.6, 0.6, 0.6);
uniform float rough_base = 0.4;
uniform float metal_base = 0.5;
uniform float tex_scale = 0.45;
uniform float grime = 0.5;
uniform float normal_strength = 0.9;
uniform float rough_variation = 0.35;

uniform sampler2D plate_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plate_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plate_rough : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnorm;

vec3 tri(vec3 p, vec3 w, sampler2D t) {
	return texture(t, p.zy).rgb * w.x
		+ texture(t, p.xz).rgb * w.y
		+ texture(t, p.xy).rgb * w.z;
}

vec3 tri_normal(vec3 p, vec3 w, vec3 n) {
	vec3 nx = texture(plate_nor, p.zy).xyz * 2.0 - 1.0;
	vec3 ny = texture(plate_nor, p.xz).xyz * 2.0 - 1.0;
	vec3 nz = texture(plate_nor, p.xy).xyz * 2.0 - 1.0;
	nx = vec3(nx.xy + n.zy, abs(nx.z) * n.x);
	ny = vec3(ny.xy + n.xz, abs(ny.z) * n.y);
	nz = vec3(nz.xy + n.xy, abs(nz.z) * n.z);
	return normalize(nx.zyx * w.x + ny.xzy * w.y + nz.xyz * w.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wnorm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = wpos * tex_scale;

	vec3 d = tri(p, w, plate_diff);
	float lum = dot(d, vec3(0.299, 0.587, 0.114));
	// the plate set averages a dark brown, so luminance is normalised before
	// it is used as a wear multiplier
	float wear = clamp(lum / 0.21, 0.30, 1.55);
	float gr = mix(1.0, wear, grime);
	ALBEDO = tint * gr;

	float r = tri(p, w, plate_rough).r;
	ROUGHNESS = clamp(rough_base * (0.72 + r * 0.95), 0.04, 1.0);
	METALLIC = clamp(metal_base * (0.85 + (1.0 - wear) * 0.25), 0.0, 1.0);
	// worn paint reads rougher than the intact panels
	ROUGHNESS = clamp(ROUGHNESS + (1.0 - gr) * rough_variation, 0.04, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(tri_normal(p, w, n), 0.0)).xyz);
}
