// Generated from lib/src/painting/shader_constants.dart by
// test/shader_constants_test.dart: do not edit.

#ifndef SHADER_CONSTANTS_GLSL
#define SHADER_CONSTANTS_GLSL

#define GEOMETRY_MAX_SHAPES 16
#define SHAPE_INDEX_MASK 15
const float kFarOutside = -4096.0;
#define SHAPE_SQUIRCLE 1.0
#define SHAPE_ELLIPSE 2.0
#define SHAPE_ROUNDED_RECTANGLE 3.0
#define SHAPE_SQUIRCLE_PAIR 4.0
#define SHAPE_PATH 5.0
#define SHAPE_SQUIRCLE_CORNERS 6.0

#define ATLAS_TILE_SIZE 16.0
#define RAMP_FILL 128.0
#define RAMP_RUN 64.0
#define MEMBER_STARTS_GROUP 16.0
#define MEMBER_NONE 32.0

#define SHAPE_ROW_VEC4S 3
#define SHAPE_PRIMITIVE 0
#define SHAPE_INVERSE_BASIS 1
#define SHAPE_PLACEMENT 2
#define SQUIRCLE_ROW_VEC4S 3
#define SQUIRCLE_DEGREES_AND_SPANS 0
#define SQUIRCLE_CIRCLE_CENTERS 1
#define SQUIRCLE_AXES_AND_RADII 2
#define PATH_ROW_VEC4S 3
#define PATH_GRID 0
#define PATH_NODES 1
#define PATH_BODY 2
#define QUADRANT_PLACE 3
const float kOpticalCornerRadiusScale = 1.5;
const float kRimLineBias = 0.0;
const float kSmoothUnionDepth = 0.25;

const float kGlintBleed = 0.21;
const float kGlintBleedReach = 4.0;
const float kGlintPeak = 0.252;
const float kGlintLuminance = 1.6;
const float kGlintVibrancy = 2.85;
const float kFittedBevel = 0.5;
const float kFittedShift = 1.0;
const float kClearBevel = 0.72;
const float kClearShift = 1.3;
const float kDispersionSpread = 0.5;
const float kFrostEightMost = 2.8;
#define LATTICE_MOST_PAIRS 8
#define LATTICE_SQUARE_PAIRS 3
#define FROST_EIGHT_TAPS(TAP) TAP(0.57756, 0.07822) TAP(-0.47558, 0.52471) TAP(0.28084, -0.68898) TAP(0.88703, 0.83478) TAP(-1.40896, -0.02704) TAP(1.76859, -0.72258) TAP(-0.55604, 1.73599) TAP(-1.07344, -1.73508)
#define FROST_SIXTEEN_TAPS(TAP) TAP(0.32654, 0.08916) TAP(-0.30969, 0.35078) TAP(0.08298, -0.46164) TAP(0.54091, 0.6175) TAP(-0.85219, -0.07842) TAP(0.8931, -0.35511) TAP(-0.21762, 0.99597) TAP(-0.56613, -0.87172) TAP(1.34953, 0.51487) TAP(-1.32185, 0.5195) TAP(0.69254, -1.13894) TAP(0.62771, 1.52072) TAP(-1.66665, -0.78843) TAP(2.13131, -0.2444) TAP(-1.29171, 1.70714) TAP(-0.41878, -2.37698)
const float kFakeBoxDepth = 6.0;
const float kFakeFieldInside = 24.0;
const float kFakeFieldOutside = 8.0;
const float kFakeFieldShareFloor = 128.0;
#define LEVEL_MOST_PAIRS 64
#define LEVEL_MOST_DEEP 6
const float kBilinearTapVariance = 0.16666666666666666;
const float kCopyPixelBoxVariance = 0.08333333333333333;
const float kCoarseSourceLevel = 2.0;
const float kLevelRing = 1.0;
const float kLevelSpanScale = 1.2000000000000002;
const float kLevelReach = 2.0;
const float kLevelSourceTent = 10.666666666666666;
const float kLevelSourceSpan = 12.8;
const float kLevelSpanKnee = 76.8;
const vec3 kFrostEase = vec3(1.0, 3.0, 6.0);
const float kBandFadeMask = 0.03;
const vec3 LUMA_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
const float kFaceChromaLift = 0.3;
const float kRecipeHeadroom = 1.2;
const vec3 kPartingMirror = vec3(-0.258819, 0.965926, 0.258819);
const vec3 kPartingSide = vec3(0.16666666666666666, 0.3333333333333333, 0.5);
const vec3 kPartingMiddle = vec3(0.3333333333333333, 0.2222222222222222, 0.1111111111111111);
#define COLOR_MODEL_SLOTS 3
vec4 colorModelWeightsOf(float code) {
    return vec4(equal(vec4(code), vec4(0.0, 1.0, 2.0, 3.0)));
}
const float kLookModelStride = 2.0;
const vec2 kLightDirection = vec2(0.0, 1.0);
const float kGlintWidth = 1.2;
const float kGlintOppositeStrength = 1.0;
const float kBevelShadowDepth = 16.0;
const float kBevelShadowOffset = 6.0;
const float kBevelShadowDirectionality = 0.5;
const float kLeastBevelShadowStrength = 0.001;

#endif
