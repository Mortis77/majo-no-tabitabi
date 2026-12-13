// One material for the wind-bent crowns, exposed roots and petals around
// the large landforms. Fine variation stays fixed in the undeformed wood.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://render/look.gdshaderinc"
#include "res://render/key_light.gdshaderinc"

uniform sampler2D look_noise : filter_linear_mipmap, repeat_enable;
varying vec3 rest_pos;
varying float broken_light;

void vertex() {
	rest_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.x > 4.5) {
		float beat = mv_wind.w * 1.55 + dot(rest_pos.xz, vec2(0.39, 0.22));
		float rustle = sin(beat) + 0.34 * sin(beat * 2.71 + rest_pos.y * 1.53);
		VERTEX.xz += mv_wind.xy * UV.y * rustle * mv_wind.z * 0.072;
		VERTEX.y += cos(beat * 1.82) * UV.y * 0.024 * mv_wind.z;
	}
}

void fragment() {
	if (mv_near_cut(VERTEX, FRAGCOORD.xy, mv_near.y)) discard;
	vec3 c = COLOR.rgb;
	broken_light = 0.0;
	vec2 p = rest_pos.xz + rest_pos.y * vec2(0.45, -1.32);
	vec4 detail = texture(look_noise, p * vec2(0.41, 0.83));
	if (UV.x > 4.5) {
		float close = 1.0 - smoothstep(56.0, 187.0, length(VERTEX));
		vec3 tiny = texture(look_noise, p * vec2(1.37, 2.83)).rgb;
		float grain = dot(tiny, vec3(0.5, 0.32, 0.18));
		float patch = 0.39 * detail.r + 0.18 * detail.g + 0.43 * grain;
		// Irregular holes only at the rim, leaving a dense core. Fade the
		// finest holes before their size drops below one pixel.
		if (patch < 0.37 * smoothstep(0.37, 0.85, UV.y) * close) discard;
		float lit = smoothstep(0.51, 0.58, patch);
		float tips = smoothstep(0.59, 0.66, grain + 0.1 * (detail.b - 0.5));
		c *= mix(vec3(0.68,0.68,0.79), vec3(1.13,1.08,0.99), lit);
		c += close * tips * vec3(0.13,0.12,0.081) * (0.32 + c);
		broken_light = close * (0.27 * (lit - 0.5) + 0.16 * (tips - 0.3));
	} else {
		vec3 grooves = texture(look_noise, rest_pos.xz * 0.49 + rest_pos.y * vec2(0.028,0.073)).rgb;
		c *= 0.62 + 0.53 * smoothstep(0.31,0.68,grooves.r);
	}
	ALBEDO = c;
	ROUGHNESS = 0.91;
	FOG = mv_air(VERTEX, INV_VIEW_MATRIX, CAMERA_VISIBLE_LAYERS);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	mv_key_layer = mv_key_terms(FOG, vec3(0.0));
	FOG = vec4(0.0);
#endif
	ALBEDO = mv_surface_out(ALBEDO);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float ndl = dot(NORMAL, LIGHT) + broken_light;
		float key = smoothstep(-0.15, 0.18, ndl);
		float band = 0.12 + 0.37 * key + 0.51 * smoothstep(0.32, 0.83, ndl);
		vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		DIFFUSE_LIGHT += (mv_ambient(n,key,1.0) + LIGHT_COLOR * band * ATTENUATION) / PI;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		mv_composite_key(mv_key_layer, DIFFUSE_LIGHT, SPECULAR_LIGHT);
#endif
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(0.0, dot(NORMAL, LIGHT)) / PI;
	}
}
