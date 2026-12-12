shader_type spatial;
// Hard planes stay dark between luminous veins. A broken ward drains the
// enamel, a wind-up raises only the bevels and tips.
render_mode unshaded, cull_disabled;
#include "res://render/local.gdshaderinc"
MV_LOCAL float power = 0.0;
global uniform vec4 mv_sky;
varying float shade;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float d = dot(n, normalize(vec3(-0.55, 0.79, 0.25)));
	shade = 0.53 + 0.35 * smoothstep(-0.12, -0.04, d) + 0.29 * smoothstep(0.59, 0.69, d);
}

void fragment() {
	float heat = max(power, 0.0);
	float dim = max(-power, 0.0);
	vec3 enamel = COLOR.rgb * shade * (1.0 - 0.59 * mv_sky.x);
	vec3 rim = mix(COLOR.rgb, vec3(1.0, 0.94, 0.68), heat * 0.33);
	enamel += (0.57 + heat * 2.9) * UV.x * rim;
	ALBEDO = mix(enamel, vec3(dot(enamel, vec3(0.2, 0.65, 0.15))) * 0.45, dim);
}
