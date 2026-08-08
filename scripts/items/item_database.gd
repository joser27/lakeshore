class_name ItemDatabase
extends RefCounted
## Lazy lookup of every ItemData under res://resources/items/, keyed by id.
##
## Lets saves store item ids instead of resource paths.

const ITEM_DIR := "res://resources/items"

static var _items: Dictionary = {}
static var _loaded := false


static func get_item(id: String) -> ItemData:
	_ensure_loaded()
	return _items.get(id)


static func all_items() -> Array:
	_ensure_loaded()
	return _items.values()


static func reload() -> void:
	_loaded = false
	_items.clear()
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(ITEM_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		var clean := file_name.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var res: Resource = load("%s/%s" % [ITEM_DIR, clean])
		if res is ItemData:
			var item: ItemData = res
			var key := item.id if not item.id.is_empty() else clean.get_basename()
			_items[key] = item
