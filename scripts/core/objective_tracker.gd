extends Node
## Tracks the active task list ("Fears to Fathom" style chore objectives).

const OBJECTIVE_DIR := "res://resources/objectives"

var active: Array[ObjectiveData] = []
var completed: Array[String] = []
var _progress: Dictionary = {}
var _library: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_library()


func _load_library() -> void:
	var dir := DirAccess.open(OBJECTIVE_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		var clean := file_name.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var res: Resource = load("%s/%s" % [OBJECTIVE_DIR, clean])
		if res is ObjectiveData:
			var objective: ObjectiveData = res
			var key := objective.id if not objective.id.is_empty() else clean.get_basename()
			_library[key] = objective


func get_objective(id: String) -> ObjectiveData:
	return _library.get(id)


func add(objective_or_id: Variant) -> ObjectiveData:
	var objective := _resolve(objective_or_id)
	if objective == null:
		push_warning("Objectives: unknown objective '%s'" % str(objective_or_id))
		return null
	if active.has(objective) or completed.has(objective.id):
		return objective
	active.append(objective)
	_progress[objective.id] = 0
	EventBus.objective_added.emit(objective)
	_emit_intro_hint(objective)
	return objective


func _emit_intro_hint(objective: ObjectiveData) -> void:
	if objective.intro_hint.is_empty():
		return
	if not objective.intro_hint_unless_item.is_empty():
		var player := get_tree().get_first_node_in_group("player")
		if player:
			var inventory := player.get_node_or_null("Inventory") as Inventory
			if inventory and inventory.has_item(objective.intro_hint_unless_item):
				return
	EventBus.hint_requested.emit(objective.intro_hint, objective.intro_hint_duration)


func advance(objective_or_id: Variant, amount: int = 1) -> void:
	var objective := _resolve(objective_or_id)
	if objective == null or not active.has(objective):
		return
	var current: int = int(_progress.get(objective.id, 0)) + amount
	_progress[objective.id] = current
	EventBus.objective_progress_changed.emit(objective, current, objective.required_count)
	if current >= objective.required_count:
		complete(objective)


func complete(objective_or_id: Variant) -> void:
	var objective := _resolve(objective_or_id)
	if objective == null or not active.has(objective):
		return
	active.erase(objective)
	if not completed.has(objective.id):
		completed.append(objective.id)
	EventBus.objective_completed.emit(objective)
	for next_id in objective.unlocks:
		add(next_id)


func is_completed(id: String) -> bool:
	return completed.has(id)


func is_active(id: String) -> bool:
	var objective := get_objective(id)
	return objective != null and active.has(objective)


func get_progress(id: String) -> int:
	return int(_progress.get(id, 0))


func get_current() -> ObjectiveData:
	for objective in active:
		if not objective.hidden:
			return objective
	return null


func clear() -> void:
	active.clear()
	completed.clear()
	_progress.clear()


func _resolve(objective_or_id: Variant) -> ObjectiveData:
	if objective_or_id is ObjectiveData:
		return objective_or_id
	if objective_or_id is String:
		return _library.get(objective_or_id)
	return null


func get_save_data() -> Dictionary:
	var active_ids: Array[String] = []
	for objective in active:
		active_ids.append(objective.id)
	return {
		"active": active_ids,
		"completed": completed,
		"progress": _progress,
	}


func load_save_data(data: Dictionary) -> void:
	clear()
	for id: String in data.get("completed", []):
		completed.append(id)
	for id: String in data.get("active", []):
		var objective := _resolve(id)
		if objective:
			active.append(objective)
	_progress = data.get("progress", {})
