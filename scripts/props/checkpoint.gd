class_name Checkpoint
extends Area3D
## Autosaves and records a respawn transform when the player passes through.

@export var checkpoint_id := ""
@export var autosave := true
@export var respawn_marker_path: NodePath

var _used := false


func _ready() -> void:
	collision_layer = 32
	collision_mask = 2
	add_to_group("persistent")
	if checkpoint_id.is_empty():
		checkpoint_id = name
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _used or not body.is_in_group("player"):
		return
	_used = true
	GameManager.last_checkpoint = checkpoint_id
	EventBus.checkpoint_reached.emit(checkpoint_id)
	if autosave:
		SaveManager.save_game()


func get_respawn_transform() -> Transform3D:
	var marker := get_node_or_null(respawn_marker_path) as Node3D
	return marker.global_transform if marker else global_transform


func save_data() -> Dictionary:
	return {"used": _used}


func load_data(data: Dictionary) -> void:
	_used = data.get("used", false)
