class_name FishingHoleInteractable
extends Interactable
## Ice hole: requires the fishing rod. Starts the hybrid fishing minigame.
## Catch order is hardcoded for the opening beat:
##   1) sodden boot  2) severed arm (slow wrongness)  3) lake fish (completes objective)

const CATCH_FLAG := "fishing_catch_count"
const ARM_STINGER := preload("res://assets/audio/sfx/piano-jump-scare-stinger.wav")

@export var completes_objective := "start_fishing"
@export var required_objective := "start_fishing"
@export var unlock_flag := "drilled_fishing_hole"
@export var minigame_path: NodePath = NodePath("")

var _busy := false
var _minigame: FishingMinigame

## Index → item id. After the fish, further catches stay fish if re-enabled.
var _catch_ids: PackedStringArray = PackedStringArray(["boot", "severed_arm", "lake_fish"])


func _ready() -> void:
	super._ready()
	one_shot = false
	display_name = "Ice Hole"
	prompt_verb = "Fish"
	required_item_id = "fishing_rod"
	consume_required_item = false
	blocked_message = "Need the fishing rod for this."
	use_subtitle = ""
	sets_flag = ""
	add_to_group("persistent")
	add_to_group("fishing_hole")
	call_deferred("_bind_minigame")
	call_deferred("_apply_unlock_state")
	if not EventBus.objective_added.is_connected(_on_objective_changed):
		EventBus.objective_added.connect(_on_objective_changed)
	if not EventBus.objective_completed.is_connected(_on_objective_changed):
		EventBus.objective_completed.connect(_on_objective_changed)


func _bind_minigame() -> void:
	if not minigame_path.is_empty():
		_minigame = get_node_or_null(minigame_path) as FishingMinigame
	if _minigame == null:
		_minigame = get_tree().get_first_node_in_group("fishing_minigame") as FishingMinigame


func _on_objective_changed(_objective: Resource = null) -> void:
	_apply_unlock_state()


func _catch_count() -> int:
	return int(GameManager.get_flag(CATCH_FLAG, 0))


func _apply_unlock_state() -> void:
	var drilled := unlock_flag.is_empty() or GameManager.has_flag(unlock_flag)
	if not drilled:
		_set_usable(false)
		return
	# Keep fishing available through storm survival / dinner (rod + food loop).
	var tasked := (
		required_objective.is_empty()
		or Objectives.is_active(required_objective)
		or Objectives.is_active("weather_the_storm")
		or Objectives.is_active("cook_dinner")
		or Objectives.is_completed(required_objective)
	)
	_set_usable(tasked)


func _set_usable(can_use: bool) -> void:
	enabled = can_use
	monitorable = can_use


func can_interact(interactor: Node) -> bool:
	if _busy:
		return false
	return super.can_interact(interactor)


func _perform(_interactor: Node) -> void:
	if _busy:
		return
	_bind_minigame()
	if _minigame == null:
		push_warning("FishingHoleInteractable: no FishingMinigame found")
		EventBus.subtitle_requested.emit("Line's down but something's wrong with the gear.", 2.5)
		return
	_busy = true
	GameManager.set_state(GameManager.State.CUTSCENE)
	if not _minigame.session_finished.is_connected(_on_session_finished):
		_minigame.session_finished.connect(_on_session_finished, CONNECT_ONE_SHOT)
	_minigame.begin_session()


func _on_session_finished(success: bool) -> void:
	if not success:
		_busy = false
		GameManager.set_state(GameManager.State.PLAYING)
		_apply_unlock_state()
		return
	_resolve_catch()


func _resolve_catch() -> void:
	var index := mini(_catch_count(), _catch_ids.size() - 1)
	var item_id := _catch_ids[index]
	match item_id:
		"boot":
			await _toss_back_boot()
		"severed_arm":
			await _play_arm_wrongness()
			await _arm_storm_talk()
			await _drop_arm_by_hole()
		"lake_fish":
			await _grant_catch(item_id, "Fish. Actual fish. For a second this feels normal.", false)
		_:
			await _grant_catch(item_id, "Something's on. Come on…", false)

	GameManager.set_flag(CATCH_FLAG, _catch_count() + 1)

	if item_id == "lake_fish":
		GameManager.set_flag("caught_first_fish")
		if not completes_objective.is_empty() and not Objectives.is_completed(completes_objective):
			Objectives.add(completes_objective)
			Objectives.complete(completes_objective)
		# cook_dinner unlocks via start_fishing.unlocks
	elif item_id == "severed_arm":
		GameManager.set_flag("found_severed_arm")

	_apply_unlock_state()
	_busy = false
	GameManager.set_state(GameManager.State.PLAYING)


func _toss_back_boot() -> void:
	EventBus.subtitle_requested.emit("A boot? Jesus. Full of silt.", 2.5)
	await get_tree().create_timer(1.0, true, false, true).timeout
	EventBus.subtitle_requested.emit("Junk. I'm tossing it back.", 2.5)
	await get_tree().create_timer(1.2, true, false, true).timeout


func _arm_storm_talk() -> void:
	EventBus.subtitle_requested.emit("I should call somebody. County. Troopers. Anyone.", 4.0)
	await get_tree().create_timer(3.2, true, false, true).timeout
	EventBus.subtitle_requested.emit("I can't. Storm's eating the roads. Phone's a dead brick.", 4.5)
	await get_tree().create_timer(3.6, true, false, true).timeout
	EventBus.subtitle_requested.emit("Fine. I wait it out. Stay in the tent. Keep the fire. Survive.", 4.5)
	await get_tree().create_timer(3.4, true, false, true).timeout
	EventBus.subtitle_requested.emit("And I keep fishing. Hunger doesn't care what's under that ice.", 4.5)
	await get_tree().create_timer(2.8, true, false, true).timeout


## Blackout, put the arm by the hole, free the player's hands.
func _drop_arm_by_hole() -> void:
	EventBus.subtitle_requested.emit("I can't keep holding this.", 2.5)
	await get_tree().create_timer(1.2, true, false, true).timeout

	await GameManager.fade_out(0.35)
	_place_held_item_in_world("severed_arm", global_position + Vector3(1.5, 0.02, 0.7))
	await get_tree().create_timer(0.4, true, false, true).timeout
	await GameManager.fade_in(0.7)

	EventBus.subtitle_requested.emit("There. By the hole. Hands free — I need to fish.", 3.5)
	await get_tree().create_timer(1.4, true, false, true).timeout


## Remove an item from either hand and spawn its pickup at world_pos.
func _place_held_item_in_world(item_id: String, world_pos: Vector3) -> void:
	var inventory := _player_inventory()
	if inventory == null or not inventory.has_item(item_id):
		return
	var item := inventory.get_item(item_id)
	if item == null:
		return
	for hand in ["left", "right"]:
		var held := inventory.get_item_in_hand(hand)
		if held and held.id == item_id:
			inventory.take_from_hand(hand)
			break
	if item.pickup_scene == null:
		return
	var prop := item.pickup_scene.instantiate() as Node3D
	if prop == null:
		return
	var parent := get_tree().current_scene
	if parent == null:
		prop.queue_free()
		return
	parent.add_child(prop)
	prop.global_position = world_pos
	prop.rotation.y = randf_range(0.0, TAU)


## Immediate inventory add with no await — used so the arm appears as the scare starts.
func _put_in_hand_now(item_id: String) -> bool:
	var item := ItemDatabase.get_item(item_id)
	var inventory := _player_inventory()
	if item == null or inventory == null:
		return false
	if not inventory.has_free_hand_for(item):
		EventBus.subtitle_requested.emit("Hands are full — don't drop it — I got it.", 2.5)
		# Free the non-rod hand if needed so the scare prop can show.
		_make_room_for_catch(inventory, item)
	var old_sub := item.pickup_subtitle
	item.pickup_subtitle = ""
	var ok := inventory.add_item(item, 1)
	item.pickup_subtitle = old_sub
	return ok


func _make_room_for_catch(inventory: Inventory, incoming: ItemData) -> void:
	if inventory.has_free_hand_for(incoming):
		return
	# Prefer clearing the left (carry) hand so the rod can stay.
	for hand in ["left", "right"]:
		var held := inventory.get_item_in_hand(hand)
		if held == null:
			continue
		if held.id == "fishing_rod":
			continue
		if held.droppable and held.pickup_scene:
			# Drop at feet so nothing is deleted.
			var prop := held.pickup_scene.instantiate() as Node3D
			inventory.take_from_hand(hand)
			if prop:
				var parent := get_tree().current_scene
				if parent:
					parent.add_child(prop)
					var player := get_tree().get_first_node_in_group("player") as Node3D
					if player:
						prop.global_position = player.global_position + Vector3(0.4, 0.05, 0.2)
			return
		inventory.take_from_hand(hand)
		return


func _grant_catch(item_id: String, line: String, skip_default_pickup_line: bool) -> void:
	var item := ItemDatabase.get_item(item_id)
	var inventory := _player_inventory()
	if item == null or inventory == null:
		return

	# Keep play simple: clear a non-rod hand instead of forcing a manual drop.
	if not inventory.has_free_hand_for(item):
		_make_room_for_catch(inventory, item)
	if not inventory.has_free_hand_for(item):
		if not line.is_empty():
			EventBus.subtitle_requested.emit(line, 3.0)
			await get_tree().create_timer(0.8, true, false, true).timeout
		EventBus.subtitle_requested.emit("Dammit — can't hold it. Back in the hole.", 3.0)
		await get_tree().create_timer(1.0, true, false, true).timeout
		return

	var old_sub := item.pickup_subtitle
	if skip_default_pickup_line or not line.is_empty():
		item.pickup_subtitle = ""
	inventory.add_item(item, 1)
	item.pickup_subtitle = old_sub

	if not line.is_empty():
		EventBus.subtitle_requested.emit(line, 3.5)
		await get_tree().create_timer(0.8, true, false, true).timeout


func _play_arm_wrongness() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("add_trauma"):
		player.call("add_trauma", 0.55)
	if player and "fear" in player:
		player.set("fear", clampf(float(player.get("fear")) + 0.55, 0.0, 1.0))

	EventBus.subtitle_requested.emit("Tip just bowed… something pale's coming up.", 3.0)
	await get_tree().create_timer(1.8, true, false, true).timeout

	await GameManager.fade_out(0.25)
	await get_tree().create_timer(0.65, true, false, true).timeout
	# Hand appears under black so it's the first thing you see when light returns.
	_put_in_hand_now("severed_arm")
	await GameManager.fade_in(0.55)

	# Stinger hits as vision returns.
	Audio.play_sfx(ARM_STINGER, 2.0)
	if player and player.has_method("add_trauma"):
		player.call("add_trauma", 0.9)

	EventBus.subtitle_requested.emit("Oh shit— what the hell is that?!", 4.5)
	await get_tree().create_timer(1.1, true, false, true).timeout
	EventBus.subtitle_requested.emit("That's an arm. Somebody's arm. Still wet.", 4.5)
	await get_tree().create_timer(2.2, true, false, true).timeout


func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory


func save_data() -> Dictionary:
	return {
		"caught_fish": Objectives.is_completed(completes_objective),
		"catch_count": _catch_count(),
	}


func load_data(data: Dictionary) -> void:
	GameManager.set_flag(CATCH_FLAG, int(data.get("catch_count", 0)))
	if bool(data.get("caught_fish", false)):
		GameManager.set_flag("caught_first_fish")
		_set_usable(false)
	else:
		_apply_unlock_state()
