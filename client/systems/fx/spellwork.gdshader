// Pigmented edge, warm spine, a travelling glint. A stroke remains readable
// against sunlit grass as well as night sky. Age is simulation time, never TIME.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://render/local.gdshaderinc"
MV_LOCAL vec4 ink;
MV_LOCAL vec4 foil;
MV_LOCAL vec4 beat;  // travel, opacity, reverse, held
varying vec4 pulse;
varying vec3 hue;

void vertex() {
	hue = mix(ink.rgb, foil.rgb, COLOR.r);
	pulse = beat;
}

void fragment() {
	float side = abs(UV.y);
	float t = mix(UV.x, 1.0 - UV.x, pulse.z);
	float ridge = 1.0 - smoothstep(0.0, 0.52, side);
	float age = pulse.x;
	float cursor = mix(age * 1.38, fract(age), pulse.w);
	float shine = 1.0 - smoothstep(0.0, 0.21, abs(cursor-t));
	float trim = smoothstep(0.72, 0.91, side);
	float reveal = mix(1.0-smoothstep(cursor*2.2 + 0.18, cursor*2.2 + 0.54, t), 1.0, pulse.w);
	float taper = mix(0.7 + 0.3*reveal, 1.0, pulse.w);
	ALBEDO = hue * (1.36 + ridge * 0.76 + shine * 0.86 - trim * 0.46)
		+ vec3(1.0,0.94,0.79) * (ridge * (0.73+shine*1.32) + trim * 0.18);
	ALPHA = smoothstep(0.25, 1.16, -VERTEX.z) * COLOR.a * pulse.y * taper * (1.0 - smoothstep(0.92,1.0,side)*0.4);
}
