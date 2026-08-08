class_name Interactor
extends RayCast3D
## Camera-mounted probe that finds and triggers Interactables.

@export var max_distance := 2.6
## Layers 1 (world) + 3 (interactable): world geometry blocks line of sight.
@export_flags_3d_physics var probe_mask := 1 | 4

var current: Interactable = null

var _hold_time := 0.0
var _holding := false


func _ready() -> void:
	target_position = Vector3(0, 0, -max_distance)
	collision_mask = probe_mask
	collide_with_areas = true
	collide_with_bodies = true
	enabled = true


func _physics_process(delta: float) -> void:
	if not GameManager.is_playing():
		_set_current(null)
		return

	force_raycast_update()
	var found := _resolve(get_collider())
	if found and not found.enabled:
		found = null
	_set_current(found)

	if current == null:
		_cancel_hold()
		return

	if Input.is_action_just_pressed("interact"):
		if current.hold_duration <= 0.0:
			current.interact(self)
		else:
			_holding = true
			_hold_time = 0.0
	elif _holding and Input.is_action_pressed("interact"):
		_hold_time += delta
		EventBus.interaction_hold_progress.emit(clampf(_hold_time / current.hold_duration, 0.0, 1.0))
		if _hold_time >= current.hold_duration:
			current.interact(self)
			_cancel_hold()
	elif _holding:
		_cancel_hold()


func _cancel_hold() -> void:
	if _holding:
		EventBus.interaction_hold_progress.emit(0.0)
	_holding = false
	_hold_time = 0.0


func _set_current(value: Interactable) -> void:
	if value == current:
		return
	if current:
		current.set_focused(false)
	current = value
	if current:
		current.set_focused(true)
	_cancel_hold()
	EventBus.interaction_target_changed.emit(current)


## Walks up a few parents so a mesh or body inside an Interactable still works.
func _resolve(collider: Object) -> Interactable:
	var node := collider as Node
	var depth := 0
	while node and depth < 3:
		if node is Interactable:
			return node as Interactable
		node = node.get_parent()
		depth += 1
	return null


func get_player() -> Node:
	var node: Node = self
	while node:
		if node.is_in_group("player"):
			return node
		node = node.get_parent()
	return null
