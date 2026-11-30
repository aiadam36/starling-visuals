// Starling Visuals: clouds, lit like the world and marked in colortex1 so `composite` does not
// clip them at the terrain render distance `far`.

#ifndef CLOUDS
    #define CLOUDS
#endif

#include "/lib/lit.glsl"

#ifdef VERTEX_SHADER

void main() {
    litVertex();
}

#endif

#ifdef FRAGMENT_SHADER

void main() {
    /* DRAWBUFFERS:01 */
    gl_FragData[0] = litFragment();
    gl_FragData[1] = vec4(1.0);
}

#endif
