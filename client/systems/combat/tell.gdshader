shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://render/local.gdshaderinc"
MV_LOCAL float progress = 0.0;
MV_LOCAL float lane = 0.0;
MV_LOCAL vec4 tint : source_color = vec4(1.0);

float stripe(float x, float r, float w) {
	float aa = max(0.005, fwidth(x) * 0.68);
	return 1.0 - smoothstep(w, w + aa, abs(x - r));
}

void fragment() {
	// The border is the actual reach. A second, fine line counts down.
	vec2 p = UV * 2.0 - 1.0;
	float r = lane > 0.0 ? abs(p.x) : (lane < 0.0 ? UV.y : length(p));
	float t = clamp(progress, 0.0, 1.0);
	float rim = stripe(r, 0.953, 0.015);
	float inset = stripe(r, 0.868, 0.005);
	float moving = stripe(r, 0.34 + 0.61 * t, 0.008);
	float marks;
	if (lane < 0.0) {
		rim = max(rim, stripe(abs(p.x), 0.974, 0.014));
		marks = stripe(r, 0.73, 0.047) * smoothstep(0.62, 0.85, cos(p.x * TAU * 4.0));
	} else if (lane > 0.0) {
		float y = UV.y * lane - t * 2.4 + abs(p.x) * 0.57;
		marks = (1.0 - smoothstep(0.04, 0.11, abs(fract(y) - 0.5))) * (1.0 - smoothstep(0.52, 0.77, r));
		rim = max(rim, stripe(UV.y, 0.98, 0.009));
	} else {
		float sector = atan(p.y, p.x + 0.00001) * 12.0 / TAU;
		float q = abs(fract(sector + 0.5) - 0.5);
		marks = (1.0 - smoothstep(0.87, 1.0, q * 5.3 + abs(r - 0.76) * 9.3));
		marks += smoothstep(0.9, 0.96, cos(sector * TAU * 5.0)) * stripe(r, 0.91, 0.022);
	}
	float beat = smoothstep(0.76, 0.98, t);
	float art = clamp(rim + inset * 0.54 + moving * 0.82 + marks, 0.0, 1.0);
	float under = 0.092 + smoothstep(0.70, 1.0, r) * 0.32 + beat * 0.18;
	vec3 base = mix(vec3(0.42,0.029,0.016), tint.rgb, 0.14);
	vec3 core = mix(tint.rgb, vec3(1.0,0.39,0.096), 0.34) * (1.6 + beat);
	ALBEDO = mix(base, core, art) + rim * vec3(0.54,0.28,0.14);
	ALPHA = min(0.99, under + art) * smoothstep(0.0, 0.065, t);
}
