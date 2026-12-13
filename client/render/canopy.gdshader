// Opaque far foliage. UV.x selects bark / needles / leaves, UV.y is the
// occlusion painted into a lobe. Keep broad bands of light at subpixel scale.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "res://render/look.gdshaderinc"
#include "res://render/key_light.gdshaderinc"

uniform vec2 skyline = vec2(0.0);
varying vec3 pigment;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(base.xz, vec2(12.9898, 78.233))) * 43758.5453);
	// Beyond the middle LOD, every tree uses the same small hull. Rebuild
	// its species envelope, thinning the silhouette before it meets the sky.
	bool outer = skyline.x > 0.0;
	float kind = UV.x;
	if (outer) {
		float d = distance(CAMERA_POSITION_WORLD, base);
		float show = smoothstep(skyline.x - 212.0, skyline.x - 74.0, d)
			* (1.0 - smoothstep(skyline.y - 245.0, skyline.y, d + 67.0 * seed));
		float cy = abs(INSTANCE_CUSTOM.w);
		if (kind > 0.5) {
			bool pine = INSTANCE_CUSTOM.w < 0.0;
			kind = pine ? 1.0 : 2.0;
			// Break up the even ridge line while keeping the rooted base
			// and the existing eighteen-triangle outer envelope.
			float bias = seed - 0.5;
			if (pine) {
				VERTEX.y -= 0.48 * (1.0 - abs(VERTEX.y));
				VERTEX.xz *= 0.94 + 0.14 * bias;
			} else {
				VERTEX.y += dot(VERTEX.xz, vec2(0.39, -0.22)) * bias;
				VERTEX.xz += vec2(bias, -bias) * max(VERTEX.y, 0.0) * 0.38;
			}
			VERTEX *= INSTANCE_CUSTOM.xyz * vec3(1.13, 1.0, 1.13);
			VERTEX.y += cy;
		} else {
			VERTEX.y = mix(-0.26, cy, VERTEX.y);
		}
		VERTEX *= vec3(show, min(1.0, show * 1.32), show);
	}
	float lift = clamp(VERTEX.y * 0.13, 0.0, 1.0);
	VERTEX.xz += mv_wind.xy * mv_wind.z * lift * lift * 0.065 * sin(mv_wind.w + dot(base.xz, vec2(0.14, 0.06)));
	float leaf = step(0.5, kind);
	vec3 tint = COLOR.rgb;
	if (kind < 1.5) tint = mix(tint, vec3(0.76, 1.06, 0.77) * mv_lum(tint), 0.62);
	vec3 wood = vec3(0.136, 0.078, 0.065) * (outer ? vec3(1.0) : INSTANCE_CUSTOM.rgb);
	pigment = mix(wood, tint, leaf);
	if (mv_season.x + mv_season.y > 0.001) {
		float zone = mv_season_at(base.xz).x;
		float winter = zone * mv_season.x;
		if (kind > 1.5) {
			vec3 copper = mix(vec3(0.92, 0.67, 0.09), vec3(0.62, 0.12, 0.04), seed);
			pigment = mix(pigment, copper * (mv_lum(tint) / mv_lum(copper)), mv_season.y * zone);
			float bare = smoothstep(0.0, 0.48, winter - seed * 0.35);
			VERTEX.xz *= 1.0 - 0.82 * bare;
			pigment = mix(pigment, wood, bare);
		}
		pigment = mix(pigment, MV_SNOW, smoothstep(0.12, 0.65, NORMAL.y) * winter);
	}
	if (!outer && INSTANCE_CUSTOM.a < -0.5) pigment = vec3(0.08, 0.054, 0.05);
	float slope = 0.5 + 0.5 * sin(dot(base.xz, vec2(0.028, 0.047)) + base.y * 0.09);
	vec3 wash = mix(vec3(0.74, 0.95, 1.24), vec3(1.16, 1.06, 0.80), slope);
	// Let distant trees mass together by elevation, retaining the warm
	// exposed tops and cooler hollows as individual leaves get too small.
	float depth = smoothstep(220.0, 970.0, distance(CAMERA_POSITION_WORLD, base));
	float patch = smoothstep(-0.56, 0.67, sin(base.x * 0.031 + base.z * 0.017)
		+ 0.52 * cos(base.z * 0.048 + base.y * 0.21));
	vec3 hue = mix(vec3(0.40, 0.98, 1.02), vec3(1.12, 1.13, 0.58), patch);
	float mass = mv_lum(pigment);
	pigment = mix(pigment, hue * mass, depth * 0.51 * leaf * (1.0 - mv_season.x));
	pigment *= mix(1.0, 0.78 + 0.19 * patch, depth);
	float underside = smoothstep(-0.28, 0.64, NORMAL.y);
	vec3 planes = mix(vec3(0.74, 0.87, 1.05), vec3(1.16, 1.07, 0.88), underside);
	pigment *= mix(vec3(1.0), planes, leaf * (0.75 - 0.38 * depth));
	pigment *= UV.y * (0.9 + 0.18 * seed) * mix(vec3(1.0), wash, leaf);
}

void fragment() {
	ALBEDO = pigment;
	ROUGHNESS = 1.0;
	FOG = mv_air(VERTEX, INV_VIEW_MATRIX, CAMERA_VISIBLE_LAYERS);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	mv_key_layer = mv_key_terms(FOG, vec3(0.0));
	FOG = vec4(0.0);
#endif
	ALBEDO = mv_surface_out(ALBEDO);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = dot(NORMAL, LIGHT);
		float lit = smoothstep(-0.15, 0.22, facing);
		float band = 0.16 + 0.39 * lit + 0.45 * smoothstep(0.38, 0.78, facing);
		vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		vec3 crown = mix(vec3(0.84, 0.98, 1.15), vec3(1.13, 1.04, 0.89), lit);
		DIFFUSE_LIGHT += (mv_ambient(nw, lit * ATTENUATION, 1.0) + LIGHT_COLOR * band * ATTENUATION) * crown / PI;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		mv_composite_key(mv_key_layer, DIFFUSE_LIGHT, SPECULAR_LIGHT);
#endif
	}
}
