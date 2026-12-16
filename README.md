# Mafa: Legend of the Divine Dragon (Godot 4)

An isometric, single-player tribute to the 2001 Korean MMORPGs, rebuilt in **Godot 4.8** (GDScript, Compatibility renderer so it runs in Safari on iPad).

**Play:** https://emilabu.github.io/mafa-godot/ — the fast **PixiJS** browser version (folder `pixi/`), recommended for iPad Safari.
The Godot web build is still published at https://emilabu.github.io/mafa-godot/godot/ and the Godot project is ready for a native iPad export.
Both are deployed automatically by `.github/workflows/deploy.yml` on every push to `main`.

### PixiJS version
`pixi/index.html` is the original browser game logic with a new PixiJS (v8, vendored as `pixi/pixi.min.js`) renderer (the "PixiJS renderer" section of the script), using the same baked atlases (`pixi/art/`, WebP). All sprites come from 3 large atlas pages, so PixiJS batches thousands of sprites into a few draw calls. Only monsters within 24 tiles of the player are simulated.

Dungeons have rare **elite** monsters (Swift, Fiery, Vampiric, Shielded, Frozen, Thunder) and one **mini-boss** each that respawns 3 minutes after it dies. Paths use A* with on-screen step costs, so walking is straight and smooth. Test hooks: `?autoplay=wizard&lv=70&map=oma&elite=1`.

## What's in it
- Three classes (Warrior, Wizard, Taoist) with every skill from the browser version, a re-orderable skill bar and keyboard keys Q–G.
- Bichon Province plus 20 dungeons from the Zombie Mine (Lv 14) to the Divine Dragon's Throne (Lv 390+), reachable by portals or Gatekeeper Mun.
- Gear tiers 0–18, upgrades with Black Iron Ore, repairs, potion sizes up to Grand and 10-packs, auto-potion that reacts to incoming damage.
- Pets (Skeleton, Shinsu) that rank up, storms (Meteor Shower, Ice Storm, Heaven's Tempest), Fire Wall, poison, curses and more.

## Graphics upgrades over the HTML version
- Real-time sunlight and shading: every sprite has an auto-generated normal map, so characters, trees, walls and houses get 3D relief that reacts to the sun, moonlight, torches and spells.
- GPU post-processing: bloom, colour grading, sun rays and vignette (toggle all of this with **HD**).
- Weather: rain storms with lightning flashes and thunder; drifting fog banks in dungeons and mist at night; wind rolling over the grass.
- Real 2D point lights for torches, crystals, portals, fire walls, projectiles and spell flashes; proper night lighting.
- Swaying trees, animated water caustics, screen shake on heavy spells.
- Sprites baked at higher resolution for sharp Retina displays.

## Controls
Tap/click the ground to walk, tap a monster to attack, tap an NPC to talk or trade. Keyboard: arrows to move, Q–G skills, 1–4 belt, B bag, C character, K skills, Esc closes panels.

Saves are stored in the browser (IndexedDB via Godot's `user://`). Use **Save** before closing the tab to be safe.

## Project layout
- `scripts/` — game logic (`game.gd`), data loading (`data.gd`), renderer (`world.gd`, `tall_seg.gd`, `ground_chunk.gd`, `ent_view.gd`), HUD (`hud.gd`, `hud_widgets.gd`), shaders.
- `data/game.json` — monsters, items, skills, classes and all 21 maps.
- `art/` — sprite atlases baked from the original procedural art; `tools/bake/` regenerates them (Python + Playwright) from `mafa_source.html`.
- `audio/` — sound effects and music notes rendered from the original synthesiser.

## Build locally
```
godot --headless --path . --import
godot --headless --path . --export-release Web build/index.html
```
Test hooks for screenshots: `index.html?autoplay=wizard&lv=60&map=zuma&fight=1&night=1&rain=1`.

Fonts: Cardo and Fira Sans (SIL Open Font License, see `fonts/`).

## Mafa Survivors
`survivors/index.html` is a Vampire Survivors-style spin-off on the same PixiJS engine and art: one warrior, 13 auto-firing weapons (8 levels each), 11 passives, 20-minute runs with swarm events, a boss every 3 minutes and the Divine Dragon at 20:00, plus gold and permanent power-ups. Play at https://emilabu.github.io/mafa-godot/survivors/
Test hooks: `?autostart=1&t=300&all=4&god=1&bot=1`.
