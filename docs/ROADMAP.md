# Roadmap

Ordered so that each milestone ends with something playable.

## 0. Skeleton — done

Project settings, input map, autoloads, player controller, interaction, items,
objectives, saves, menus, found-footage post, greybox test level.

## 1. Vertical slice greybox

The whole first chapter playable in CSG boxes, no art.

- [ ] Block out the real level: truck, road, cabin interior, shed, lake, tip-ups
- [ ] Write the chapter 1 objective chain in `resources/objectives/`
- [ ] Place notes, keys, and locked doors; every lock has a findable key
- [ ] Script the escalation beat with `TriggerZone`s
- [ ] Place checkpoints and verify save/load mid-chapter
- [ ] Time a full playthrough — target 20–30 minutes

## 2. Audio pass

Sound carries this genre; do it before art.

- [ ] Wind and ice ambience beds, `AmbienceZone` volumes per area
- [ ] Footstep sets for snow, ice, wood, metal
- [ ] Prop sounds: doors, switches, auger, flashlight click, truck
- [ ] Protagonist voice lines or at least subtitle timing
- [ ] Tension layer that responds to `fear`

## 3. Art pass

- [ ] Modular cabin kit, terrain and lake shader, snow material
- [ ] Hero props: truck, tip-ups, auger, lantern, flashlight
- [ ] Lighting pass per area, then re-tune the post grade
- [ ] Replace the CSG greybox scene by scene, keeping collision layers intact

## 4. Threat

- [ ] Decide what the threat actually is and what it can do
- [ ] Bake `NavigationRegion3D`, extend `stalker.gd` to fit the design
- [ ] Hiding spots, breath holding, and a losing state that is not just death
- [ ] Chase music and audio cues for detection states

## 5. Polish and ship

- [ ] Main menu art, chapter select, credits
- [ ] Full options coverage incl. key rebinding UI
- [ ] Save format versioning and migration
- [ ] Performance pass: occlusion culling, LODs, shadow budget
- [ ] Export presets for Windows, itch.io page, build script

## Parking lot

Ideas that do not have a home yet: phone/text-message UI, photo mode as an
in-fiction camcorder playback, multiple endings, a daytime epilogue.
