// Granite and sedimentary stone in the small countryside set pieces.
// World projection is shared by the original outcrops and their new skirts.
vec3 country_rock(vec3 p, vec3 n, float d, vec3 tint) {
	float clarity = 1.0 - smoothstep(86.0, 213.0, d);
	vec2 uv = vec2(p.x * 0.79 + p.z * 0.53, p.z * 0.78 - p.x * 0.65);
	float dip = 0.14 * sin(uv.x * 0.93) + 0.13 * cos(uv.y * 1.26) + p.x * 0.051;
	float bed = (p.y + dip) * 0.66;
	float lip = smoothstep(0.28, 0.38, fract(bed)) - smoothstep(0.38, 0.46, fract(bed));
	float shade = 1.0 - smoothstep(0.01, 0.08, abs(fract(bed) - 0.24));
	float face = sin(uv.x * 1.69 + 0.11 * p.y) + 0.62 * cos(uv.y * 1.93 - 0.34 * p.y);
	float crack = 1.0 - smoothstep(0.01, 0.058, abs(face + 0.28 * sin(p.y * 1.9 + uv.x)));
	float joint = crack * smoothstep(-0.6, 0.58, sin(uv.y + p.y * 0.81));
	float relief = 0.14 * lip - 0.23 * shade - 0.31 * joint;
	float wet = 1.0 - smoothstep(2.5, 9.7, length(vec2(p.x + 300.0, p.z + 760.0) * vec2(0.92, 0.6)));
	vec3 blue = vec3(0.46, 0.59, 0.71);
	vec3 c = tint * mix(blue, vec3(1.04, 0.96, 0.87), smoothstep(-0.6, 0.78, n.y + 0.29 * face + 0.11));
	c *= (1.0 + relief * clarity) * mix(vec3(1.0), vec3(0.46, 0.72, 0.81), wet);
	float patch = sin(uv.x * 2.03 + p.y) + 0.57 * cos(uv.y * 3.9 + p.y * 0.62) + 0.32 * sin(uv.x * 8.51 + uv.y * 7.5);
	float lichens = smoothstep(0.62, 1.27, patch + 0.36 * wet) * smoothstep(-0.28, 0.76, n.y + 0.12 * face);
	vec3 moss = mix(vec3(0.054, 0.155, 0.114), vec3(0.28, 0.423, 0.069), clamp(n.y, 0.0, 1.0));
	return mix(c, moss, lichens * (0.48 + clarity * 0.42));
}
