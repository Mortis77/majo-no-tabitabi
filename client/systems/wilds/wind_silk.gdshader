shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;
#include "res://render/look.gdshaderinc"
uniform bool sail = false;
varying vec3 paint;
varying float lit;
void vertex(){
	vec3 p = VERTEX;
	float k = UV.x;
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = mv_wind.w + dot(root.xz,vec2(0.1,0.072));
	float bend = sin(t*1.3+p.z*0.21);
	if(k>0.5 && k<1.5){
		float tail = UV.y;
		p.x += sin(t*2.7-tail*6.2)*tail*(0.27+0.042*abs(p.z));
		p.y += cos(t*3.2-tail*6.5)*tail*0.29;
	}
	if(sail){
		// Hold a readable silhouette above distant foliage. Anchor the
		// mast, with the lift eased away on approach, including in mirrors.
		float far_air = smoothstep(72.0, 370.0, length(root - CAMERA_POSITION_WORLD));
		p.x *= 1.0 + 0.5 * far_air;
		p.y *= 1.0 + 0.45 * far_air;
		p.y += min(0.96,abs(p.x)*0.073)*bend + sin(0.77*t)*1.34;
		p.x += 0.32*sin(t+0.1*p.y);
		p.xz = mat2(vec2(cos(0.27*sin(t*0.5)),sin(0.27*sin(t*0.5))),vec2(-sin(0.27*sin(t*0.5)),cos(0.27*sin(t*0.5))))*p.xz;
	}
	if(k>7.5 && k<8.5){
		p.y += UV.y * sin(t*5.4+p.z*0.22);
	}
	VERTEX=p;
	paint=COLOR.rgb;
	lit= (k>1.5 && k<2.5) || k>8.5 ? 1.0 : (k>6.5 || (k>0.5 && k<1.5) ? 0.48 : 0.0);
}
void fragment(){
	if (mv_near_cut(VERTEX, FRAGCOORD.xy, mv_near.y)) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = mv_surface_out(paint);
	EMISSION = mv_surface_out(paint*(0.21+lit*(0.45+0.6*mv_sky.z)));
	vec4 air = mv_air(VERTEX, INV_VIEW_MATRIX, CAMERA_VISIBLE_LAYERS);
	if (sail) {
		float far_air = smoothstep(85.0, 350.0, length(VERTEX));
		air.a *= 1.0 - far_air * 0.38;
		EMISSION += paint * far_air * 0.29;
	}
	FOG=air;
}
void light(){
	float k = abs(dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * (0.4 + 0.6*smoothstep(0.24,0.61,k))*ATTENUATION/PI;
}
