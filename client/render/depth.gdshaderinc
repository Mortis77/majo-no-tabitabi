// Texture depth is in [0, 1] for both backends. Inverse projection expects GL clip Z on WebGL.
float mv_clip_depth(float sample_z) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return 2.0 * sample_z - 1.0;
#else
	return sample_z;
#endif
}
