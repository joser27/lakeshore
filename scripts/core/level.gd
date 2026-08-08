class_name Level
extends Node3D
## Root node for a playable area. Handles the ambience bed and the opening
## beat (objectives + first line of narration) so levels stay data-driven.

@export var level_title := ""
## Objective ids (file names in res://resources/objectives) granted on entry.
@export var starting_objectives: PackedStringArray = PackedStringArray()
@export_multiline var intro_subtitle := ""
@export var intro_delay := 1.5
@export var ambience: AudioStream
@export var music: AudioStream
## Fear level the area starts at, 0..1.
@export_range(0.0, 1.0, 0.05) var base_fear := 0.0


func _ready() -> void:
	if ambience:
		Audio.play_ambience(ambience, 2.5)
	if music:
		Audio.play_music(music, 3.0)

	var player := get_tree().get_first_node_in_group("player")
	if player and "fear" in player:
		player.set("fear", base_fear)

	if intro_delay > 0.0:
		await get_tree().create_timer(intro_delay).timeout

	for objective_id in starting_objectives:
		Objectives.add(objective_id)
	if not intro_subtitle.is_empty():
		EventBus.subtitle_requested.emit(intro_subtitle, 4.5)
