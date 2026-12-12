// The world height texture is in metres. Use the same square in every
// map tile, including the high resolution pages loaded after a zoom.
shader_type canvas_item;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec2 corner;
uniform float span;
uniform float zoom;
varying vec2 atlas;
void vertex() {
	atlas = (VERTEX - corner) / max(span,1.0);
}
void fragment(){
	vec3 p = COLOR.rgb;
	float h = texture(relief,atlas).r;
	float land = smoothstep(0.0, 2.5, h);
	float green = smoothstep(0.015,0.19,p.g-p.b)*land;
	float blue = smoothstep(0.0,0.22,p.b-p.r);
	vec3 sea = mix(vec3(0.10,0.27,0.39),vec3(0.45,0.86,0.81),smoothstep(0.25,0.81,p.g));
	vec3 low = mix(vec3(0.13,0.32,0.32),vec3(0.73,0.85,0.49),smoothstep(0.21,0.75,p.g));
	vec3 high = mix(vec3(0.41,0.57,0.48),vec3(0.98,0.82,0.56),smoothstep(0.23,0.78,p.g));
	vec3 pigment = mix(low, high, smoothstep(43.,136.,h));
	p = mix(p, pigment, green*0.75);
	p = mix(p,sea,blue*0.7);
	float unit = mix(32.,16.,step(2.35,zoom));
	float elev = h/unit;
	float g = fwidth(elev);
	float stroke = 1.0 - smoothstep(g*0.16,g*0.96+0.001,abs(fract(elev+0.5)-0.5));
	float ink = land * stroke * (1.0-smoothstep(0.27,0.65,g)) * smoothstep(0.001,0.016,g);
	p = mix(p,vec3(0.15,0.27,0.25),ink*(0.19+0.14*smoothstep(1.0,5.0,zoom)));
	COLOR.rgb=p;
}
