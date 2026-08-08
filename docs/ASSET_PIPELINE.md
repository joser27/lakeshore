# Asset pipeline

Conventions to follow once real art starts arriving. Nothing here is enforced
by code, but the folder structure and the footstep system assume it.

## Where things go

| Content | Folder |
| --- | --- |
| Source meshes (`.blend`, `.glb`) | `assets/models/<category>/` |
| Textures | `assets/textures/<category>/` |
| Shared materials (`.tres`) | `assets/materials/` |
| Shaders | `assets/shaders/` |
| Audio | `assets/audio/<ambience\|music\|sfx\|voice>/` |
| Fonts | `assets/fonts/` |
| Video (cutscenes, TV screens) | `assets/video/` |
| Data resources | `resources/<items\|objectives\|dialogue\|surfaces>/` |

Prop scenes that combine a mesh with collision and an `Interactable` belong in
`scenes/props/`, not in `assets/`.

## Naming

`snake_case` everywhere. Prefix by type so sorting is useful:

```
sm_cabin_door.glb          static mesh
sk_stalker.glb             skinned mesh
t_wood_planks_albedo.png   texture (_albedo, _normal, _orm, _emission)
m_ice_cracked.tres         material
a_wind_loop.ogg            ambience
s_door_creak_01.wav        sfx
vo_ch1_010_dad.ogg         voice line (chapter, line number, speaker)
```

## Meshes

- Metric scale, 1 unit = 1 metre. Apply transforms before export.
- Z-up in Blender exports to Y-up in Godot automatically via glTF; do not
  hand-rotate models to compensate.
- Origin at the object's natural pivot — door origin on the hinge, prop origin
  at the base where it rests.
- Export as `.glb` (binary glTF). Keep `.blend` sources in the same folder; they
  are gitignored only for backups (`.blend1`).
- Build collision from a simple shape or a `-col` suffixed low-poly mesh rather
  than the render mesh.
- Doors: 2.1 m tall, 0.9 m wide. Interior ceilings 2.6 m. Counters 0.9 m. The
  player capsule is 1.8 m standing, 1.2 m crouched — greybox to these numbers.

## Textures

- PBR: albedo (sRGB), normal (non-color, OpenGL +Y), ORM packed
  (occlusion/roughness/metallic in R/G/B, non-color).
- 2048² for hero props, 1024² for set dressing, 512² for small items.
- Enable mipmaps; enable compression (VRAM) for everything except UI.
- Snow and ice want low roughness variation and a slightly blue albedo — the
  cold read comes mostly from lighting and the post grade, not the textures.

## Audio

- `.ogg` for anything longer than a couple of seconds (ambience, music, voice).
- `.wav` for short one-shots (footsteps, clicks, impacts).
- Mono for anything positional; stereo only for music and 2D ambience.
- Normalise one-shots to about -6 dBFS and let bus volumes do the balancing.
- Assign the right bus: `SFX`, `Ambience`, `Music`, `Voice`, `UI`.

### Footsteps

1. Create a `SurfaceSoundSet` resource in `resources/surfaces/` per surface
   (`snow`, `ice`, `wood`, `metal`, `gravel`), fill in 4–8 step variations.
2. Add them to the player's `Footsteps` node in the `sound_sets` array.
3. Tag world colliders with metadata `surface = "snow"` (select the node,
   Inspector > Node > Metadata > Add, type String). CSG greybox nodes in
   `greybox_cabin.tscn` already do this.

Un-tagged geometry falls back to the `default` set, and a missing set plays
nothing rather than erroring.

## Import settings

- Import as `.import` files that are committed alongside the asset; do not
  gitignore them.
- For pixel-crisp UI textures turn off mipmaps and set filter to nearest.
- Set `Lossy Quality` on large textures only after checking them in-engine at
  night brightness; compression artifacts hide in dark scenes but band badly in
  fog.

## Git

Binary assets are marked `binary` in `.gitattributes` so they are never
EOL-converted or diffed. If the project grows past a few hundred megabytes,
enable the Git LFS block at the bottom of that file — but only once every
contributor has run `git lfs install`.
