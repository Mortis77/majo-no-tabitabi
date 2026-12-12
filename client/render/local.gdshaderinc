// WebGL may expose just 16 KiB for the whole instance uniform buffer, shared by
// every character and effect. Use the same shader code with per-draw materials there.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define MV_LOCAL uniform
#else
#define MV_LOCAL instance uniform
#endif
