// Starling Visuals: everything drawn with the world's light (except clouds), in one forward pass.
// `composite` adds the haze. The stage file defines VERTEX_SHADER or FRAGMENT_SHADER, and what it
// draws: TERRAIN, WATER, ENTITIES, PARTICLES, WEATHER or nothing (other textured things).

#include "/lib/lit.glsl"

#ifdef VERTEX_SHADER

void main() {
    litVertex();
}

#endif

#ifdef FRAGMENT_SHADER

void main() {
    /* DRAWBUFFERS:0 */
    gl_FragData[0] = litFragment();
}

#endif
