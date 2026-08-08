class_name DoorInteractable
extends Interactable
## Swinging door. Place this Area3D under the hinge pivot it should rotate.

@export var pivot_path: NodePath = NodePath("..")
@export var open_angle := 95.0
@export var open_duration := 0.85
@export var start_open := false
@export var locked := false
## Item that unlocks it. Empty means it can never be unlocked by the player.
@export var key_item_id := ""
@export var unlock_subtitle := "The key turns."
## Swings away from whoever opened it instead of always the same way.
@export var swing_away_from_user := true

@export_group("Door Audio")
@export var open_sound: AudioStream
@export var close_sound: AudioStream
@export var locked_sound: AudioStream

var is_open := false

var _pivot: Node3D
var _closed_yaw := 0.0
var _tween: Tween


func _ready() -> void:
	super()
	add_to_group("persistent")
	if display_name == "Object":
		display_name = "Door"
	_pivot = get_node_or_null(pivot_path) as Node3D
	if _pivot:
		_closed_yaw = _pivot.rotation.y
	if start_open:
		set_open(true, true)


func get_prompt() -> String:
	if locked:
		return "Locked  %s" % display_name
	return "%s %s" % ["Close" if is_open else "Open", display_name]


func can_interact(interactor: Node) -> bool:
	if not super(interactor):
		return false
	if locked and not _has_key(interactor):
		return false
	return true


func _perform(interactor: Node) -> void:
	if locked:
		locked = false
		if not unlock_subtitle.is_empty():
			EventBus.subtitle_requested.emit(unlock_subtitle, 2.5)
	var direction := 1.0
	if swing_away_from_user and interactor is Node3D and _pivot:
		var to_user: Vector3 = (interactor as Node3D).global_position - _pivot.global_position
		direction = -signf(_pivot.global_basis.z.dot(to_user))
		if is_zero_approx(direction):
			direction = 1.0
	set_open(not is_open, false, direction)


func _on_blocked(interactor: Node) -> void:
	if locked:
		if locked_sound:
			Audio.play_sfx_3d(locked_sound, global_position, -3.0)
		EventBus.interaction_blocked.emit("It's locked.")
		EventBus.subtitle_requested.emit("It's locked.", 2.0)
		return
	super(interactor)


func set_open(value: bool, instant: bool = false, direction: float = 1.0) -> void:
	is_open = value
	if _pivot == null:
		return

	var target_yaw := _closed_yaw + (deg_to_rad(open_angle) * direction if value else 0.0)
	if instant:
		_pivot.rotation.y = target_yaw
		return

	if _tween and _tween.is_running():
		_tween.kill()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_pivot, "rotation:y", target_yaw, open_duration)

	var sound := open_sound if value else close_sound
	if sound:
		Audio.play_sfx_3d(sound, global_position, -3.0)


func _has_key(interactor: Node) -> bool:
	if key_item_id.is_empty():
		return false
	var inventory := _find_inventory(interactor)
	return inventory != null and inventory.has_item(key_item_id)


func save_data() -> Dictionary:
	return {"open": is_open, "locked": locked, "enabled": enabled}


func load_data(data: Dictionary) -> void:
	locked = data.get("locked", locked)
	enabled = data.get("enabled", enabled)
	set_open(data.get("open", false), true)
