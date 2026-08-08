class_name Inventory
extends Node
## Simple id-keyed inventory. Add as a child named "Inventory" under the player.

signal changed()

@export var max_slots := 12

var _slots: Dictionary = {}  # id -> {"item": ItemData, "count": int}


func add_item(item: ItemData, count: int = 1) -> bool:
	if item == null:
		return false
	var key := item.id
	if _slots.has(key):
		if not item.stackable:
			EventBus.item_use_failed.emit("Already carrying %s" % item.display_name)
			return false
		var slot: Dictionary = _slots[key]
		slot["count"] = mini(int(slot["count"]) + count, maxi(item.max_stack, 1))
	else:
		if _slots.size() >= max_slots:
			EventBus.item_use_failed.emit("Your pockets are full.")
			return false
		_slots[key] = {"item": item, "count": count}

	if item.pickup_sound:
		Audio.play_sfx(item.pickup_sound, -4.0)
	if not item.pickup_subtitle.is_empty():
		EventBus.subtitle_requested.emit(item.pickup_subtitle, 3.0)
	EventBus.item_added.emit(item)
	changed.emit()
	return true


func remove_item(id: String, count: int = 1) -> bool:
	if not _slots.has(id):
		return false
	var slot: Dictionary = _slots[id]
	slot["count"] = int(slot["count"]) - count
	if int(slot["count"]) <= 0:
		_slots.erase(id)
	EventBus.item_removed.emit(id)
	changed.emit()
	return true


func has_item(id: String) -> bool:
	return _slots.has(id)


func get_count(id: String) -> int:
	return int(_slots[id]["count"]) if _slots.has(id) else 0


func get_item(id: String) -> ItemData:
	return _slots[id]["item"] if _slots.has(id) else null


func get_items() -> Array:
	var result: Array = []
	for key: String in _slots.keys():
		result.append(_slots[key]["item"])
	return result


func clear() -> void:
	_slots.clear()
	changed.emit()


func get_save_data() -> Dictionary:
	var data := {}
	for key: String in _slots.keys():
		data[key] = int(_slots[key]["count"])
	return data


func load_save_data(data: Dictionary) -> void:
	_slots.clear()
	for key: String in data.keys():
		var item := ItemDatabase.get_item(key)
		if item:
			_slots[key] = {"item": item, "count": int(data[key])}
	changed.emit()
