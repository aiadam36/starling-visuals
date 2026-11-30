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
    vec4 cloud = litFragment();

    // Write pure cloud RGB to colortex0 (opaque write avoids blending against colortex0's clear
    // colour before `composite` draws the sky) and pass cloud alpha via colortex1.
    /* DRAWBUFFERS:01 */
    gl_FragData[0] = vec4(cloud.rgb, 1.0);
    gl_FragData[1] = vec4(cloud.a, 0.0, 0.0, 1.0);
}

#endif
