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
		if Input.is_action_just_pressed("interact"):
			_try_eat_held()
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


## Click / E with nothing targeted: bite whatever edible is in a hand.
func _try_eat_held() -> void:
	var player := get_player()
	if player == null:
		return
	var inventory := player.get_node_or_null("Inventory") as Inventory
	if inventory == null or inventory.find_edible_hand().is_empty():
		return

	var result := inventory.try_bite()
	if not bool(result.get("ok", false)):
		if str(result.get("reason", "")) == "cooldown":
			EventBus.hint_requested.emit("Chewing…", 1.2)
		return

	var item: ItemData = result.get("item")
	var finished := bool(result.get("finished", false))
	var left := int(result.get("bites_left", 0))

	if finished:
		var line := _finished_line(item)
		EventBus.subtitle_requested.emit(line, 3.5)
		if item and item.id == "cooked_fish":
			GameManager.set_flag("ate_first_fish")
		EventBus.hint_requested.emit("", 0.0)
	else:
		var line := item.bite_subtitle if item and not item.bite_subtitle.is_empty() else _default_bite_line(left)
		EventBus.subtitle_requested.emit(line, 2.2)
		EventBus.hint_requested.emit("Eat — %d more" % left, 2.0)


func _finished_line(item: ItemData) -> String:
	if item and item.id == "cooked_fish":
		match str(GameManager.get_flag("dinner_quality", "")):
			"burnt":
				return "Tastes like ash. Still eating it. Calories are calories."
			"raw":
				return "Chewy. Cold. Whatever — it's food and I'm starving."
			_:
				return "God. Hot. Greasy. Better than the alternative."
	if item and not item.finished_subtitle.is_empty():
		return item.finished_subtitle
	return "That's the last of it."


func _default_bite_line(bites_left: int) -> String:
	match bites_left:
		2:
			return "Hot. Greasy. Real food."
		1:
			return "Keep going — almost done."
		_:
			return "Another bite."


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
