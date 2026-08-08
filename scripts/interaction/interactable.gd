class_name Interactable
extends Area3D
## Base class for anything the player can look at and use.
##
## Put this on collision layer 3 ("interactable"). Subclasses override
## `_perform(interactor)`; the base class handles prompts, gating, hold
## duration bookkeeping, and one-shot behaviour.

signal interacted(interactor: Node)
signal focused()
signal unfocused()

@export var display_name := "Object"
@export var prompt_verb := "Use"
@export var enabled := true
## Disables itself after a single successful interaction.
@export var one_shot := false
## Seconds the interact key must be held. 0 = instant.
@export var hold_duration := 0.0

@export_group("Gating")
## Item id that must be in the inventory (empty = no requirement).
@export var required_item_id := ""
## Story flag that must be set before this can be used.
@export var required_flag := ""
@export var blocked_message := "It won't budge."
## Consumes the required item on success.
@export var consume_required_item := false

@export_group("Feedback")
@export var use_sound: AudioStream
@export var blocked_sound: AudioStream
## Subtitle shown after a successful interaction.
@export_multiline var use_subtitle := ""
## Story flag set after a successful interaction.
@export var sets_flag := ""

var is_focused := false


func _ready() -> void:
	collision_layer = 4  # layer 3: interactable
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group("interactable")


## Prompt text shown in the HUD, e.g. "Open Cabin Door".
func get_prompt() -> String:
	return "%s %s" % [prompt_verb, display_name]


func can_interact(interactor: Node) -> bool:
	if not enabled:
		return false
	if not required_flag.is_empty() and not GameManager.has_flag(required_flag):
		return false
	if not required_item_id.is_empty():
		var inventory := _find_inventory(interactor)
		if inventory == null or not inventory.has_item(required_item_id):
			return false
	return true


func interact(interactor: Node) -> void:
	if not enabled:
		return
	if not can_interact(interactor):
		_on_blocked(interactor)
		return

	if consume_required_item and not required_item_id.is_empty():
		var inventory := _find_inventory(interactor)
		if inventory:
			inventory.remove_item(required_item_id)

	_perform(interactor)

	if not sets_flag.is_empty():
		GameManager.set_flag(sets_flag)
	if not use_subtitle.is_empty():
		EventBus.subtitle_requested.emit(use_subtitle, 3.0)
	if use_sound:
		Audio.play_sfx_3d(use_sound, global_position, -4.0)

	interacted.emit(interactor)
	EventBus.interaction_performed.emit(self)

	if one_shot:
		enabled = false
		set_focused(false)


## Override in subclasses.
func _perform(_interactor: Node) -> void:
	pass


func _on_blocked(_interactor: Node) -> void:
	if blocked_sound:
		Audio.play_sfx_3d(blocked_sound, global_position, -4.0)
	if not blocked_message.is_empty():
		EventBus.interaction_blocked.emit(blocked_message)
		EventBus.subtitle_requested.emit(blocked_message, 2.5)


func set_focused(value: bool) -> void:
	if value == is_focused:
		return
	is_focused = value
	if value:
		focused.emit()
	else:
		unfocused.emit()


func _find_inventory(interactor: Node) -> Node:
	if interactor == null:
		return null
	var owner_node: Node = interactor
	while owner_node:
		var inventory := owner_node.get_node_or_null("Inventory")
		if inventory:
			return inventory
		owner_node = owner_node.get_parent()
	return null
