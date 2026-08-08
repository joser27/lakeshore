extends Node
## Slot-based JSON saves.
##
## World objects opt in by joining the "persistent" group and implementing
## `save_data() -> Dictionary` and `load_data(data: Dictionary) -> void`.

const SAVE_DIR := "user://saves"
const SAVE_FORMAT_VERSION := 1
const PERSISTENT_GROUP := "persistent"

var current_slot := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func save_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(save_path(slot))


func delete_save(slot: int) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(save_path(slot))


func save_game(slot: int = -1) -> bool:
	if slot < 0:
		slot = current_slot
	var data := {
		"version": SAVE_FORMAT_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"playtime": Time.get_ticks_msec() / 1000.0,
		"game": GameManager.get_save_data(),
		"objectives": Objectives.get_save_data(),
		"world": _collect_world_data(),
	}
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("get_save_data"):
		data["player"] = player.get_save_data()

	var file := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: could not write slot %d (%s)" % [slot, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	current_slot = slot
	EventBus.save_completed.emit(slot)
	return true


func load_game(slot: int = -1) -> bool:
	if slot < 0:
		slot = current_slot
	if not has_save(slot):
		return false
	var file := FileAccess.open(save_path(slot), FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveManager: slot %d is corrupt" % slot)
		return false

	var data: Dictionary = parsed
	GameManager.load_save_data(data.get("game", {}))
	Objectives.load_save_data(data.get("objectives", {}))

	var level_path: String = data.get("game", {}).get("level_path", "")
	if not level_path.is_empty():
		await GameManager.change_level(level_path)

	_apply_world_data(data.get("world", {}))
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("load_save_data") and data.has("player"):
		player.load_save_data(data["player"])

	current_slot = slot
	EventBus.load_completed.emit(slot)
	return true


## Metadata for the "continue" button and save slot list, without loading.
func peek_save(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var file := FileAccess.open(save_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _collect_world_data() -> Dictionary:
	var result := {}
	var root := get_tree().current_scene
	if root == null:
		return result
	for node in get_tree().get_nodes_in_group(PERSISTENT_GROUP):
		if not node.has_method("save_data"):
			continue
		var key := String(root.get_path_to(node))
		result[key] = node.save_data()
	return result


func _apply_world_data(world: Dictionary) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	for key: String in world.keys():
		var node := root.get_node_or_null(NodePath(key))
		if node and node.has_method("load_data"):
			node.load_data(world[key])
