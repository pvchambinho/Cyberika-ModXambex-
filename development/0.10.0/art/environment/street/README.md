# Original street environment assets — Tobias City 0.10.0

All assets in this folder are original procedural models generated with Blender and exported as glTF Binary (GLB). They are authored for the isometric 2.5D camera and Android performance budget; they are not copied from Cyberika or another commercial game.

## Modular architecture
- `lagus_market.glb` — Mercado Lagus, storefront, upper-floor windows, canopy, signage and utility details.
- `workshop_07.glb` — Oficina 07, industrial shutters, pipework, vents and warning details.
- `lagoa_residential.glb` — residential block with balconies, service units, entry and rooftop water tank.

## Street furniture
- `street_bin.glb` — municipal waste container with lid, service ribs, wheels and reflective strips.
- `street_bench.glb` — public bench with composite slats and metal supports.
- `public_terminal.glb` — public information / transit terminal with illuminated display and service panel.
- `StreetMarketStall_Lagus` — original in-scene feira stall with striped canopy, timber counter, produce crates, warm sign lighting and its own collision volume.\n- Four original in-scene sidewalk planters add low, heat-tolerant greenery, mineral-colored containers and metal trim at the outer sidewalk edges; each planter has its own collision volume.

## Generation and validation
Run `build_street_assets.py` with Blender in background mode. The `build-street-assets.yml` workflow validates GLB headers and file sizes before committing generated files. The Godot validation workflow imports every GLB, checks mesh bounds and material surfaces, then instantiates the street scene and verifies prop collision bodies.

The models and procedural streetscape props are production assets for the current visual slice, not final high-detail art. Further passes will add authored texture maps, decals, weathering, varied building facades, props and optimized lighting after in-device performance checks.
