shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://render/local.gdshaderinc"
MV_LOCAL float age = 0.0;
MV_LOCAL vec4 pigment : source_color = vec4(1.0);
MV_LOCAL vec4 grade = vec4(0.0);
MV_LOCAL float crystal = 0.0;
varying float opacity;
varying float tone;
varying float mode;

mat2 spin2(float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	float t = clamp(age, 0.0, 1.0);
	float f = UV2.y;
	mode = UV2.x;
	opacity = 1.0 - smoothstep(0.54, 0.98, t);
	tone = 1.0;
	vec3 p = VERTEX;
	if (mode < 0.5) {
		// Two fast staggered crescents, kept open in the middle.
		float u = max(0.0, t - f);
		float head = min(1.24, 0.13 + 3.9 * u);
		p *= 0.73 + 0.31 * smoothstep(0.0, 0.44, u);
		p.xz = spin2(0.38 - 0.8 * u) * p.xz;
		opacity *= step(f, t) * (1.0 - smoothstep(head - 0.21, head, UV.x));
		opacity *= smoothstep(1.58 * u - 0.48, 1.58 * u - 0.1, UV.x);
	} else if (mode < 2.5) {
		float u = clamp((t - f * 0.094) * 1.14, 0.0, 1.0);
		float travel = (1.0 - pow(1.0 - u, 2.7)) * (0.48 + 0.68 * f);
		vec3 dir = NORMAL;
		p *= (1.0 - u * u) * (mode < 1.5 ? 0.85 : 1.3);
		p.xy = spin2((u * 6.2 + f) * (1.0 - step(1.5, mode))) * p.xy;
		p += dir * travel;
		p.z += 0.37 * u;
		p.y -= u * u * 0.48;
		tone = mode < 1.5 ? 0.68 : 1.3;
		opacity *= smoothstep(0.0, 0.09, u);
	} else if (mode < 3.5) {
		p.xz = spin2(t * 2.4) * p.xz;
		p *= 0.14 + 1.01 * (1.0 - pow(1.0 - t, 4.0));
		p.yz = spin2(1.5 + f) * p.yz;
		opacity *= 1.0 - smoothstep(0.21, 0.66, t);
	} else if (mode < 5.5) {
		float u = clamp((t - 0.15 * f) * 1.22, 0.0, 1.0);
		float lift = smoothstep(0.0, 0.21, u) * (1.0 - smoothstep(0.49, 0.98, u));
		vec2 direction = normalize(NORMAL.xz);
		if (mode < 4.5) {
			p *= lift;
			p.y *= mix(0.69, 1.45, crystal);
			p.xz += direction * (0.24 + f * 0.46 + 0.071 * u);
			p.y += 0.018 + 0.038 * lift;
			tone = 0.51 + f * 0.27;
		} else {
			p *= 1.0 - u;
			p.xz += direction * (0.13 + u * (0.42 + 0.63 * f));
			p.y += 0.022 + u * (1.0 - u) * (0.5 + 1.48 * f);
		}
		opacity *= lift;
	} else if (mode < 6.5) {
		float u = clamp((t - 0.062 * f) * 1.58, 0.0, 1.0);
		p.xz = spin2(t * (0.41 - f)) * p.xz;
		p *= 0.09 + 0.91 * (1.0 - pow(1.0 - u, 2.4));
		p.y += 0.058 + f * 0.061 + 0.056 * sin(PI * UV.x);
		opacity *= 1.0 - smoothstep(0.37, 1.0, u);
	} else if (mode < 7.5) {
		p.yz = spin2(1.570796) * p.yz;
		p.xy = spin2(t * (0.58 - f)) * p.xy;
		p *= 0.26 + 0.82 * smoothstep(0.0, 0.22, t) + 0.32 * t;
		p.z += 0.28 * t;
		opacity *= 1.0 - smoothstep(0.4, 0.96, t);
	} else if (mode < 8.5) {
		p.x *= 1.0 + t * 0.7;
		p.y += 0.12 * t;
		p.z += 1.8 * t;
		opacity *= (1.0 - UV.x) * (1.0 - t);
	} else {
		// The old ward surface opens first. Individual panes then turn,
		// tumble away from their own centres and dissolve as they fall.
		float u = clamp((t - 0.115 * f) * 1.16, 0.0, 1.0);
		float drift = 1.0 - pow(1.0 - u, 2.2);
		p *= (0.94 - 0.62 * drift) * (1.0 - smoothstep(0.52, 1.0, u));
		p.yz = spin2(u * (8.0 * f - 3.0)) * p.yz;
		p.xz = spin2(u * (4.6 - 6.0 * f)) * p.xz;
		p += NORMAL * (1.0 + drift * (0.32 + f * 0.74));
		p.y = p.y * grade.x + u * (0.68 + f * 0.49) - u * u * 1.89;
		tone = 0.67 + 0.51 * f;
		opacity *= 1.0 - smoothstep(0.38, 0.94, u);
	}
	if (mode > 3.5 && mode < 6.5) {
		p.y += dot(grade, max(vec4(p.x, -p.x, p.z, -p.z), vec4(0.0)));
	}
	VERTEX = p;
}

void fragment() {
	float heat = UV.x;
	float a = opacity;
	if (mode > 8.5) {
		float d = min(min(UV.x, UV.y), 1.0 - UV.x - UV.y);
		float rim = 1.0 - smoothstep(0.014, 0.046 + fwidth(d), d);
		heat = 0.23 + 0.31 * UV.x + 0.51 * rim;
		a *= 0.29 + 0.56 * rim + 0.13 * UV.y;
	} else if (mode < 0.5 || (mode > 2.5 && mode < 3.5) || mode > 5.5) {
		heat = smoothstep(0.44, 0.82, UV.y);
		a *= smoothstep(0.0, 0.52, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	} else {
		heat = mix(UV.x, UV.y, 0.46);
	}
	vec3 gem = pigment.rgb;
	vec3 low = gem * gem * 0.32;
	vec3 mid = mix(gem * gem, gem, 0.36) * 1.46;
	vec3 hot = mix(gem, vec3(1.0), 0.69) * 2.7;
	vec3 rgb = mix(low, mid, smoothstep(0.12, 0.55, heat));
	rgb = mix(rgb, hot, smoothstep(0.56, 0.85, heat));
	ALBEDO = rgb * tone;
	ALPHA = clamp(a, 0.0, 1.0);
}
