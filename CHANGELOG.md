# Changelog

## v0.2.3
- Added motion blur
- Added depth of field
- Added shader option labels and tooltips

## v0.2.2
- Added a brightness slider to the Lighting settings

## v0.2.1
- Improved mobile GPU performance by replacing integer `pow` calls with multiply helpers
- Eliminated per-pixel inverse matrix multiplies in composite and final
- Reduced colortex2 bandwidth and used coarser bloom taps

## v0.2.0
- Added configurable quality presets, bloom controls, and water settings
- Added Nether and End shader overrides, including corrected fog uniforms and disabled unused shadows
- Added a procedural moon disk and halo, and improved cloud visibility and night shading
- Improved shader performance by moving frame-constant sky and lighting calculations to vertex shaders, culling water from shadow rendering, reusing shadow lookups for water glints, and skipping unnecessary shadow and reflection lookups in unlit caves

## v0.1.0
- Added basic shadow mapping with soft edges and stable ground projection while walking
- Added animated water waves and depth-based water coloring
- Added atmospheric haze, god rays, and bloom
- Added dynamic light support
