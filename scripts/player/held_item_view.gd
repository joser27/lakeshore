class_name HeldItemView
extends Node3D
## First-person arms mirror the two-slot inventory (left / right hand).

@onready var arms_root: Node3D = $Arms
@onready var right_arm: Node3D = $Arms/RightArm
@onready var left_arm: Node3D = $Arms/LeftArm
@onready var right_anchor: Node3D = $Arms/RightHoldAnchor
@onready var left_anchor: Node3D = $Arms/LeftHoldAnchor

var _inventory: Inventory
var _right_prop: Node3D
var _left_prop: Node3D
var _right_item_id := ""
var _left_item_id := ""


func _ready() -> void:
	arms_root.visible = false
	right_arm.visible = false
	left_arm.visible = false
	call_deferred("_bind_inventory")


func _bind_inventory() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_inventory = player.get_node_or_null("Inventory") as Inventory
	if _inventory == null:
		return
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)
	_on_inventory_changed()


func _on_inventory_changed() -> void:
	if _inventory == null:
		return

	var right_item := _inventory.get_item_in_hand("right")
	var left_item := _inventory.get_item_in_hand("left")
	arms_root.visible = right_item != null or left_item != null
	_sync_hand(right_item, true)
	_sync_hand(left_item, false)


func _sync_hand(item: ItemData, is_right: bool) -> void:
	var arm := right_arm if is_right else left_arm
	var current_id := _right_item_id if is_right else _left_item_id
	var current_prop := _right_prop if is_right else _left_prop

	if item == null:
		_clear_hand(is_right)
		arm.visible = false
		return

	arm.visible = true
	if item.id == current_id and current_prop != null and is_instance_valid(current_prop):
		return
	_spawn_held_prop(item, is_right)


func _spawn_held_prop(item: ItemData, is_right: bool) -> void:
	_clear_hand(is_right)
	if is_right:
		_right_item_id = item.id
	else:
		_left_item_id = item.id

	if item.world_scene == null:
		return
	var instance := item.world_scene.instantiate()
	if not (instance is Node3D):
		instance.queue_free()
		return
	var prop := instance as Node3D
	var anchor := right_anchor if is_right else left_anchor
	anchor.add_child(prop)
	prop.position = Vector3.ZERO
	prop.rotation = Vector3.ZERO
	if is_right:
		_right_prop = prop
	else:
		_left_prop = prop


func _clear_hand(is_right: bool) -> void:
	if is_right:
		if _right_prop and is_instance_valid(_right_prop):
			_right_prop.queue_free()
		_right_prop = null
		_right_item_id = ""
	else:
		if _left_prop and is_instance_valid(_left_prop):
			_left_prop.queue_free()
		_left_prop = null
		_left_item_id = ""
