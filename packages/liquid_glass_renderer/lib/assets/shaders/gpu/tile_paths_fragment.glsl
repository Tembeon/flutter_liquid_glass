// tile_shapes_fragment.glsl for strips a path reaches: the paths among their
// shapes are read from [uPathFields], which holds the fields of a draw's paths
// side by side (sdf.glsl, getPathSample), and fuse as the others do.

precision highp float;

uniform sampler2D uPathFields;

#define SHAPE_PATHS
#include "tile_shapes_fragment.glsl"
