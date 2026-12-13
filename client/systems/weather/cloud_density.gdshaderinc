// The cloud deck's density at a world point (web render/cloudVolume.js cloudDensityFiltered at footprint 1): shared by
// the sky dome, the deck over the world
// (cloud_veil.gdshader) and the sun-column survey under it (cloud_column.gdshader). Needs render/look.gdshaderinc.

uniform sampler2D noise4 : filter_linear_mipmap, repeat_enable;
uniform sampler3D cloud3d : filter_linear, repeat_enable;
uniform vec4 cloud_shape = vec4(0.52, 0.4, 1.0, 0.0);   // threshold, sheet fraction, extinction, billow phase

const float CLOUD_DEPTH = 66.0;
// Keep cloud colours continuous across the horizon when flying above the deck.
const vec3 CLEAR_BELLY = vec3(0.193, 0.378, 0.735);
const vec3 CLEAR_CROWN = vec3(1.66, 1.73, 1.83);

float cloud_density(vec3 p) {
	float h = (p.y - mv_cloud.y) / CLOUD_DEPTH;
	if (h <= 0.0 || h >= 1.0) return 0.0;
	float weather = mv_cloud_macro_lod(noise4, p.xz, 0.0);
	vec2 adv = mv_cloud_advect(p.xz, h);
	vec3 v = vec3(adv.x, 125.0 + h * 108.0, adv.y) / 330.0;
	float billow = textureLod(cloud3d, v + vec3(0.0, cloud_shape.w * 0.3, 0.0), 0.0).r;
	float detail = textureLod(cloud3d, v * 3.13 + vec3(0.17, cloud_shape.w, 0.45), 0.0).r;
	float shape_k = mix(0.31, 0.22, cloud_shape.y);
	float ruffle = mix(0.55, 0.26, cloud_shape.y);
	float body = weather - mv_cloud.x + ruffle * (billow - 0.45) + mix(0.157, 0.105, cloud_shape.y) * (detail - 0.5);
	float d = smoothstep(mix(-0.009, -0.022, cloud_shape.y), mix(0.081, 0.115, cloud_shape.y), body - shape_k * h * h);
	return d * smoothstep(0.0, 0.15, h) * (1.0 - smoothstep(0.8, 1.0, h)) * cloud_shape.z;
}

// The same field with the billows and their detail at their mean, the edge widened by their spread: the deck as seen
// from afar. Long steps use it for both the light and density samples.
float cloud_density_mean(vec3 p) {
	float h = (p.y - mv_cloud.y) / CLOUD_DEPTH;
	if (h <= 0.0 || h >= 1.0) return 0.0;
	float ruffle = mix(0.55, 0.26, cloud_shape.y);
	float body = mv_cloud_macro_lod(noise4, p.xz, 0.0) - mv_cloud.x - mix(0.31, 0.22, cloud_shape.y) * h * h;
	float edge = mix(0.216, 0.3, cloud_shape.y) * ruffle;
	float d = smoothstep(-0.022 - edge, 0.115 + edge, body);
	return d * smoothstep(0.0, 0.15, h) * (1.0 - smoothstep(0.8, 1.0, h)) * cloud_shape.z;
}
