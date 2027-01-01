shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// Three triplanar PBR surface sets blended by slope and altitude:
// soil on flat ground, rock on steep faces, an accent layer (sand, snow or
// gravel) with height.
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D accent_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D accent_rough : filter_linear_mipmap, repeat_enable;

uniform float tex_scale = 0.32;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 accent_tint : source_color = vec3(1.0);
uniform float rock_slope = 0.66;
// bare stone above this height: the flanks of a mountain are rock and scree,
// not the same green as the meadow below it
uniform float rock_height = 100000.0;
uniform float rock_height_soft = 16.0;
uniform float rock_softness = 0.16;
uniform float accent_height = 100000.0;
uniform float accent_fade = 5.0;
uniform float accent_amount = 1.0;
uniform float colour_strength = 0.35;
uniform vec3 macro_low : source_color = vec3(0.72, 0.70, 0.62);
uniform vec3 macro_high : source_color = vec3(1.05, 1.02, 0.96);

uniform vec3 fog_color : source_color = vec3(0.6, 0.72, 0.86);
uniform float fog_density = 0.0045;
uniform float fog_falloff = 1.5;
uniform float sea_level = 0.0;
uniform float wet_band = 2.5;
uniform float cut_radius = 0.0;
uniform float fog_max = 0.9;

varying vec3 vcol;
varying vec3 wpos;
varying vec3 wnorm;

vec3 tri(vec3 p, vec3 w, sampler2D t) {
	return texture(t, p.zy * tex_scale).rgb * w.x
		+ texture(t, p.xz * tex_scale).rgb * w.y
		+ texture(t, p.xy * tex_scale).rgb * w.z;
}

vec3 tri_normal(vec3 p, vec3 w, vec3 n, sampler2D t) {
	vec3 nx = texture(t, p.zy * tex_scale).xyz * 2.0 - 1.0;
	vec3 ny = texture(t, p.xz * tex_scale).xyz * 2.0 - 1.0;
	vec3 nz = texture(t, p.xy * tex_scale).xyz * 2.0 - 1.0;
	nx = vec3(nx.xy + n.zy, abs(nx.z) * n.x);
	ny = vec3(ny.xy + n.xz, abs(ny.z) * n.y);
	nz = vec3(nz.xy + n.xy, abs(nz.z) * n.z);
	return normalize(nx.zyx * w.x + ny.xzy * w.y + nz.xyz * w.z);
}

void vertex() {
	vcol = COLOR.rgb;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (cut_radius > 0.0 && distance(wpos.xz, CAMERA_POSITION_WORLD.xz) < cut_radius) {
		discard;
	}
	vec3 n = normalize(wnorm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);

	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float rockw = smoothstep(rock_slope, rock_slope + rock_softness, slope);
	// the snow line wanders with the terrain instead of sitting on one contour
	float snow_jitter = (texture(rock_albedo, wpos.xz * 0.0045).r - 0.5) * 30.0;
	float accw = smoothstep(accent_height - accent_fade + snow_jitter, accent_height + accent_fade + snow_jitter, wpos.y) * accent_amount;
	// snow and sand gather on ledges, not on cliffs: keep steep faces as rock
	accw *= mix(1.0, 0.28, rockw);
	// altitude also exposes stone, so high ground reads as mountain rather than
	// as a smooth green swell with a rock stripe on it
	float alt_rock = smoothstep(rock_height - rock_height_soft, rock_height + rock_height_soft, wpos.y + snow_jitter * 0.6);
	rockw = max(rockw, alt_rock);

	vec3 soil_c = tri(wpos, w, soil_albedo);
	vec3 rock_c = tri(wpos, w, rock_albedo);
	vec3 acc_c = tri(wpos, w, accent_albedo);

	vec3 albedo = mix(soil_c, rock_c, rockw);
	albedo = mix(albedo, acc_c, accw);

	// biome tint at low strength keeps the photo texture readable
	albedo *= mix(vec3(1.0), tint, colour_strength * (1.0 - rockw * 0.85) * (1.0 - accw));
	// broad light and dark strata so distant faces do not read flat
	float macro = texture(rock_albedo, (wpos.xz + vec2(wpos.y * 2.3, 0.0)) * tex_scale * 0.055).g;
	albedo *= mix(1.0, 0.42 + macro * 2.05, rockw * 0.92);
	// horizontal rock beds, warped so a mountain face reads as layered stone
	float bed = texture(rock_albedo, vec2(wpos.y * 0.085 + macro * 0.4, wpos.x * 0.011)).g;
	float bands = smoothstep(0.40, 0.66, fract(bed * 2.6 + wpos.y * 0.012));
	albedo *= mix(1.0, 0.78 + bands * 0.44, rockw * 0.75);
	albedo *= mix(vec3(1.0), vcol * 1.25, 0.22);

	vec3 soil_n = tri_normal(wpos, w, n, soil_normal);
	vec3 rock_n = tri_normal(wpos, w, n, rock_normal);
	// a second, much finer normal layer: keeps the ground from going soft
	// under the camera without touching the large shapes
	vec3 detail_n = tri_normal(wpos * 4.3, w, n, soil_normal);
	vec3 wn = normalize(mix(mix(soil_n, rock_n, rockw), detail_n, 0.34));
	// large scale colour drift across the ground: fields, dry patches, moss
	float macro_t = texture(rock_albedo, wpos.xz * tex_scale * 0.045 + vec2(0.37, 0.11)).r;
	albedo *= mix(macro_low, macro_high, clamp(macro_t * 1.7, 0.0, 1.0));
	// fine grain in the albedo so close ground has texture instead of colour
	float grain = texture(soil_albedo, wpos.xz * tex_scale * 4.1).r;
	albedo *= mix(1.0, 0.82 + grain * 0.42, 0.55);

	float soil_r = texture(soil_rough, wpos.xz * tex_scale).r;
	float rock_r = texture(rock_rough, wpos.xz * tex_scale).r;
	float acc_r = texture(accent_rough, wpos.xz * tex_scale).r;
	float rough = mix(mix(soil_r, rock_r, rockw), acc_r, accw);

	// damp darkening at the shoreline
	float shore = 1.0 - smoothstep(0.0, wet_band, wpos.y - sea_level);
	albedo *= (1.0 - shore * 0.35);
	rough = mix(rough, 0.22, shore * 0.7);

	// aerial perspective tied to the sky palette
	float cam_dist = length(wpos - CAMERA_POSITION_WORLD);
	float fogf = 1.0 - exp(-pow(cam_dist * fog_density, fog_falloff));
	albedo = mix(albedo, fog_color, clamp(fogf, 0.0, fog_max));

	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.4;
}
