# Architecture

## Principle

Gameplay code should not hold references to UI, and UI should not reach into
gameplay. Everything crosses through `EventBus` signals or an autoload API.

```
world props ──emit──> EventBus ──listen──> HUD / audio / camcorder overlay
     │                                          ▲
     └──call──> GameManager / Objectives / SaveManager ──┘
```

## Autoload responsibilities

**EventBus** — signal declarations only, no logic. Add a signal here before
wiring anything new between systems.

**GameManager** — owns `State` (`BOOT`, `MAIN_MENU`, `PLAYING`, `PAUSED`,
`CUTSCENE`, `GAME_OVER`), mouse capture, scene changes with fades, story flags,
and the persistent UI `CanvasLayer`.

- `is_playing()` is the single gate for player input. It returns false while
  paused *and* while a modal (note reader, journal) is open.
- `open_modal()` / `close_modal()` free the mouse and lock the player without
  pausing the world, so ambience and scripted events keep running while reading.
- `flags` is a plain dictionary of story state (`GameManager.set_flag("saw_hole")`)
  that survives scene changes and is written into save files.
- If you launch a level directly with F6, `_ready()` detects it and switches to
  `PLAYING`, so levels are testable in isolation.

**Settings** — plain properties plus `apply_all()`. Reads and writes
`user://settings.cfg`. Emits `EventBus.settings_changed` so the player camera,
overlay, and audio buses can react.

**Audio** — pools of `AudioStreamPlayer` and `AudioStreamPlayer3D` for one-shots
plus dedicated fading music and ambience players. Buses: `Master`, `Music`,
`SFX`, `Ambience`, `Voice`, `UI` (`default_bus_layout.tres`).

**Objectives** — loads every `ObjectiveData` in `res://resources/objectives` at
boot and tracks active/completed/progress by id. `advance(id)` counts up to
`required_count`, then auto-completes and grants anything in `unlocks`.

**SaveManager** — JSON slots in `user://saves/`. It collects data from
`GameManager`, `Objectives`, the player, and every node in the `persistent`
group that implements `save_data()` / `load_data()`. World nodes are keyed by
their path relative to the scene root, so renaming or moving a node in the tree
invalidates its saved state.

## Interaction

`Interactor` (a `RayCast3D` on the camera) probes layers 1 and 3 each physics
frame, resolves the hit up to three parents to find an `Interactable`, and
publishes focus changes on `EventBus.interaction_target_changed`. The HUD turns
that into a prompt string; nothing else needs to know.

`Interactable` (an `Area3D` on layer 3) handles the shared behaviour:

- `enabled`, `one_shot`, `hold_duration`
- gating on `required_item_id` and `required_flag`, with `blocked_message`
- shared feedback: `use_sound`, `use_subtitle`, `sets_flag`

Subclasses only implement `_perform(interactor)`:

| Script | Behaviour |
| --- | --- |
| `door_interactable.gd` | Swings a pivot, supports locks and keys, saves state |
| `pickup_interactable.gd` | Adds an `ItemData` to the inventory, removes itself |
| `note_interactable.gd` | Opens the full-screen note reader |
| `switch_interactable.gd` | Toggles any number of `Light3D` nodes |

To make a new one: extend `Interactable`, override `_perform()`, and if it has
state worth remembering, add it to the `persistent` group and implement
`save_data()` / `load_data()`.

## Player

`CharacterBody3D` with a `Head` pivot and camera. Movement, stamina, crouch
(with a ceiling check before standing), head bob, and trauma-based camera shake
all live in `player.gd`. Components hang off it:

- `Interactor` — interaction probe
- `Flashlight` — battery drain and low-power flicker
- `Footsteps` — distance-driven steps that read the `surface` metadata of the
  collider under the player and pick a `SurfaceSoundSet`
- `Inventory` — id-keyed item storage; `Interactable` finds it by walking up
  from the interactor and looking for a child named `Inventory`

`fear` (0..1) is the presentation dial. Setting it emits `EventBus.fear_changed`,
which the camcorder overlay reads to push distortion. Wire it to triggers, the
stalker, or story beats.

## Presentation

`camcorder_overlay.gd` owns the `found_footage.gdshader` parameters. It sits
below the HUD in the UI layer so the grain never smears the subtitles. The
effect is always on at low strength; `V` toggles REC mode, which raises the
distortion and shows a timecode and battery readout.

## Threat AI

`scripts/ai/stalker.gd` is a starting point, not a finished monster: a
`CharacterBody3D` with `NavigationAgent3D` and a
patrol → investigate → chase → search loop, a vision cone with a line-of-sight
raycast, and a `hear_noise(position, loudness)` hook for props to call. It needs
a baked `NavigationRegion3D` in the level. Nothing in the greybox uses it yet.
