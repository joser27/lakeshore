@tool
class_name SurfaceSoundSet
extends Resource
## Footstep audio for one surface type.
##
## Tag world colliders with a `surface` metadata string (e.g. "snow", "ice",
## "wood") and the footstep component will pick the matching set.

@export var surface_name := "default"
@export var steps: Array[AudioStream] = []
@export var landing: AudioStream
@export var jump: AudioStream
@export var volume_db := -6.0
@export var pitch_min := 0.92
@export var pitch_max := 1.08


func random_step() -> AudioStream:
	if steps.is_empty():
		return null
	return steps[randi() % steps.size()]


func random_pitch() -> float:
	return randf_range(pitch_min, pitch_max)
