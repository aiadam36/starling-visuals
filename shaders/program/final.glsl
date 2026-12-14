// Starling Visuals: the lens. Bloom from colortex0's mipmaps (the scene at ever smaller sizes,
// which the game makes before this pass), the sun's rays from where the sky shows on the way to it
// (their alpha, at a small size: soft without many samples), then the film curve.

#include "/lib/common.glsl"

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform float viewWidth;
uniform float viewHeight;
#ifdef MOTION_BLUR
uniform mat4 gbufferPreviousProjection;
uniform mat4 gbufferPreviousModelView;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float frameTime;
#endif

#if defined(DOF) || defined(MOTION_BLUR)
float linearDepth(float depth) {
    if (depth >= 1.0) return far;
    float ndcZ = depth * 2.0 - 1.0;
    vec2 zw = gbufferProjectionInverse[2].zw * ndcZ + gbufferProjectionInverse[3].zw;
    return -zw.x / zw.y;
}
#endif

#ifdef VERTEX_SHADER

noperspective out vec2 texcoord;
flat out float vLodBase;
flat out vec2 vInvViewSize;
#ifdef DOF
flat out vec2 vRefPixel;
#endif
#ifdef MOTION_BLUR
flat out mat4 vReprojMatrix;
flat out float vMotionScale;
#endif
#if defined(GODRAYS) && !defined(STARLING_NETHER) && !defined(STARLING_END)
noperspective out vec3 vViewRay;
flat out vec2 vLightUv;
flat out vec3 vLightViewDir;
flat out vec3 vRayColor;
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    gl_Position = ftransform();
    vLodBase = log2(viewHeight / 540.0);
    vInvViewSize = 1.0 / vec2(viewWidth, viewHeight);
#ifdef DOF
    vRefPixel = vInvViewSize * (viewHeight / 540.0);
#endif
#ifdef MOTION_BLUR
    vec3 camDelta = cameraPosition - previousCameraPosition;
    mat4 camTrans = mat4(
        1.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        camDelta.x, camDelta.y, camDelta.z, 1.0
    );
    vReprojMatrix = gbufferPreviousProjection * gbufferPreviousModelView * camTrans * gbufferModelViewInverse * gbufferProjectionInverse;
    mat4 rotDelta = vReprojMatrix - mat4(1.0);
    bool moved = dot(camDelta, camDelta) > 1e-8
        || dot(rotDelta[0], rotDelta[0]) + dot(rotDelta[1], rotDelta[1]) + dot(rotDelta[2], rotDelta[2]) > 1e-7;
    vMotionScale = moved ? clamp((1.0 / 60.0) / max(frameTime, 1e-4), 0.25, 2.0) * MOTION_BLUR_STRENGTH * 0.5 : 0.0;
#endif
#if defined(GODRAYS) && !defined(STARLING_NETHER) && !defined(STARLING_END)
    vec4 viewCorner = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, -1.0, 1.0);
    vViewRay = viewCorner.xyz / viewCorner.w;
    vec4 clip = gbufferProjection * vec4(shadowLightPosition, 1.0);
    vLightViewDir = normalize(shadowLightPosition);
    if (clip.w > 0.0) {
        vLightUv = clip.xy / clip.w * 0.5 + 0.5;
        vec3 s = sunDir();
        float lowSun = 1.0 - smoothstep(0.0, 0.35, abs(s.y));
        float air = 0.25 + 0.75 * lowSun + rainStrength;
        vRayColor = (sunlight(s) + moonlight(s) * 3.0) * air * GODRAYS_STRENGTH * 0.6;
    } else {
        vLightUv = vec2(0.0);
        vRayColor = vec3(0.0);
    }
#endif
}

#endif

#ifdef FRAGMENT_SHADER

#if defined BLOOM || defined GODRAYS || defined DOF || defined MOTION_BLUR
const bool colortex0MipmapEnabled = true;
#endif

#ifdef DOF
const float centerDepthSmoothHalflife = 0.5;
#endif

noperspective in vec2 texcoord;
flat in float vLodBase;
flat in vec2 vInvViewSize;
#ifdef DOF
flat in vec2 vRefPixel;
#endif
#ifdef MOTION_BLUR
flat in mat4 vReprojMatrix;
flat in float vMotionScale;
#endif
#if defined(GODRAYS) && !defined(STARLING_NETHER) && !defined(STARLING_END)
noperspective in vec3 vViewRay;
flat in vec2 vLightUv;
flat in vec3 vLightViewDir;
flat in vec3 vRayColor;
#endif

uniform sampler2D colortex0;
#if defined(DOF) || defined(MOTION_BLUR)
uniform sampler2D depthtex0;
#endif
#ifdef DOF
uniform float centerDepthSmooth;
#endif

// The mip level that blurs as much as level `level` would on a screen 540 pixels high, so that
// the glow keeps its size whatever the resolution.
float screenLod(float level) {
    return max(level + vLodBase, 0.0);
}

// The scene blurred over a few sizes: 4-tap tent on the sharper lower mips, 1 bilinear tap on
// the coarser higher mips.
vec3 bloomAt(vec2 uv) {
    vec3 sum = vec3(0.0);
    for (int i = 1; i <= BLOOM_LEVELS; i++) {
        float lod = screenLod(float(i));
        if (i <= 2) {
            vec2 texel = exp2(lod) * vInvViewSize;
            sum += 0.25 * (
                textureLod(colortex0, uv + texel * vec2(0.7, 0.7), lod).rgb
                + textureLod(colortex0, uv + texel * vec2(-0.7, 0.7), lod).rgb
                + textureLod(colortex0, uv + texel * vec2(0.7, -0.7), lod).rgb
                + textureLod(colortex0, uv + texel * vec2(-0.7, -0.7), lod).rgb);
        } else {
            sum += textureLod(colortex0, uv, lod).rgb;
        }
    }
    return sum / float(BLOOM_LEVELS);
}

#if defined(GODRAYS) && !defined(STARLING_NETHER) && !defined(STARLING_END)
// The light scattered toward the eye along this pixel's ray by the air between it and the sun or
// moon: how much sky shows on the way to it on screen, in the light's colour, strongest looking
// toward it and when it is low.
vec3 raysAt(vec2 uv) {
    if (dot(vRayColor, vec3(1.0)) <= 0.0) return vec3(0.0);
    float toward = max(dot(normalize(vViewRay), vLightViewDir), 0.0);
    float forward = pow8(toward);
    if (forward < 0.002) return vec3(0.0);

    float lod = screenLod(2.0);
    vec2 step = (vLightUv - uv) / float(GODRAYS_SAMPLES);
    // A different start for neighbouring pixels: the samples' bands become a fine grain.
    float dither = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    vec2 p = uv + step * dither;
    // Nearer the pixel counts more: a gap's light fades on its way out from it.
    float open = 0.0;
    float weight = 1.0;
    float total = 0.0;
    for (int i = 0; i < GODRAYS_SAMPLES; i++) {
        open += textureLod(colortex0, clamp(p, 0.0, 1.0), lod).a * weight;
        total += weight;
        weight *= 0.88;
        p += step;
    }
    open /= total;

    return vRayColor * open * forward;
}
#endif

#ifdef DOF
// Depth of field using hardware mipmaps and a symmetric 6-tap hex + center kernel with an
// early-out for in-focus pixels, keeping the player's held hand sharp.
vec3 dofAt(vec2 uv, vec3 centerColor, float dist) {
    // The sky stays sharp, and the focus is kept within 2..48 blocks so that looking at the
    // horizon (or at the sky) doesn't throw the whole foreground out of focus.
    if (dist >= far) return centerColor;
    float focusDist = clamp(linearDepth(centerDepthSmooth), 2.0, 48.0);

    // Blur follows the difference in 1/distance (as a lens does), with a dead zone around the
    // focus where everything stays sharp, and a cap so the blur never gets huge.
    float rawCoc = abs(1.0 / dist - 1.0 / focusDist);
    float coc = clamp((rawCoc - 0.06) * 2.5 * DOF_STRENGTH, 0.0, 0.5);
    coc *= smoothstep(0.35, 0.65, dist);
    if (coc < 0.01) return centerColor;

    vec2 r = coc * 6.0 * vRefPixel;
    float lod = screenLod(coc * 2.5);
    vec3 ring =
        textureLod(colortex0, clamp(uv + vec2( 1.0,  0.0      ) * r, 0.001, 0.999), lod).rgb +
        textureLod(colortex0, clamp(uv + vec2( 0.5,  0.8660254) * r, 0.001, 0.999), lod).rgb +
        textureLod(colortex0, clamp(uv + vec2(-0.5,  0.8660254) * r, 0.001, 0.999), lod).rgb +
        textureLod(colortex0, clamp(uv + vec2(-1.0,  0.0      ) * r, 0.001, 0.999), lod).rgb +
        textureLod(colortex0, clamp(uv + vec2(-0.5, -0.8660254) * r, 0.001, 0.999), lod).rgb +
        textureLod(colortex0, clamp(uv + vec2( 0.5, -0.8660254) * r, 0.001, 0.999), lod).rgb;
    vec3 blur = textureLod(colortex0, uv, lod).rgb * 0.25 + ring * 0.125;
    return mix(centerColor, blur, smoothstep(0.01, 0.12, coc));
}
#endif

#ifdef MOTION_BLUR
// Screen-space velocity motion blur using a precomputed vertex-shader reprojection matrix and
// mipmapped taps, keeping the player's held hand sharp and skipping stationary frames/pixels.
vec3 motionBlurAt(vec2 uv, vec3 centerColor, float depth, float dist) {
    if (vMotionScale <= 0.0 || dist <= 0.35) return centerColor;
    float handMask = smoothstep(0.35, 0.65, dist);

    vec4 clip = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 prevClip = vReprojMatrix * clip;
    if (prevClip.w <= 0.0) return centerColor;

    vec2 prevUv = (prevClip.xy / prevClip.w) * 0.5 + 0.5;
    vec2 vel = (uv - prevUv) * vMotionScale * handMask;
    float speed = length(vel);
    if (speed < 0.0015) return centerColor;

    vel *= min(speed, 0.04) / speed;
    float lod = screenLod(clamp(speed * 50.0, 0.5, 1.5));
    vec3 t1 = textureLod(colortex0, clamp(uv - vel * 0.5, 0.001, 0.999), lod).rgb;
    vec3 t2 = textureLod(colortex0, clamp(uv - vel,       0.001, 0.999), lod).rgb;
    return (centerColor + t1 + t2) * (1.0 / 3.0);
}
#endif

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    #if defined(DOF) || defined(MOTION_BLUR)
        float depth = texture2D(depthtex0, texcoord).r;
        float dist = linearDepth(depth);
    #endif
    #ifdef DOF
        color = dofAt(texcoord, color, dist);
    #endif
    #ifdef MOTION_BLUR
        color = motionBlurAt(texcoord, color, depth, dist);
    #endif
    #ifdef GODRAYS
#if !defined(STARLING_NETHER) && !defined(STARLING_END)
        if (isEyeInWater == 0) color += raysAt(texcoord);
#endif
    #endif
    #ifdef BLOOM
        color = mix(color, bloomAt(texcoord), BLOOM_STRENGTH);
    #endif
    color = clamp(pow(tonemap(color), vec3(1.0 / 2.2)) * BRIGHTNESS, 0.0, 1.0);

    /* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(color, 1.0);
}

#endif
