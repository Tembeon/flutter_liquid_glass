// Drawn by nothing: its uniform names the backend it was compiled for, which
// Flutter GPU does not say (_GpuBackend).
#if defined(IMPELLER_TARGET_METAL)
#define BACKEND uMetal
#elif defined(IMPELLER_TARGET_VULKAN)
#define BACKEND uVulkan
#elif defined(IMPELLER_TARGET_OPENGLES) || defined(IMPELLER_TARGET_OPENGL)
#define BACKEND uOpenGLES
#else
#define BACKEND uUnknown
#endif

uniform Backend {
    vec4 BACKEND;
}
backend;

layout(location = 0) out vec4 fragColor;

void main() {
    fragColor = backend.BACKEND;
}
