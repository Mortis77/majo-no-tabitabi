// Shared footprint of the spring simulation in systems/world/meadow_motion.gd.
// World-locked samples. Interpolate weighted ground height at the outer edge so
// upper floors don't comb the grass below. A zero radius disables the sample.
uniform sampler2D meadow_field : filter_linear, repeat_enable;
uniform vec3 meadow_box = vec3(0.0);

vec3 meadow_contact(vec2 root, float ground) {
	vec2 diff = root - meadow_box.xy;
	if (meadow_box.z <= 0.0 || dot(diff, diff) > meadow_box.z * meadow_box.z) return vec3(0.0);
	vec4 m = textureLod(meadow_field, root / 10.24, 0.0);
	float weight = 1.0 - smoothstep(0.27, 0.66, abs(m.w / max(0.0001, m.z) - ground));
	return m.xyz * weight;
}
