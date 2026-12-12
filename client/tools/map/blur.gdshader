// tools/map/bake.gd: one direction of a gaussian blur (the land mask → nearness to the shore for the shallows),
// or the land mask itself (mode 0: ground above the sea from the data texture).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D src : filter_linear, repeat_disable;
uniform int mode = 0;            // 0 land mask, 1 blur
uniform vec2 dir = vec2(1.0, 0.0);
uniform float sigma = 10.0;      // px

void fragment() {
	if (mode == 0) {
		float h = texture(src, UV).r;
		COLOR = vec4(vec3(smoothstep(-0.25, 0.25, h)), 1.0);
	} else {
		vec2 px = dir / vec2(textureSize(src, 0));
		float acc = 0.0;
		float wsum = 0.0;
		for (int i = -32; i <= 32; i++) {
			float x = float(i);
			float w = exp(-0.5 * x * x / (sigma * sigma));
			acc += texture(src, UV + px * x).r * w;
			wsum += w;
		}
		COLOR = vec4(vec3(acc / wsum), 1.0);
	}
}
