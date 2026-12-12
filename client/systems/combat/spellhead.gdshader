shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://render/local.gdshaderinc"
MV_LOCAL vec4 tint : source_color = vec4(1.0);
MV_LOCAL float flight = 0.0;
MV_LOCAL float spear = 0.0;
MV_LOCAL float turned = 0.0;

void vertex() {
	float a = flight * (6.0 + turned * 6.0) * (1.0 - 2.0 * turned);
	float s = sin(a), c = cos(a);
	VERTEX.xy = mat2(vec2(c,s), vec2(-s,c)) * VERTEX.xy;
	if (UV2.x < 0.5) {
		VERTEX.z *= 1.0 + 0.72 * spear;
	} else {
		VERTEX.z *= smoothstep(0.0, 0.13, flight);
		VERTEX.y += 0.29 * UV.x * sin(a + 9.0 * UV.x);
	}
}

void fragment() {
	vec3 hue = mix(tint.rgb, vec3(1.0, 0.52, 0.065), turned);
	if (UV2.x < 0.5) {
		ALBEDO = mix(hue * hue * 0.65, vec3(2.5), UV2.y * 0.66 + UV.x * 0.54);
		ALPHA = 1.0;
	} else {
		ALBEDO = mix(hue * 1.43, vec3(2.5), pow(UV.y, 3.0));
		ALPHA = (1.0 - smoothstep(0.23, 0.99, UV.x)) * smoothstep(0.0, 0.38, UV.y);
	}
}
