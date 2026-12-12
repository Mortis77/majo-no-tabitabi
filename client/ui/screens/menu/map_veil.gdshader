// The map page's veil (menu/map_fog.gd): night clouds over the cells she has not explored. TEXTURE = the 80 × 80 mask
// (1 = closed) stretched over the baked square. Billows lit from the north-west, wind-torn edges with a pale rim,
// a slow drift.
shader_type canvas_item;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float alpha = 0.94;

float fbm(vec2 uv) {
	return texture(noise, uv).r * 0.58 + texture(noise, uv * 2.31 + vec2(0.37, 0.11)).r * 0.29
		+ texture(noise, uv * 5.13 + vec2(0.71, 0.53)).r * 0.13;
}

void fragment() {
	vec2 c = 1.0 / vec2(textureSize(TEXTURE, 0));
	float e = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			e += texture(TEXTURE, UV + vec2(float(i), float(j)) * c * 0.8).r;
		}
	}
	e /= 9.0;
	vec2 drift = vec2(TIME * 0.0011, TIME * 0.0004);
	float torn = fbm(UV * 9.7 - drift * 2.0);
	float v = e + (torn - 0.5) * 0.62;
	float veil = smoothstep(0.36, 0.6, v);
	if (veil <= 0.001) {
		discard;
	}
	// billows: a cloud height field, lit from the north-west
	vec2 q = UV * 2.4 + drift;
	float h = fbm(q);
	float hs = fbm(q + vec2(0.008, 0.008));
	float lit = clamp((h - hs) * 8.0, -1.0, 1.0);
	vec3 deep = vec3(0.066, 0.164, 0.248);
	vec3 mid = vec3(0.21, 0.36, 0.485);
	vec3 col = mix(deep, mid, smoothstep(0.3, 0.72, h));
	col += vec3(0.049, 0.062, 0.065) * max(lit, 0.0);
	col *= 1.0 + min(lit, 0.0) * 0.15;
	// a pale rim where the clouds thin out
	float rim = smoothstep(0.0, 0.4, veil) * (1.0 - smoothstep(0.4, 0.95, veil));
	col = mix(col, vec3(0.59, 0.83, 0.86), rim * 0.49);
	// A few constellations in the untravelled part of the night sky.
	vec2 cell = UV*96.0;
	vec2 id = floor(cell);
	float star = fract(sin(dot(id,vec2(32.71,73.22)))*3127.63);
	vec2 coord = abs(fract(cell)-0.5);
	float r = max(0.02, fwidth(cell.x));
	float light = 1.0-smoothstep(0.023,0.052+r,length(coord));
	float crosshair = exp(-min(coord.x,coord.y)*24.0-max(coord.x,coord.y)*9.0);
	col += vec3(0.81,0.92,0.87)*step(0.955,star)*veil*(light*0.32+crosshair*0.54);
	COLOR = vec4(col, veil * alpha);
}
