# Mini Turbo Racers

Arcade kart racing game built with **Godot Engine 4.7.2 (GL Compatibility)**.

## Live Web Preview
- **GitHub Pages**: https://sepehrmohebbi18.github.io/mini-turbo-racers/

## Repository Branches
- `main`: Full Godot source project (`project.godot`, `scenes/`, `scripts/`, `ui/`, `data/`, `assets/`, `audio/`, `pillowfort/`).
- `gh-pages`: Exported single-threaded WebAssembly (`web_nothreads`) build for GitHub Pages (`index.html`, `index.js`, `index.wasm`, `index.pck`, `.nojekyll`).

## Tracks & Features
- **8 Themed Tracks**: Emerald Forest, Alpine Mountain Pass, Molten Lava Cavern, Giant Kids' Bedroom, Sandy Beach, Frostbite Circuit, Neon City Nights, and Giant Kitchen Counter.
- **Vehicles & Shop**: 30 individually-designed cars (each with its own procedural 3D model in `scripts/car_models.gd` and a garage icon rendered from that model), upgrades, abilities, cosmetics, and Mystery Toy Capsules.
- **Combat & Camera**: Multi-part 3D rockets with exhaust smoke/flame, look-back rear camera (`C` / `V` or HUD `REAR` button) with backward rocket firing, drivable track shortcuts, and momentum-transferring car collisions.

## Opening & Building Locally
1. Open `project.godot` in **Godot 4.7.2** (or newer 4.x).
2. Press **F5** to play in the editor, or export the `"Web"` preset from `export_presets.cfg` (requires Godot 4.7.2 export templates).
3. Controls: `A`/`D` or Left/Right to steer, `Space` to drift, `E`/`X`/`F` to fire power-ups, `Q` for ability, `R` to respawn, hold `C`/`V` or `REAR` to look back and fire rockets backward.

## Deployment
Pushing to `main` triggers `.github/workflows/deploy.yml`: it downloads Godot 4.7.2 + export templates, verifies all 30 cars build, exports the single-threaded Web build (custom loading screen in `web_shell.html`), and publishes it to the `gh-pages` branch / GitHub Pages.

## Map detail pass
`scripts/track_detail_pass.gd` adds per-track themed roadside props (mushrooms/lanterns in the forest, prayer flags on the mountain, lava pools and runestones in the cavern, toy blocks and crayons in the bedroom, umbrellas and sandcastles on the beach, snowmen and ice crystals in the freezer, hologram billboards and vending machines in Neon City, giant utensils and spice jars in the kitchen). Visual only, no collision.
