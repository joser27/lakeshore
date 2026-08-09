class_name FirewoodChopInteractable
extends Interactable
## Dead wood wedged in a snag. Requires the camping knife; hold to cut free.
## Only interactable while the get_firewood objective is active.

@export var reward_item: ItemData
@export var reward_item_id := "firewood"
@export var reward_count := 1
@export var advances_objective := "get_firewood"
@export var required_objective := "get_firewood"
@export var branch_visual_path: NodePath = NodePath("../WedgedWood")
@export var hold_seconds := 3.2


func _ready() -> void:
	super._ready()
	hold_duration = hold_seconds
	one_shot = true
	display_name = "Wedged Branch"
	prompt_verb = "Cut"
	required_item_id = "knife"
	consume_required_item = false
	blocked_message = "Need a knife for this."
	sets_flag = "firewood_cut"
	use_subtitle = "Bark peels. Dry wood scrapes the blade."
	add_to_group("persistent")
	if not EventBus.objective_added.is_connected(_on_objectives_changed):
		EventBus.objective_added.connect(_on_objectives_changed)
	if not EventBus.objective_completed.is_connected(_on_objectives_changed):
		EventBus.objective_completed.connect(_on_objectives_changed)
	call_deferred("_apply_state")


func _on_objectives_changed(_objective: Resource = null) -> void:
	_apply_state()


func _resolve_reward() -> ItemData:
	if reward_item != null:
		return reward_item
	if reward_item_id.is_empty():
		return null
	return ItemDatabase.get_item(reward_item_id)


func _apply_state() -> void:
	if GameManager.has_flag(sets_flag) or Objectives.is_completed(advances_objective):
		_set_branch_present(false)
		_set_usable(false)
		return

	_set_branch_present(true)
	var tasked := required_objective.is_empty() or Objectives.is_active(required_objective)
	_set_usable(tasked)


func _set_usable(can_use: bool) -> void:
	enabled = can_use
	monitorable = can_use


func can_interact(interactor: Node) -> bool:
	if not enabled:
		return false
	if not required_objective.is_empty() and not Objectives.is_active(required_objective):
		return false
	return super.can_interact(interactor)


func _perform(interactor: Node) -> void:
	if not required_objective.is_empty() and not Objectives.is_active(required_objective):
		return
	var inventory := _find_inventory(interactor)
	var reward := _resolve_reward()
	if inventory == null or reward == null:
		push_warning("FirewoodChopInteractable: missing inventory or reward item")
		return
	if not inventory.add_item(reward, reward_count):
		return
	_set_branch_present(false)
	_set_usable(false)
	if not advances_objective.is_empty():
		Objectives.advance(advances_objective)


func _set_branch_present(present: bool) -> void:
	var branch := get_node_or_null(branch_visual_path)
	if branch is Node3D:
		(branch as Node3D).visible = present


func save_data() -> Dictionary:
	return {"cut": GameManager.has_flag(sets_flag) or Objectives.is_completed(advances_objective)}


func load_data(data: Dictionary) -> void:
	if bool(data.get("cut", false)):
		GameManager.set_flag(sets_flag)
		_set_branch_present(false)
		_set_usable(false)
	else:
		_apply_state()
