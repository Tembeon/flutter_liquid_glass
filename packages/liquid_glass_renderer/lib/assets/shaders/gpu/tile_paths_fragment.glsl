// tile_shapes_fragment.glsl for strips a path reaches, or a squircle whose left
// corners differ from its right ones: both are read from [uPathFields], which
// holds the fields and the quadrants of a draw's side by side (sdf.glsl,
// getPathSample and getCornersSample), and fuse as the others do.

precision highp float;

uniform sampler2D uPathFields;

#define SHAPE_PATHS
#include "tile_shapes_fragment.glsl"
