class_name CookFishInteractable
extends Interactable
## Lit stove: fry a lake fish in the pan minigame, then put the cooked fish
## in your hand to eat. Completes cook_dinner when the pan finishes — eating
## is a free bite afterwards.

@export var completes_objective := "cook_dinner"
@export var required_objective := "cook_dinner"
@export var stove_lit_flag := "stove_lit"
@export var cooked_item_id := "cooked_fish"
@export var flame_light_path: NodePath = NodePath("../Flame")
@export var minigame_path: NodePath = NodePath("")

var _busy := false
var _minigame: CookingMinigame


func _ready() -> void:
	super._ready()
	one_shot = true
	display_name = "Stove"
	prompt_verb = "Fry"
	required_item_id = "lake_fish"
	consume_required_item = true
	blocked_message = "Need a fish to fry."
	use_subtitle = ""
	# Flag for stove-done is cooked_first_fish; ate_first_fish is set on last bite.
	sets_flag = ""
	add_to_group("persistent")
	if not EventBus.objective_added.is_connected(_on_objective_changed):
		EventBus.objective_added.connect(_on_objective_changed)
	if not EventBus.objective_completed.is_connected(_on_objective_changed):
		EventBus.objective_completed.connect(_on_objective_changed)
	call_deferred("_bind_minigame")
	call_deferred("_apply_state")


func _bind_minigame() -> void:
	if not minigame_path.is_empty():
		_minigame = get_node_or_null(minigame_path) as CookingMinigame
	if _minigame == null:
		_minigame = get_tree().get_first_node_in_group("cooking_minigame") as CookingMinigame


func _on_objective_changed(_objective: Resource = null) -> void:
	_apply_state()


func _apply_state() -> void:
	if _busy:
		return
	if (
		GameManager.has_flag("cooked_first_fish")
		or GameManager.has_flag("ate_first_fish")
		or Objectives.is_completed(completes_objective)
	):
		enabled = false
		monitorable = false
		return
	var lit := stove_lit_flag.is_empty() or GameManager.has_flag(stove_lit_flag)
	var tasked := required_objective.is_empty() or Objectives.is_active(required_objective)
	_set_usable(lit and tasked)


func _set_usable(can_use: bool) -> void:
	enabled = can_use
	monitorable = can_use


func can_interact(interactor: Node) -> bool:
	if _busy:
		return false
	if not GameManager.has_flag(stove_lit_flag):
		return false
	return super.can_interact(interactor)


func _on_blocked(_interactor: Node) -> void:
	if not GameManager.has_flag(stove_lit_flag):
		EventBus.subtitle_requested.emit("Stove's cold. Gotta light it first.", 2.5)
		return
	super._on_blocked(_interactor)


func _perform(_interactor: Node) -> void:
	if _busy:
		return
	_set_flame(true)
	_bind_minigame()
	if _minigame == null:
		push_warning("CookFishInteractable: no CookingMinigame found")
		await _plate("perfect")
		return

	_busy = true
	GameManager.set_state(GameManager.State.CUTSCENE)
	EventBus.subtitle_requested.emit("Pan's hot. Don't burn it.", 2.5)
	if not _minigame.session_finished.is_connected(_on_session_finished):
		_minigame.session_finished.connect(_on_session_finished, CONNECT_ONE_SHOT)
	_minigame.begin_session()


func _on_session_finished(quality: String) -> void:
	_busy = false
	GameManager.set_state(GameManager.State.PLAYING)
	await _plate(quality)


func _plate(quality: String) -> void:
	match quality:
		"perfect":
			EventBus.subtitle_requested.emit("Skin's crisp, white all the way through. Perfect.", 3.5)
		"burnt":
			EventBus.subtitle_requested.emit("Charred black on one side. Nice work, chef.", 3.5)
		_:
			EventBus.subtitle_requested.emit("Pulled it early. Still cold in the middle.", 3.5)
	await get_tree().create_timer(1.4, true, false, true).timeout

	_put_cooked_in_hand()
	EventBus.hint_requested.emit("Click or E to eat — three bites.", 4.5)

	GameManager.set_flag("cooked_first_fish")
	GameManager.set_flag("dinner_quality", quality)

	if not completes_objective.is_empty():
		Objectives.add(completes_objective)
		Objectives.complete(completes_objective)

	enabled = false
	monitorable = false


func _put_cooked_in_hand() -> void:
	var item := ItemDatabase.get_item(cooked_item_id)
	var inventory := _player_inventory()
	if item == null or inventory == null:
		return
	if not inventory.has_free_hand_for(item):
		_make_room(inventory, item)
	var old_sub := item.pickup_subtitle
	item.pickup_subtitle = ""
	inventory.add_item(item, 1)
	item.pickup_subtitle = old_sub


func _make_room(inventory: Inventory, incoming: ItemData) -> void:
	if inventory.has_free_hand_for(incoming):
		return
	for hand in ["left", "right"]:
		var held := inventory.get_item_in_hand(hand)
		if held == null:
			continue
		if held.droppable and held.pickup_scene:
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


func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory


func _set_flame(lit: bool) -> void:
	var flame := get_node_or_null(flame_light_path)
	if flame is Light3D:
		(flame as Light3D).visible = lit
	elif flame is Node3D:
		(flame as Node3D).visible = lit


func save_data() -> Dictionary:
	return {
		"cooked": GameManager.has_flag("cooked_first_fish") or Objectives.is_completed(completes_objective),
		"eaten": GameManager.has_flag("ate_first_fish"),
		"quality": GameManager.get_flag("dinner_quality", ""),
	}


func load_data(data: Dictionary) -> void:
	if bool(data.get("cooked", false)) or bool(data.get("eaten", false)):
		GameManager.set_flag("cooked_first_fish")
		if bool(data.get("eaten", false)):
			GameManager.set_flag("ate_first_fish")
		GameManager.set_flag("dinner_quality", data.get("quality", ""))
		enabled = false
		monitorable = false
		_set_flame(true)
	else:
		_apply_state()
