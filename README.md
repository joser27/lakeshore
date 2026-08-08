# Frozen Lake Fishing

A first-person narrative horror game in the vein of *Fears to Fathom*: a quiet,
mundane night that slowly goes wrong. Built in **Godot 4.6** (Forward+, Jolt
physics, D3D12 on Windows).

The repo is a working skeleton. There are no final art assets yet — everything
you need to play, test, and design is built from CSG greyboxes and code.

## Getting started

1. Open the project folder in Godot 4.6.
2. Press **F5** to boot the main menu, or open `scenes/test/greybox_lakeshore.tscn`
   and press **F6** to drop straight into the playable greybox.

The greybox scene is a frozen lake shore with Terrain3D, sparse trees, a tip-up
objective, and a trigger near the ice. An ice-fishing tent will land here later.

To verify the project after a change, run the smoke test — it checks the input
map, audio buses, data resources, objectives, inventory, and save round-tripping:

```bash
godot --headless --path . res://scenes/test/smoke_test.tscn
```

## Controls

| Action | Key |
| --- | --- |
| Move | W A S D |
| Sprint | Shift (drains stamina) |
| Crouch | Ctrl or C |
| Jump | Space |
| Interact | E or Left Mouse |
| Flashlight | F |
| Camcorder (REC overlay) | V |
| Journal | Tab |
| Drop | G |
| Pause | Esc |

All bindings live in `project.godot` under `[input]` and can be remapped there
or in **Project > Project Settings > Input Map**.

## Project layout

```
assets/        raw content: models, textures, audio, shaders, fonts, video
resources/     .tres data: items, objectives, dialogue, footstep surfaces
scenes/        .tscn scenes: levels, player, props, ui, characters, test
scripts/       GDScript, grouped by system (core, player, interaction, ai, ...)
docs/          design, architecture, and asset pipeline notes
```

Empty folders are kept with `.gitkeep` files so the structure survives cloning.
Delete a `.gitkeep` once its folder has real content.

## Core systems

Six autoloads, registered in `project.godot`:

| Autoload | Script | Responsibility |
| --- | --- | --- |
| `EventBus` | `scripts/core/event_bus.gd` | Global signals; keeps systems decoupled |
| `Settings` | `scripts/core/settings_manager.gd` | Options, persisted to `user://settings.cfg` |
| `Audio` | `scripts/core/audio_manager.gd` | Pooled SFX, fading music and ambience |
| `SaveManager` | `scripts/core/save_manager.gd` | Slot-based JSON saves |
| `Objectives` | `scripts/core/objective_tracker.gd` | Task list shown in the HUD |
| `GameManager` | `scripts/core/game_manager.gd` | State machine, pause, fades, story flags |

`GameManager` builds the persistent UI layer (HUD, camcorder overlay, pause
menu, fade rect) at boot, so a level scene only needs the world plus a player.

See `docs/ARCHITECTURE.md` for how they fit together.

## Adding content

- **An interactable prop:** instance `scenes/props/*_greybox.tscn`, or add an
  `Area3D` with a script extending `Interactable` and a collision shape.
- **An item:** duplicate `resources/items/batteries.tres`, give it a unique `id`,
  and point a `PickupInteractable` at it.
- **An objective:** duplicate a file in `resources/objectives/`, then call
  `Objectives.add("your_id")` — or list it in the level root's
  `starting_objectives`.
- **A scripted scare:** instance `scenes/props/trigger_zone.tscn`, place it,
  resize its `CollisionShape3D`, and fill in subtitle / flag / objective exports.
- **A level:** new `Node3D` with `scripts/core/level.gd` attached, plus a
  `WorldEnvironment` and an instance of `scenes/player/player.tscn`.

## The look

The found-footage treatment lives in `assets/shaders/found_footage.gdshader`
and is driven by `scripts/ui/camcorder_overlay.gd`: grain, chromatic
aberration, scanlines, tape wobble, vignette, and a cold desaturated grade. It
runs at low strength all the time and intensifies while recording or when the
player's `fear` value rises. Players can dial it back under Options > Film grain.

## Conventions

- `snake_case` files and variables, `PascalCase` node and class names.
- One metre = one metre; the player capsule is 1.8 m tall, doors are 2.1 m.
- Physics layers: 1 world, 2 player, 3 interactable, 4 physics prop,
  5 character, 6 trigger, 7 ice, 8 vision blocker.
- Tag walkable colliders with a `surface` metadata string (`snow`, `ice`,
  `wood`) so footsteps pick the right sound set.
