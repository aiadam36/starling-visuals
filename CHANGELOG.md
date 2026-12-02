# Changelog

## v0.2.0
- Added configurable quality presets, bloom controls, and water settings
- Added Nether and End shader overrides, including corrected fog uniforms and disabled unused shadows
- Added a procedural moon disk and halo, and improved cloud visibility and night shading
- Improved shader performance by moving frame-constant sky and lighting calculations to vertex shaders, culling water from shadow rendering, reusing shadow lookups for water glints, and skipping unnecessary shadow and reflection lookups in unlit caves
