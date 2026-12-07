// Starling Visuals: the sky and the air. Pixels at the far plane get the sky, the sun and the other
// bodies (colortex2: stars and moon over black) in place of the game's own sky; the others the haze
// they are seen through, thicker low down, and past most of the render distance the sky itself.
// The alpha is how much of the sky shows there, which `final` follows to the sun for its rays.

#include "/lib/common.glsl"

/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA8;
const bool colortex1Clear = true;
const int colortex2Format = RGBA8;
const bool colortex2Clear = true;
*/

uniform mat4 gbufferProjectionInverse;
uniform vec3 cameraPosition;
uniform ivec2 eyeBrightnessSmooth;

// The haze is FOG_DENSITY thick at sea level and thins by e every FOG_HEIGHT blocks above it.
const float FOG_FLOOR = 63.0;
const float FOG_HEIGHT = 40.0;

#ifdef VERTEX_SHADER

noperspective out vec2 texcoord;
noperspective out vec3 vWorldRay;
#if !defined(STARLING_NETHER) && !defined(STARLING_END)
flat out vec3 vSunDir;
flat out vec3 vSunCol;
flat out vec3 vMoonCol;
flat out vec3 vZenith;
flat out vec3 vRim;
flat out vec3 vWaterFogCol;
flat out float vDay;
flat out float vLowSun;
flat out float vMoonFade;
flat out float vHazeDensity;
flat out float vHazeE0;
flat out float vEyeSkyScale;
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    gl_Position = ftransform();
    vec4 viewCorner = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, -1.0, 1.0);
    vec3 viewRay = viewCorner.xyz / -viewCorner.z;
    vWorldRay = mat3(gbufferModelViewInverse) * viewRay;
#if !defined(STARLING_NETHER) && !defined(STARLING_END)
    SkyState st = makeSkyState(sunDir());
    vSunDir = st.s;
    vSunCol = st.sunCol;
    vMoonCol = st.moonCol;
    vZenith = st.zenith;
    vRim = st.rim;
    vDay = st.day;
    vLowSun = st.lowSun;
    vWaterFogCol = vec3(0.02, 0.11, 0.15) * (0.15 + 0.85 * st.day);
    vMoonFade = smoothstep(0.04, -0.06, st.s.y);
    float hazeLowSun = 1.0 - smoothstep(0.0, 0.35, abs(st.s.y));
    vHazeDensity = FOG_DENSITY * 0.003 * (1.0 + 0.5 * hazeLowSun + 4.0 * rainStrength);
    vHazeE0 = exp(-(cameraPosition.y - FOG_FLOOR) / FOG_HEIGHT);
    float eyeSky = float(eyeBrightnessSmooth.y) / 240.0;
    vEyeSkyScale = mix(0.05, 1.0, eyeSky * eyeSky);
#endif
}

#endif

#ifdef FRAGMENT_SHADER

noperspective in vec2 texcoord;
noperspective in vec3 vWorldRay;
#if !defined(STARLING_NETHER) && !defined(STARLING_END)
flat in vec3 vSunDir;
flat in vec3 vSunCol;
flat in vec3 vMoonCol;
flat in vec3 vZenith;
flat in vec3 vRim;
flat in vec3 vWaterFogCol;
flat in float vDay;
flat in float vLowSun;
flat in float vMoonFade;
flat in float vHazeDensity;
flat in float vHazeE0;
flat in float vEyeSkyScale;
#endif

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D depthtex0;
#if defined(STARLING_NETHER) || defined(STARLING_END)
uniform vec3 fogColor;
uniform float fogStart;
uniform float fogEnd;
#endif

#if !defined(STARLING_NETHER) && !defined(STARLING_END)
SkyState frameSkyState() {
    SkyState st;
    st.s = vSunDir;
    st.sunCol = vSunCol;
    st.moonCol = vMoonCol;
    st.day = vDay;
    st.lowSun = vLowSun;
    st.zenith = vZenith;
    st.rim = vRim;
    return st;
}

// How much haze a ray `rel` long crosses: thicker at dawn and dusk and in rain, and no more
// than twice sea level's deep underground.
float hazeDepth(vec3 rel) {
    float k = -rel.y / FOG_HEIGHT;
    // The mean of exp(-(y - FOG_FLOOR) / FOG_HEIGHT) along the ray.
    float mean = abs(k) > 1e-3 ? vHazeE0 * (exp(k) - 1.0) / k : vHazeE0;
    return vHazeDensity * min(mean, 2.0) * length(rel);
}

// The light the haze along `d` sends to the eye: the sky's near the horizon (looking down at a
// valley, the sunlit air is as bright as the horizon), dark where the eye has no sky above.
vec3 hazeLight(vec3 d, SkyState st) {
    vec3 level = normalize(vec3(d.x, max(d.y, 0.0) + 0.001, d.z));
    return skyRadianceWith(level, st) * vEyeSkyScale;
}

// The Overworld sky along `dir` with the sun, moon, and colortex2 bodies (stars).
vec3 overworldSky(vec3 dir, SkyState st) {
    float sunDisk = smoothstep(0.99895, 0.99935, dot(dir, st.s)) * (1.0 - rainStrength);
    float moonDisk = smoothstep(0.99895, 0.99935, dot(dir, -st.s)) * (1.0 - rainStrength);
    vec3 moonColor = vec3(1.8, 2.0, 2.4) * vMoonFade;
    return skyRadianceWith(dir, st) + st.sunCol * sunDisk * 8.0 + moonColor * moonDisk + texture2D(colortex2, texcoord).rgb;
}
#endif

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    float sky = 1.0;
    if (depth >= 1.0) {
        vec3 dir = normalize(vWorldRay);
        // Nether and End have no sun disk, stars, or Overworld sky model.
#if defined(STARLING_NETHER) || defined(STARLING_END)
        color = toLinear(fogColor);
        sky = 0.0;
#else
        color = isEyeInWater == 1 ? vWaterFogCol : overworldSky(dir, frameSkyState());
#endif
    } else {
        float ndcZ = depth * 2.0 - 1.0;
        vec2 zw = gbufferProjectionInverse[2].zw * ndcZ + gbufferProjectionInverse[3].zw;
        float viewDistZ = -zw.x / zw.y;
        vec3 rel = gbufferModelViewInverse[3].xyz + vWorldRay * viewDistZ;
        float dist = length(rel);
        vec3 dir = rel / max(dist, 1e-4);
        if (isEyeInWater == 1) {
#if defined(STARLING_NETHER) || defined(STARLING_END)
            vec3 water = vec3(0.02, 0.11, 0.15) * (0.15 + 0.85 * daylight(sunDir()));
#else
            vec3 water = vWaterFogCol;
#endif
            color = mix(color, water, 1.0 - exp(-dist * 0.07));
        } else if (isEyeInWater == 2) {
            color = mix(color, vec3(0.9, 0.25, 0.02), 1.0 - exp(-dist * 0.8));
        } else if (isEyeInWater == 3) {
            color = mix(color, vec3(0.55, 0.62, 0.70), 1.0 - exp(-dist * 0.6));
        } else {
#if defined(STARLING_NETHER) || defined(STARLING_END)
            // Nether and End use vanilla's dimension fog colour and range (fallback if unset).
            float endDist = fogEnd > fogStart ? fogEnd : far;
            float startDist = fogEnd > fogStart ? fogStart : far * 0.25;
            float haze = smoothstep(startDist, endDist, dist);
            color = mix(color, toLinear(fogColor), haze);
            sky = 0.0;
#else
            SkyState st = frameSkyState();
            float cloudAlpha = texture2D(colortex1, texcoord).r;
            if (vHazeDensity > 0.0) {
                float haze = 1.0 - exp(-hazeDepth(rel));
                color = mix(color, hazeLight(dir, st), haze);
            }
            if (cloudAlpha > 0.01) {
                float edge = smoothstep(max(far * 2.0, 256.0), max(far * 3.5, 448.0), length(rel.xz));
                float cloudVis = cloudAlpha * (1.0 - edge);
                color = mix(overworldSky(dir, st), color, cloudVis);
                sky = 1.0 - cloudVis;
            } else {
                // The world's edge fades into the sky behind it.
                float edge = smoothstep(far * 0.7, far, length(rel.xz));
                color = mix(color, skyRadianceWith(dir, st), edge);
                sky = edge * edge;
            }
#endif
        }
    }

    /* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(color, isEyeInWater == 0 ? sky : 0.0);
}

#endif
