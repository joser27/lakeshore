class_name ObjectiveCompass
extends Control
## Thin top-of-screen heading bar. A tick slides toward the active
## objective waypoint (group `objective_waypoint`).

@onready var track: ColorRect = $Track
@onready var tick: ColorRect = $Tick
@onready var center_notch: ColorRect = $CenterNotch

## Degrees of heading span represented by the full track width.
@export var heading_span_degrees := 100.0
@export var edge_fade := true

var _active := false
var _waypoint: Node3D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if not EventBus.objective_added.is_connected(_on_objectives_changed):
		EventBus.objective_added.connect(_on_objectives_changed)
	if not EventBus.objective_completed.is_connected(_on_objectives_changed):
		EventBus.objective_completed.connect(_on_objectives_changed)
	call_deferred("_refresh_target")


func _on_objectives_changed(_objective: Resource = null) -> void:
	_refresh_target()


func _refresh_target() -> void:
	_waypoint = null
	var current := Objectives.get_current()
	if current == null:
		_set_active(false)
		return
	for node in get_tree().get_nodes_in_group("objective_waypoint"):
		if node is Node3D and str(node.get("objective_id")) == current.id:
			_waypoint = node as Node3D
			break
	_set_active(_waypoint != null)


func _set_active(value: bool) -> void:
	_active = value
	visible = value


func _process(_delta: float) -> void:
	if not _active or _waypoint == null or not is_instance_valid(_waypoint):
		if _active:
			_refresh_target()
		return
	if not GameManager.is_playing():
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return

	var to_target := _waypoint.global_position - player.global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		tick.modulate.a = 0.35
		_place_tick(0.0)
		return

	# Godot yaw: +Y is CCW; screen compass wants + = right, so flip delta.
	var target_yaw := atan2(-to_target.x, -to_target.z)
	var delta_yaw := wrapf(target_yaw - player.global_rotation.y, -PI, PI)
	var half_span := deg_to_rad(heading_span_degrees) * 0.5
	var t := clampf(-delta_yaw / half_span, -1.0, 1.0)
	_place_tick(t)

	if edge_fade:
		# Dim when the mark is jammed against either edge (target behind / far aside).
		var edge := absf(t)
		tick.modulate.a = lerpf(0.95, 0.45, clampf((edge - 0.75) / 0.25, 0.0, 1.0))
	else:
		tick.modulate.a = 0.95


func _place_tick(normalized: float) -> void:
	# normalized: -1 left edge .. 0 center .. 1 right edge
	var track_w := track.size.x
	if track_w <= 1.0:
		track_w = track.get_rect().size.x
	var center_x := track.position.x + track_w * 0.5
	var half := track_w * 0.5 - tick.size.x * 0.5
	tick.position.x = center_x + normalized * half - tick.size.x * 0.5
	tick.position.y = track.position.y + (track.size.y - tick.size.y) * 0.5
