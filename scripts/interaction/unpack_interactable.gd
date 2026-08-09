class_name UnpackInteractable
extends Interactable
## Hold-to-unpack beat: fades to black, reveals camp gear, completes an objective.

@export var completes_objective := "unpack_camp"
## Nodes in this group are hidden until unpack finishes.
@export var gear_group := "camp_gear"
## Brief hold on full black after gear appears, before fading back in.
@export var blackout_hold := 0.45

var _busy := false


func _ready() -> void:
	super._ready()
	hold_duration = 4.0
	one_shot = true
	display_name = "Backpack"
	prompt_verb = "Unpack"
	sets_flag = "camp_unpacked"
	use_subtitle = ""
	add_to_group("persistent")

	# Defer so every camp_gear node is registered before we hide them.
	call_deferred("_apply_initial_packed_state")


func _apply_initial_packed_state() -> void:
	# Fresh scene entry always packs the tent. Save restore re-applies via load_data.
	_reveal_all(false)
	enabled = true


func _perform(_interactor: Node) -> void:
	if _busy:
		return
	_busy = true
	_run_unpack()


func _run_unpack() -> void:
	GameManager.set_state(GameManager.State.CUTSCENE)
	await GameManager.fade_out(0.55)
	_reveal_all(true)
	if not completes_objective.is_empty():
		# Level grants the objective after intro_delay; add first so early unpack still completes.
		Objectives.add(completes_objective)
		Objectives.complete(completes_objective)
	if blackout_hold > 0.0:
		await get_tree().create_timer(blackout_hold, true, false, true).timeout
	await GameManager.fade_in(0.75)
	EventBus.subtitle_requested.emit("Gear laid out. Feels a little emptier out here.", 3.5)
	GameManager.set_state(GameManager.State.PLAYING)
	_busy = false


func save_data() -> Dictionary:
	return {"unpacked": GameManager.has_flag(sets_flag) or Objectives.is_completed(completes_objective)}


func load_data(data: Dictionary) -> void:
	if bool(data.get("unpacked", false)):
		_reveal_all(true)
		enabled = false
	else:
		_reveal_all(false)
		enabled = true


func _reveal_all(present: bool) -> void:
	if gear_group.is_empty() or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(gear_group):
		if is_instance_valid(node):
			_set_gear_present(node, present)


func _set_gear_present(node: Node, present: bool) -> void:
	node.visible = present
	_set_collisions_enabled(node, present)


func _set_collisions_enabled(node: Node, collisions_on: bool) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not collisions_on
	elif node is CSGShape3D:
		var csg := node as CSGShape3D
		if not csg.has_meta("_unpack_had_collision"):
			csg.set_meta("_unpack_had_collision", csg.use_collision)
		csg.use_collision = collisions_on and bool(csg.get_meta("_unpack_had_collision"))
	elif node is CollisionObject3D:
		var body := node as CollisionObject3D
		if not body.has_meta("_unpack_collision_layer"):
			body.set_meta("_unpack_collision_layer", body.collision_layer)
		body.collision_layer = int(body.get_meta("_unpack_collision_layer")) if collisions_on else 0

	for child in node.get_children():
		_set_collisions_enabled(child, collisions_on)
