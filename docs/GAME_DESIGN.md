# Game design

> Placeholder content is marked **TODO**. The greybox level uses the placeholder
> setup below only so there is something to walk around in — replace it with
> your actual story.

## Pitch

**TODO — one sentence.** Template: *A [who] spends a night [doing what] on a
frozen lake, and [what goes wrong].*

## Reference tone

*Fears to Fathom* — the horror comes from ordinary situations turning wrong,
not from monsters in your face. Concretely, that means:

- Long, quiet stretches with mundane chores as the objective list.
- A first-person camera with a found-footage grade; no HUD clutter.
- A narrator/protagonist voice in short subtitle lines, not cutscenes.
- Threats implied through sound, distance, and absence far more than sight.
- One or two hard, memorable escalations rather than constant jump scares.
- Real-world framing: phone, truck, radio, notes taped to doors.

## The look

- Night, overcast, snow. Almost all light is practical: porch bulb, flashlight,
  truck headlights, cabin windows, a lantern on the ice.
- Cold blue ambient against warm tungsten interiors — the contrast is the mood.
- Heavy volumetric fog. Visibility 20–30 m outdoors; the flashlight cone is the
  frame.
- Found-footage grade on top: grain, mild chromatic aberration, scanlines,
  vignette, occasional tape wobble. Subtle by default, worse as fear rises.
- Low-poly geometry with grounded, dirty PBR textures. Silhouettes matter more
  than detail because the player rarely sees anything clearly.

## Structure

A single night in four beats:

1. **Arrival** — drive in, walk to the cabin, read the note, do a chore or two.
   Teach interaction, flashlight, and objectives while nothing is wrong.
2. **Routine** — walk out to the tip-ups. Long, quiet, open. Plant the first
   wrong detail here: a hole already cut, tracks that don't loop back, a light
   on the far shore.
3. **Escalation** — the storm arrives, the way back changes, something is on the
   ice with you. First real chase or forced hiding sequence.
4. **Resolution** — **TODO.** Decide whether the player escapes, and what they
   are allowed to understand.

## Player verbs

Deliberately small: walk, sprint (limited), crouch, look, interact, flashlight,
read, carry. No combat. Fear is expressed through movement and light, so keep
sprint scarce and the flashlight battery finite.

## Systems in the build vs. still needed

Already implemented:

- First-person movement with stamina and crouch
- Look-at interaction with prompts, hold-to-interact, key/flag gating
- Items and inventory, readable notes, doors, switches
- Objective list, story flags, trigger volumes, checkpoints
- Save/load, options, pause and main menus
- Found-footage post-processing tied to a `fear` value
- Skeleton stalker AI with patrol/chase/search

Still to build:

- **TODO** dialogue/voice-over playback with subtitle timing
- **TODO** phone or journal UI (text messages are a strong Fears to Fathom beat)
- **TODO** hiding spots and a breath-holding mechanic
- **TODO** the truck / drivable or scripted arrival sequence
- **TODO** ice-thickness or cold/warmth pressure, if the lake should be a threat
- **TODO** ending states and a credits/epilogue screen

## Content checklist per level

- Objective resources in `resources/objectives/`
- Ambience bed assigned on the level root, plus per-area `AmbienceZone` volumes
- At least one checkpoint before every dangerous sequence
- Every locked door has a discoverable key and a blocked message
- Every scripted scare is a `TriggerZone` so it can be replayed and tuned
