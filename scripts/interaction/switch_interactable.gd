class_name SwitchInteractable
extends Interactable
## Light switch / generator / breaker. Toggles any number of Light3D nodes
## and emits a signal other systems can hook into.

signal toggled(is_on: bool)

@export var start_on := false
@export var light_paths: Array[NodePath] = []
## Extra nodes shown while on and hidden while off (glowing meshes, etc).
@export var emissive_paths: Array[NodePath] = []
@export var toggle_sound: AudioStream

var is_on := false


func _ready() -> void:
	super()
	add_to_group("persistent")
	prompt_verb = "Flip"
	set_on(start_on, true)


func get_prompt() -> String:
	return "%s %s" % ["Turn off" if is_on else "Turn on", display_name]


func _perform(_interactor: Node) -> void:
	set_on(not is_on)


func set_on(value: bool, silent: bool = false) -> void:
	is_on = value
	for path in light_paths:
		var light := get_node_or_null(path) as Light3D
		if light:
			light.visible = value
	for path in emissive_paths:
		var node := get_node_or_null(path) as Node3D
		if node:
			node.visible = value
	if not silent and toggle_sound:
		Audio.play_sfx_3d(toggle_sound, global_position, -4.0)
	toggled.emit(value)


func save_data() -> Dictionary:
	return {"on": is_on}


func load_data(data: Dictionary) -> void:
	set_on(data.get("on", false), true)
