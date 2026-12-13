// Spellstone. Object-space sediment strata rise with the pillar as it lifts.
// The gilt inlay turns violet only during the actual lightning-rod reaction.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://render/look.gdshaderinc"
#include "res://render/local.gdshaderinc"
MV_LOCAL vec2 life = vec2(1.0,0.0);
varying vec3 local_p;
varying vec3 mineral;

void vertex(){
	local_p = VERTEX;
	mineral = COLOR.rgb;
}

void fragment(){
	vec2 q = local_p.xz;
	float y = local_p.y;
	float r = length(q);
	float turn = atan(q.y,q.x+0.00001);
	float facet = abs(fract(turn * 1.432394 + 0.5) - 0.5);
	float rim = smoothstep(0.97,1.01,y);
	float h = mix(y,1.0+(0.69-r)*0.36,rim);
	float tilt = dot(q,vec2(0.099,0.064)) + 0.029 * sin(turn*4.0+3.7*h);
	float strata = 6.0 * (h + tilt) + 0.11 * sin(h*21.0+q.x*4.0);
	float band = smoothstep(0.29,0.36,fract(strata))*0.32 + 0.68;
	float seam = abs(fract(strata + 0.52)-0.5);
	float joint = 1.0 - smoothstep(0.019,0.026 + fwidth(strata),seam);
	vec3 base = mix(vec3(0.104,0.086,0.109),mineral*mineral,0.75);
	base *= band * (1.0 - joint*0.48) * (1.0 - 0.22*facet);
	float line = abs(abs(h-0.74) + facet*0.33 - 0.149);
	float edge = 0.006 + min(0.029,fwidth(line));
	float wire = 1.0 - smoothstep(0.005,edge,line);
	float enamel = 1.0 - smoothstep(0.018,edge+0.018,abs(h-0.74) + facet*0.245);
	float rimline = 1.0 - smoothstep(0.004,edge,abs(h-0.92));
	float inlay = max(rimline,max(enamel,wire));
	vec3 gold = mix(vec3(1.0,0.49,0.069),vec3(0.53,0.18,1.0),life.y);
	ALBEDO = mv_surface_out(mix(base,gold,inlay));
	float strike = exp(-19.0*abs(h-fract(life.x*1.9)));
	float glow = 1.6*(1.0-smoothstep(0.28,1.35,life.x)) + life.y*(0.69+1.9*strike);
	EMISSION = mv_surface_out(base*0.21 + gold*inlay*(0.58+glow));
	FOG = mv_air(VERTEX,INV_VIEW_MATRIX,CAMERA_VISIBLE_LAYERS);
}
