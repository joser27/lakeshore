class_name TriggerZone
extends Area3D
## Scripted-beat volume: fires subtitles, flags, objectives, audio, and a
## signal when the player walks in. The backbone of set-piece horror moments.
##
## Always instance `scenes/props/trigger_zone.tscn` — never add a bare Area3D.
## Resize the child CollisionShape3D (or swap its shape) for the volume you want.

signal triggered(body: Node3D)
signal exited(body: Node3D)

@export var one_shot := true
@export var enabled := true
## Only fires if this story flag is already set.
@export var required_flag := ""
## Never fires again once this flag is set.
@export var blocked_by_flag := ""

@export_group("Effects")
@export var sets_flag := ""
@export_multiline var subtitle := ""
@export var subtitle_duration := 3.5
@export_multiline var hint := ""
@export var sound: AudioStream
@export var camera_trauma := 0.0
@export var fear_delta := 0.0

@export_group("Objectives")
@export var adds_objective := ""
@export var completes_objective := ""

var _fired := false


func _ready() -> void:
	# Layers are also set on the packed scene; reassert so overrides stay valid.
	collision_layer = 32  # layer 6: trigger
	collision_mask = 2  # layer 2: player
	monitoring = true
	monitorable = false
	add_to_group("persistent")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	if Engine.is_editor_hint():
		return
	if get_node_or_null("CollisionShape3D") == null:
		push_warning("TriggerZone '%s' has no CollisionShape3D child — instance scenes/props/trigger_zone.tscn." % name)


func _on_body_entered(body: Node3D) -> void:
	if not enabled or (one_shot and _fired):
		return
	if not body.is_in_group("player"):
		return
	if not required_flag.is_empty() and not GameManager.has_flag(required_flag):
		return
	if not blocked_by_flag.is_empty() and GameManager.has_flag(blocked_by_flag):
		return

	_fired = true
	if not sets_flag.is_empty():
		GameManager.set_flag(sets_flag)
	if not subtitle.is_empty():
		EventBus.subtitle_requested.emit(subtitle, subtitle_duration)
	if not hint.is_empty():
		EventBus.hint_requested.emit(hint, subtitle_duration)
	if sound:
		Audio.play_sfx_3d(sound, global_position, -2.0)
	if not adds_objective.is_empty():
		Objectives.add(adds_objective)
	if not completes_objective.is_empty():
		Objectives.complete(completes_objective)
	if camera_trauma > 0.0 and body.has_method("add_trauma"):
		body.call("add_trauma", camera_trauma)
	if not is_zero_approx(fear_delta) and "fear" in body:
		body.set("fear", float(body.get("fear")) + fear_delta)

	triggered.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		exited.emit(body)


func save_data() -> Dictionary:
	return {"fired": _fired}


func load_data(data: Dictionary) -> void:
	_fired = data.get("fired", false)
