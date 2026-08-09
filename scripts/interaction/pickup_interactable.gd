class_name PickupInteractable
extends Interactable
## Collectable world item. Removes its own visual once taken.
## Prefer `item_id` over embedding ItemData resources — that avoids circular
## loads with ItemData.pickup_scene (tres → tscn → tres).

@export var item: ItemData
@export var item_id := ""
@export var quantity := 1
## Node hidden/freed on pickup. Defaults to the parent prop.
@export var visual_path: NodePath = NodePath("..")
@export var free_parent_on_pickup := true
## Objective advanced when picked up (id from res://resources/objectives).
@export var advances_objective := ""

var taken := false


func _ready() -> void:
	super()
	add_to_group("persistent")
	one_shot = true
	prompt_verb = "Take"
	_resolve_item()
	if item and display_name == "Object":
		display_name = item.display_name


func _resolve_item() -> void:
	if item != null:
		return
	if item_id.is_empty():
		return
	item = ItemDatabase.get_item(item_id)


func can_interact(interactor: Node) -> bool:
	return not taken and super(interactor)


func _perform(interactor: Node) -> void:
	_resolve_item()
	if item == null:
		push_warning("PickupInteractable: no item for '%s'" % item_id)
		return
	var inventory := _find_inventory(interactor)
	if inventory == null:
		push_warning("PickupInteractable: no Inventory found on %s" % interactor)
		return
	if not inventory.add_item(item, quantity):
		return
	taken = true
	if not advances_objective.is_empty():
		Objectives.advance(advances_objective)
	_hide_visual()


func _hide_visual() -> void:
	var visual := get_node_or_null(visual_path)
	if visual == null:
		queue_free()
		return
	if free_parent_on_pickup:
		visual.queue_free()
	elif visual is Node3D:
		(visual as Node3D).visible = false
		enabled = false


func save_data() -> Dictionary:
	return {"taken": taken}


func load_data(data: Dictionary) -> void:
	taken = data.get("taken", false)
	if taken:
		enabled = false
		_hide_visual()
