class_name Inventory
extends Node
## Two-slot inventory: left hand and right hand. That is the whole inventory —
## whatever you carry is what's in your hands.

signal changed()

const HANDS := ["right", "left"]

## hand -> { "item": ItemData, "count": int } or absent when empty
var _hands: Dictionary = {}


func add_item(item: ItemData, count: int = 1) -> bool:
	if item == null or count <= 0:
		return false

	# Stack onto an existing hand that already holds this item.
	var existing_hand := _hand_holding(item.id)
	if not existing_hand.is_empty():
		if not item.stackable:
			EventBus.item_use_failed.emit("Already carrying %s" % item.display_name)
			return false
		var slot: Dictionary = _hands[existing_hand]
		slot["count"] = mini(int(slot["count"]) + count, maxi(item.max_stack, 1))
		_emit_pickup_feedback(item)
		changed.emit()
		return true

	var preferred := _preferred_hand(item)
	var hand := _first_empty([preferred, _other_hand(preferred)])
	if hand.is_empty():
		EventBus.item_use_failed.emit("Both hands are full. Press G to drop.")
		return false

	_hands[hand] = {"item": item, "count": count}
	if item.edible and item.eat_bites > 0:
		_hands[hand]["bites_left"] = item.eat_bites
		_hands[hand]["eat_ready_at"] = 0.0
	_emit_pickup_feedback(item)
	if hand != preferred:
		EventBus.hint_requested.emit("%s — free hand" % item.display_name, 1.8)
	EventBus.item_added.emit(item)
	changed.emit()
	return true


func remove_item(id: String, count: int = 1) -> bool:
	var hand := _hand_holding(id)
	if hand.is_empty():
		return false
	var slot: Dictionary = _hands[hand]
	slot["count"] = int(slot["count"]) - count
	if int(slot["count"]) <= 0:
		_hands.erase(hand)
	EventBus.item_removed.emit(id)
	changed.emit()
	return true


## Clears a specific hand and returns the ItemData (count collapsed to one drop).
func take_from_hand(hand: String) -> ItemData:
	if not _hands.has(hand):
		return null
	var slot: Dictionary = _hands[hand]
	var item: ItemData = slot["item"]
	_hands.erase(hand)
	EventBus.item_removed.emit(item.id)
	changed.emit()
	return item


## Drops every droppable hand item into the world. Returns dropped ItemData list.
func drop_all_held_items() -> Array[ItemData]:
	var dropped: Array[ItemData] = []
	for hand in HANDS:
		if not _hands.has(hand):
			continue
		var item: ItemData = _hands[hand]["item"]
		if item == null or not item.droppable:
			continue
		if item.pickup_scene == null:
			EventBus.item_use_failed.emit("Can't set that down.")
			continue
		_hands.erase(hand)
		EventBus.item_removed.emit(item.id)
		dropped.append(item)
	if not dropped.is_empty():
		changed.emit()
	return dropped


func get_item_in_hand(hand: String) -> ItemData:
	if not _hands.has(hand):
		return null
	return _hands[hand]["item"] as ItemData


func get_hand_count(hand: String) -> int:
	if not _hands.has(hand):
		return 0
	return int(_hands[hand]["count"])


func has_free_hand_for(item: ItemData) -> bool:
	if item == null:
		return false
	var existing := _hand_holding(item.id)
	if not existing.is_empty():
		if not item.stackable:
			return false
		return get_count(item.id) < maxi(item.max_stack, 1)
	return not _first_empty([_preferred_hand(item), _other_hand(_preferred_hand(item))]).is_empty()


func has_item(id: String) -> bool:
	return not _hand_holding(id).is_empty()


func get_count(id: String) -> int:
	var hand := _hand_holding(id)
	if hand.is_empty():
		return 0
	return int(_hands[hand]["count"])


func get_item(id: String) -> ItemData:
	var hand := _hand_holding(id)
	if hand.is_empty():
		return null
	return _hands[hand]["item"] as ItemData


## Prefer left (food hand), then right. Returns empty if none edible.
func find_edible_hand() -> String:
	for hand in ["left", "right"]:
		if not _hands.has(hand):
			continue
		var item: ItemData = _hands[hand]["item"]
		if item and item.edible and item.eat_bites > 0:
			return hand
	return ""


## One bite of whatever edible is held. Returns:
##   {ok, item, bites_left, finished, reason}
## `reason` is set when ok is false ("cooldown", "none", …).
func try_bite() -> Dictionary:
	var hand := find_edible_hand()
	if hand.is_empty():
		return {"ok": false, "reason": "none"}

	var slot: Dictionary = _hands[hand]
	var item: ItemData = slot["item"]
	var now := Time.get_ticks_msec() * 0.001
	var ready_at := float(slot.get("eat_ready_at", 0.0))
	if now < ready_at:
		return {"ok": false, "reason": "cooldown", "item": item, "bites_left": int(slot.get("bites_left", item.eat_bites))}

	var left := int(slot.get("bites_left", item.eat_bites)) - 1
	slot["bites_left"] = left
	slot["eat_ready_at"] = now + maxf(item.eat_cooldown, 0.0)
	var finished := left <= 0
	if finished:
		_hands.erase(hand)
		EventBus.item_removed.emit(item.id)
	changed.emit()
	return {
		"ok": true,
		"item": item,
		"bites_left": maxi(left, 0),
		"finished": finished,
		"reason": "",
	}


func get_items() -> Array:
	var result: Array = []
	for hand in HANDS:
		if _hands.has(hand):
			result.append(_hands[hand]["item"])
	return result


func clear() -> void:
	_hands.clear()
	changed.emit()


func get_save_data() -> Dictionary:
	var data := {}
	for hand in HANDS:
		if not _hands.has(hand):
			continue
		var slot: Dictionary = _hands[hand]
		var item: ItemData = slot["item"]
		var entry := {"id": item.id, "count": int(slot["count"])}
		if slot.has("bites_left"):
			entry["bites_left"] = int(slot["bites_left"])
		data[hand] = entry
	return data


func load_save_data(data: Dictionary) -> void:
	_hands.clear()
	# New format: { "right": {"id": "...", "count": 1}, "left": {...} }
	for hand in HANDS:
		if not data.has(hand):
			continue
		var entry = data[hand]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item := ItemDatabase.get_item(str(entry.get("id", "")))
		if item:
			var slot := {"item": item, "count": int(entry.get("count", 1))}
			if item.edible and item.eat_bites > 0:
				slot["bites_left"] = int(entry.get("bites_left", item.eat_bites))
				slot["eat_ready_at"] = 0.0
			_hands[hand] = slot
	# Legacy format fallback: { "knife": 1, "batteries": 2 }
	if _hands.is_empty():
		for key: String in data.keys():
			if key in HANDS:
				continue
			var item := ItemDatabase.get_item(key)
			if item == null:
				continue
			add_item(item, int(data[key]))
	changed.emit()


func _preferred_hand(item: ItemData) -> String:
	var hand := str(item.hold_hand)
	if hand != "left" and hand != "right":
		return "right"
	return hand


func _other_hand(hand: String) -> String:
	return "left" if hand == "right" else "right"


func _first_empty(order: Array) -> String:
	for hand in order:
		if not _hands.has(str(hand)):
			return str(hand)
	return ""


func _hand_holding(id: String) -> String:
	for hand in HANDS:
		if not _hands.has(hand):
			continue
		var item: ItemData = _hands[hand]["item"]
		if item and item.id == id:
			return hand
	return ""


func _emit_pickup_feedback(item: ItemData) -> void:
	if item.pickup_sound:
		Audio.play_sfx(item.pickup_sound, -4.0)
	if not item.pickup_subtitle.is_empty():
		EventBus.subtitle_requested.emit(item.pickup_subtitle, 3.0)
