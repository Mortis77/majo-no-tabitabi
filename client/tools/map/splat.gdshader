// tools/map/bake.gd: one soft dome per plant, added into a float buffer. INSTANCE_CUSTOM = colour (linear rgb), weight.
// The additive blend multiplies by the source alpha (rgb and alpha alike), so the dome writes sqrt(w): the buffer then
// sums colour · w in rgb and w in alpha (bake.gd checks this on its first splat).
shader_type canvas_item;
render_mode blend_add, unshaded;

varying vec4 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r2 = dot(q, q);
	float w = r2 < 1.0 ? sqrt(1.0 - r2) : 0.0;
	w *= v_c.a;
	float s = sqrt(w);
	COLOR = vec4(v_c.rgb * s, s);
}
