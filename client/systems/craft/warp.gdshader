shader_type canvas_item;
// Local inward ripples and a small chromatic echo, behind the HUD.
// Use the original screen level, with no mip chain or off-screen reads.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(0.5);
uniform float radius = 0.2;
uniform float strength = 0.0;
uniform float phase = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 ratio = vec2(aspect, 1.0);
	vec2 d = (SCREEN_UV - center) * ratio;
	float r = length(d);
	vec2 dir = d / max(r, 0.0001);
	float x = r / max(radius, 0.001);
	float env = (1.0 - smoothstep(0.75, 1.75, x)) * smoothstep(0.04, 0.42, x) * strength;
	float wave = sin(x * 15.0 + phase * 28.0);
	float sweep = 1.0 - smoothstep(0.0, 0.15, abs(x - 1.38 * (1.0 - phase)));
	vec2 shift = dir * env / ratio;
	vec2 uv = SCREEN_UV + shift * (wave * 0.0024 + sweep * 0.002);
	vec3 c = texture(screen_tex, uv).rgb;
	c.r = texture(screen_tex, uv + shift * 0.0016).r;
	c.b = texture(screen_tex, uv - shift * 0.0016).b;
	float y = dot(c, vec3(0.2126,0.7152,0.0722));
	vec3 ink = mix(c, vec3(y), 0.44) * vec3(0.49,0.65,0.94) + vec3(0.012,0.026,0.08);
	float preserve = 1.0 - 0.87 * smoothstep(0.60, 0.86, max(c.r, c.g));
	COLOR = vec4(mix(c, ink + sweep * vec3(0.06,0.12,0.17), env * preserve), 1.0);
}
