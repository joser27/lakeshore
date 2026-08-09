class_name FurnaceInteractable
extends Interactable
## Stove / furnace that accepts firewood and completes a chore objective.

@export var completes_objective := "feed_stove"
@export var flame_light_path: NodePath = NodePath("../Flame")


func _ready() -> void:
	super._ready()
	one_shot = true
	display_name = "Stove"
	prompt_verb = "Load"
	required_item_id = "firewood"
	consume_required_item = true
	blocked_message = "Need firewood for this."
	sets_flag = "stove_lit"
	use_subtitle = "Heat crawls into the tin. Better."
	add_to_group("persistent")
	call_deferred("_apply_state")


func _apply_state() -> void:
	if GameManager.has_flag(sets_flag) or Objectives.is_completed(completes_objective):
		enabled = false
		monitorable = false
		_set_flame(true)
	else:
		_set_flame(false)


func _perform(_interactor: Node) -> void:
	_set_flame(true)
	if not completes_objective.is_empty():
		Objectives.add(completes_objective)
		Objectives.complete(completes_objective)


func _set_flame(lit: bool) -> void:
	var flame := get_node_or_null(flame_light_path)
	if flame is Light3D:
		(flame as Light3D).visible = lit
	elif flame is Node3D:
		(flame as Node3D).visible = lit


func save_data() -> Dictionary:
	return {"lit": GameManager.has_flag(sets_flag) or Objectives.is_completed(completes_objective)}


func load_data(data: Dictionary) -> void:
	if bool(data.get("lit", false)):
		GameManager.set_flag(sets_flag)
		enabled = false
		monitorable = false
		_set_flame(true)
	else:
		_set_flame(false)
