# Emberfall Village — a low-poly 3D RPG prototype (Godot 4.4)

A third-person, low-poly fantasy village built step by step in Godot 4.4.
This first step is the **starter village**: a fully modelled living area
with a customizable character, one working NPC (the blacksmith, with
experimental dialogue and a placeholder shop), and the fields outside
the village fence. There are deliberately **no enemies yet**.

![engine](https://img.shields.io/badge/engine-Godot%204.4-blue)

## Screenshots

| | |
|---|---| 
| ![Village plaza](screenshots/plaza.png) | ![Blacksmith's forge](screenshots/blacksmith.png) |
| ![Wheat fields](screenshots/wheat.png) | ![Character creation](screenshots/creation.png) |

## Quick start

1. Open this folder in **Godot 4.4.x** (`project.godot` is the project file).
2. Press **F5** (Play) — the main scene is `scenes/main.tscn`.
3. Customize your character on the creation screen (live 3D preview in the
   plaza, slow turntable, right-drag to orbit), then **Start Adventure**.

Headless smoke test (also useful in CI):

```bash
godot --headless --path . -- --auto-test
# prints AUTO_TEST_OK when creation -> gameplay -> dialogue -> shop works
```

## Controls

| Input | Action |
|---|---|
| `W A S D` / arrows | Move (camera-relative) |
| Mouse (captured) | Orbit camera — click the game view to recapture after `Esc` |
| Mouse wheel | Zoom camera |
| Right-drag | Orbit camera (also works in menus) |
| `Shift` | Sprint |
| `Space` | Jump |
| `E` | Talk to an NPC when the prompt shows |
| `Esc` | Release mouse / close shop |

Mobile: Godot's touch-to-mouse emulation is enabled in project settings,
but the full touch UI (virtual joystick/buttons) is a later step.

## What's in this step

- **Character creation** — name, 3 classes (**Warrior** sword & shield /
  greatsword · **Ranger** bow / dual daggers · **Mage** battle staff /
  wand & orb), hair style, skin/hair/outfit/accent colours, height slider.
- **Animated character** — jointed low-poly humanoid with idle/walk/run
  AnimationPlayer clips, sprint lean, jump, run-dust particles.
- **The village of Emberfall** — plaza with well, market stalls, lamps and
  a signpost; cobbled main street and dirt lanes; ~18 houses (timber,
  plaster, stone, two-storey, porches, shutters, flower boxes), an inn
  with hanging sign, a general store (future shop), a barn with silo, a
  watchtower, and a **low post-and-rail fence** boundary with entrance
  gates. Paths lead naturally from the plaza to homes, the forge and,
  through the west gate, the fields outside.
- **Fields outside the fence** — a 1,600-plant wheat field (MultiMesh),
  vegetable rows + pumpkin patch with scarecrows, a pasture with hay
  bales and trough, and a small apple orchard.
- **Bram the Blacksmith** — his own open forge (glowing hearth with
  flickering light, chimney smoke, anvil, workbench, weapon rack,
  quench trough, coal pile), a looping hammer-work animation, a floating
  `[E] Talk` prompt, turns to face you, **experimental dialogue** that
  uses your character's name/class/weapon, and a data-driven shop panel
  whose stock is marked "Coming Soon" until the economy step.
- **Performance** — everything is procedural low-poly meshes with shared
  materials; wheat, grass, flowers and ~1,000 fence posts/rails are
  MultiMesh instances (a handful of draw calls), so it runs smoothly.

## Project map

```
emberfall-godot/
├── project.godot            # Godot 4.4 project (GL Compatibility renderer)
├── scenes/
│   ├── main.tscn            # root: Sun, Village, Player, Blacksmith, UI layers
│   ├── player.tscn          # CharacterBody3D + player_controller.gd
│   └── npc.tscn             # reusable NPC (script builds the visual)
└── scripts/
    ├── main.gd              # flow coordinator + sky/fog setup + --auto-test
    ├── village_builder.gd   # builds the whole village in code (layout coords here)
    ├── character_config.gd  # classes, weapons, defaults — edit me to add content
    ├── character_visual.gd  # jointed character builder + animations + weapons
    ├── player_controller.gd # movement, orbit camera, interaction
    ├── npc.gd               # VillageNPC: prompt, facing, dialogue, shop data
    ├── character_creation.gd# creation screen UI (built in code)
    ├── dialogue_ui.gd       # reusable dialogue box
    ├── shop_ui.gd           # reusable, data-driven shop panel
    ├── low_poly.gd          # mesh/material/label helpers
    └── ui_style.gd          # shared UI palette/styles
```

### Adding a new NPC (next steps)

1. Instance `scenes/npc.tscn` in `main.tscn`.
2. Set its exports in the inspector: `display_name`, `role_id`
   (`blacksmith`, `guard`, `merchant`, `farmer`, `villager`), appearance
   colours, `dialogue_lines`, and — for a shop — `has_shop`,
   `shop_title`, `shop_items`.
3. Position/rotate it where it belongs. Dialogue and the shop panel are
   already wired up in `main.gd`.

### Adding a class or weapon

Edit `scripts/character_config.gd` (data) and `scripts/character_visual.gd`
(`_build_weapons` + gear builders for the new meshes). The creation
screen picks the change up automatically.

## GitHub

This folder is a self-contained git repository (already `git init`-ed with
the first commit). To publish it:

1. Create an empty repository on github.com (don't add a README — one
   exists here).
2. Add it as a remote and push:

```bash
cd emberfall-godot
git remote add origin https://github.com/<your-username>/<your-repo>.git
git branch -M main
git push -u origin main
```

## Roadmap (next steps)

1. **Interiors + doors** for a few houses; locked ones stay shut.
2. **Economy**: gold, inventory, and real buying/repair at Bram's shop
   (the shop data + UI are already in place — just flip `available`).
3. **More villagers**: merchant at the general store, innkeeper, farmers
   in the fields — each is one `npc.tscn` instance with new exports.
4. **Quests & dialogue trees** beyond the experimental lines.
5. **Enemies & combat** with the class weapons (attack animations,
   health, damage numbers).
6. **Save/load** of the created character and progress.

## Notes

- Renderer target is **GL Compatibility** for maximum low-spec smoothness,
  with 4× MSAA and a 2048px directional shadow map.
- All scenery is built procedurally in code (in
  `scripts/village_builder.gd`) so the layout is tweakable by numbers in
  one place. When you import GLTF models later, parent them alongside the
  procedural meshes — `CharacterVisual` documents where.
