// Starling Visuals: textured sky bodies other than the sun and moon (such as custom skyboxes), in
// colortex2. Both the sun and moon are drawn as procedural disks by `composite`.

#include "/lib/common.glsl"

#ifdef VERTEX_SHADER

out vec2 texcoord;
out vec4 glcolor;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    gl_Position = ftransform();
}

#endif

#ifdef FRAGMENT_SHADER

in vec2 texcoord;
in vec4 glcolor;

uniform sampler2D gtexture;
uniform int renderStage;

void main() {
    if (renderStage == MC_RENDER_STAGE_SUN || renderStage == MC_RENDER_STAGE_MOON) discard;
    vec4 body = texture2D(gtexture, texcoord) * glcolor;

    /* DRAWBUFFERS:2 */
    gl_FragData[0] = vec4(toLinear(body.rgb) * 1.2 * (1.0 - rainStrength), body.a);
}

#endif
