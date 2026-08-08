extends Area3D
## While the player is inside, ducks the outdoor ambience bed (default: -70%).

@export_range(0.0, 1.0, 0.05) var ambience_reduction := 0.7
@export var fade_time := 1.0


func _ready() -> void:
	collision_layer = 32
	collision_mask = 2
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		Audio.enter_indoors(ambience_reduction, fade_time)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		Audio.exit_indoors(fade_time)
