shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Positive angles run counter-clockwise when viewed from the caster.
// Phase comes from restoration, so slow time, pause and scripted targets agree.
uniform float phase = 0.0;
varying float light;
varying float gold;
varying float edge;
varying float thin;

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	float t = clamp(phase, 0.0, 1.0);
	float settle = smoothstep(0.70, 1.0, t);
	float opening = smoothstep(0.0, 0.15, t);
	float release = smoothstep(1.0, 1.30, phase);
	float gear = t + 0.022 * sin(t * TAU * 6.0);
	float part = UV2.x;
	float f = UV2.y;
	vec3 p = VERTEX;
	light = opening * (1.0 - release);
	gold = f;
	edge = 0.0;
	thin = 0.0;
	if (part < 2.5) {
		float a = 0.5236 * gear;
		if (part > 0.5) {
			float revolutions = part < 1.5 ? 2.0 : 0.33333;
			a = 1.5708 + TAU * revolutions * (gear - 1.0);
			p.z += 0.045;
			if (length(p.xy) > 0.28 && length(p.xy) < 0.76) {
				thin = 0.12;
			}
		}
		p.xy = turn(a) * p.xy;
		p.xy *= (0.68 + 0.32 * opening) * (1.0 - 0.23 * settle + 0.23 * release);
		p.y += 1.02;
		p.z -= 0.20 * p.y;
		edge = 1.0;
	} else if (part < 3.5) {
		p.xy = turn(3.1 * gear + 1.1 * f) * p.xy;
		p.yz = turn(1.31) * p.yz;
		p.xy = turn((0.32 + 0.18 * sin(5.0 * t)) * (1.0 - 2.0 * f)) * p.xy;
		p *= (0.68 + 0.32 * opening) * (1.0 - 0.90 * settle + 1.24 * release);
		p.y += 0.69;
		p.z += 0.44;
		edge = 0.76;
	} else if (part < 4.5) {
		float u = UV.x;
		float j = fract(f);
		float travel = fract(j + t * 1.7);
		float r = (1.38 - 1.02 * travel) * (1.0 - 0.92 * settle);
		vec2 orbit = turn(f * 6.28 + t * 9.0) * p.xy;
		p.xz = orbit * r + vec2(0.0, 0.53);
		p.y = 0.13 + 1.46 * (1.0 - travel) + 0.25 * (1.0 - u) + 0.062 * u * (UV.y - 0.5);
		gold = step(0.72, j);
		light *= sin(PI * travel) * (1.0 - settle);
		thin = 1.0;
	} else {
		float j = fract(f);
		float u = fract(j + t * 1.33);
		float r = (1.49 - 1.37 * u) * (1.0 - 0.90 * settle) + release * j;
		float a = f * 8.33 + 3.0 * t;
		p.xy = turn(t * 3.0 + f) * p.xy * (0.4 + 0.9 * j);
		p.xz += vec2(cos(a), sin(a)) * r + vec2(0.0, 0.54);
		p.y += 0.16 + (1.0 - u) * (1.0 + 1.57 * fract(f * 9.4)) + 0.6 * release;
		light *= sin(PI * u);
		gold = step(0.67, j);
	}
	VERTEX = p;
}

void fragment() {
	float center = 1.0 - abs(UV.y * 2.0 - 1.0);
	float hot = smoothstep(0.06, 0.54, center);
	vec3 rim = mix(vec3(0.012,0.21,0.86), vec3(1.0,0.21,0.029), gold);
	vec3 core = mix(vec3(0.65,2.55,3.35), vec3(3.4,2.0,0.50), gold);
	float pulse = exp(-pow(abs(phase - 1.0) * 18.0, 2.0));
	ALBEDO = mix(rim, core, mix(0.98, hot, edge)) * (1.0 + pulse);
	ALPHA = clamp(light * mix(1.0, UV.x, thin), 0.0, 1.0);
}
