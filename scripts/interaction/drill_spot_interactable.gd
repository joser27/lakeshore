class_name DrillSpotInteractable
extends Interactable
## Requires the hand drill. Hold to "cut" a hole: blackout, then reveal the CSG hole.

@export var completes_objective := "drill_the_hole"
@export var hole_group := "ice_hole"
@export var marker_group := "drill_marker"
@export var blackout_hold := 0.55
@export var hold_seconds := 3.5

var _busy := false


func _ready() -> void:
	super._ready()
	hold_duration = hold_seconds
	one_shot = true
	display_name = "Marked Ice"
	prompt_verb = "Drill"
	required_item_id = "hand_drill"
	consume_required_item = true
	blocked_message = "Need the hand drill for this."
	sets_flag = "drilled_fishing_hole"
	use_subtitle = ""
	add_to_group("persistent")
	call_deferred("_apply_initial_state")


func _apply_initial_state() -> void:
	if GameManager.has_flag(sets_flag) or Objectives.is_completed(completes_objective):
		_set_hole_present(true)
		enabled = false
	else:
		_set_hole_present(false)
		enabled = true


func _perform(_interactor: Node) -> void:
	if _busy:
		return
	_busy = true
	_run_drill()


func _run_drill() -> void:
	GameManager.set_state(GameManager.State.CUTSCENE)
	await GameManager.fade_out(0.5)
	_set_hole_present(true)
	if not completes_objective.is_empty():
		Objectives.add(completes_objective)
		Objectives.complete(completes_objective)
	if blackout_hold > 0.0:
		await get_tree().create_timer(blackout_hold, true, false, true).timeout
	await GameManager.fade_in(0.7)
	EventBus.subtitle_requested.emit("Black water. Cold climbs the metal.", 3.5)
	GameManager.set_state(GameManager.State.PLAYING)
	_busy = false


func save_data() -> Dictionary:
	return {"drilled": GameManager.has_flag(sets_flag) or not enabled}


func load_data(data: Dictionary) -> void:
	if bool(data.get("drilled", false)):
		_set_hole_present(true)
		enabled = false
	else:
		_set_hole_present(false)
		enabled = true


func _set_hole_present(present: bool) -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(hole_group):
		if is_instance_valid(node):
			_set_node_present(node, present)
	for node in get_tree().get_nodes_in_group(marker_group):
		if is_instance_valid(node):
			_set_node_present(node, not present)


func _set_node_present(node: Node, present: bool) -> void:
	if node is Node3D:
		(node as Node3D).visible = present
	if node is Area3D:
		(node as Area3D).monitoring = present
		# Keep triggers findable by the interactor ray while enabled.
		(node as Area3D).monitorable = present
	if node is CSGShape3D:
		var csg := node as CSGShape3D
		csg.visible = present
		# Toggling a CSG subtraction can leave a stale mesh — nudge the combiner.
		var parent := csg.get_parent()
		if parent is CSGCombiner3D:
			var combiner := parent as CSGCombiner3D
			var had_collision := combiner.use_collision
			combiner.use_collision = false
			combiner.use_collision = had_collision
	for child in node.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not present
