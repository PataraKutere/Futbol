# EDO 2.1.0 original athlete and mobile presentation quality

## Actual athlete and garment

The previous close-up Vulkan capture exposed sharply raised nipple/navel anatomy through the jersey's skinned shirt surface. This is an actual geometry issue, not an image-generation task. The deterministic original drape tool fits the **existing** licensed weighted jersey front to a broad symmetric cloth surface, with a small fold. It changes 269 shirt vertices (maximum 20.46 mm), reducing measured front-panel deviation 2.67 mm → 0.73 mm. The actual imported front-panel normals average 0.9606 toward the chest front and have minimum 0.8315, versus baseline 0.8976 and minimum -0.5777. No extra topology, draw surface or bones; exact 9,546 triangles, weights, indices, binds and 318 cross-material seams remain. All other surface positions (including boots/skin) remain byte-for-byte unchanged by the asset pass. The manifest records both the previous source hash and new file hash. The underlying CC0 MakeHuman provenance is unchanged.

The five existing stylized template facial shapes have stronger cheek/jaw differentiation, original cheekbone plane and temple/nose/eye/lip shading. Hair remains one existing opaque fitted scalp per person, with asymmetric side part and style-specific filtered strand direction, not extra hair cards or shadows. Clothing materials use broad drape/fold shading, not high frequency checker patterns. No new external models, pictures or assets are used; no claim of exact scanned likeness.

## Surface depth and budget

- Field shader uses exactly the same paint distance formula; 60,000 samples comparing old and spatially gated paint masks at five pixel footprints produce maximum error 0.0. Circle/box/arc distance fields execute only near their actual field bounds. Color/normal clump detail uses one shared original 256 × 256 periodic value/gradient LUT sampler, with mipmaps and explicit texture gradients. This replaces repeated hash/gradient ALU, adds no draw, and has an upper bound of about 0.334 MiB decoded RGBA8 mip chain. Macro/mid/micro scales are derived from world coordinates, and the narrow detail fades at distance. Deterministic source generator: tools/build_turf_noise_210.py; no external grass photograph.
- Existing architecture batch uses varied, restrained press-box window color and spectator silhouette/cloth variation, still three detail batches and <31,000 decorative triangles. Immutable stadium geometry now shared between separate matches; instance buffers and atmosphere tint materials remain independent.
- Ground contact shadows keep the same one draw and fixed footprint. Shared immutable mesh/shader resources avoid recreation. Movement smaller than 1.5 mm from the last submitted position does not upload a buffer. Test: 80 subpixel jitters zero uploads; actual 2 cm motion updates exact buffer immediately. Body/ball physics never depend on this presentation.

## Verification

Headless real-scene gate: godot --headless --fixed-fps 60 --script res://tests/graphics_210_quality.gd. Existing athlete, stadium, render, movement and gameplay gates unchanged.

Vulkan paired capture: godot --audio-driver Dummy --rendering-method mobile --rendering-driver vulkan --fixed-fps 60 --resolution 1280x576 --script res://tests/graphics_210_render.gd. This loads the actual game scene and four fixed poses, saves face/cloth, grass close and day/night broadcast frames, and reports real per-frame primitive/draw counts and host renderer wait. Software Vulkan wall-time varies under concurrent host load and is **not** mobile FPS or a POCO device benchmark. Actual asset proportions and mesh/texture/draw budgets are independently tested.
