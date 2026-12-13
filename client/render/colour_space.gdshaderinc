// Our palettes, geometry colours and custom light() functions work in linear light.
// Godot Compatibility supplies sRGB source_color inputs, decodes ALBEDO / EMISSION
// after fragment(), and writes a display-encoded colour buffer. Forward+ with an
// HDR viewport keeps all three boundaries linear. Never convert masks or alpha.
vec3 mv_linear_input(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(c / 12.92, pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), step(vec3(0.04045), c));
#else
	return c;
#endif
}

vec4 mv_colour_sample(vec4 c) {
	return vec4(mv_linear_input(c.rgb), c.a);
}

vec3 mv_surface_out(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = max(c, vec3(0.0));
	return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
#else
	return c;
#endif
}
