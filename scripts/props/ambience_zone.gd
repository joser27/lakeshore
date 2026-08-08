extends Area3D
## Swaps the ambience bed (and optional music) while the player is inside.
## Use for interiors vs. open ice, storm intensity, etc.

@export var ambience: AudioStream
@export var music: AudioStream
@export var fade_time := 2.0
## Restores nothing on exit when false; useful for one-way transitions.
@export var restore_on_exit := false
@export var exit_ambience: AudioStream


func _ready() -> void:
	collision_layer = 32
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if ambience:
		Audio.play_ambience(ambience, fade_time)
	if music:
		Audio.play_music(music, fade_time)


func _on_body_exited(body: Node3D) -> void:
	if not restore_on_exit or not body.is_in_group("player"):
		return
	if exit_ambience:
		Audio.play_ambience(exit_ambience, fade_time)
	else:
		Audio.stop_ambience(fade_time)
