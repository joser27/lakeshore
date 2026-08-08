class_name FootstepComponent
extends Node3D
## Distance-driven footsteps with per-surface audio.
##
## Silent until SurfaceSoundSet resources are assigned, so it is safe to run
## before any audio exists.

@export var player_path: NodePath = NodePath("..")
@export var ground_ray_path: NodePath = NodePath("GroundRay")
@export var sound_sets: Array[SurfaceSoundSet] = []
@export var default_surface := "default"

@export_group("Cadence")
@export var walk_step_distance := 2.0
@export var sprint_step_distance := 2.6
@export var crouch_step_distance := 2.4
@export var crouch_volume_offset := -8.0

var _player: CharacterBody3D
var _ground_ray: RayCast3D
var _distance := 0.0
var _sets_by_name: Dictionary = {}


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_ground_ray = get_node_or_null(ground_ray_path) as RayCast3D
	for set_resource in sound_sets:
		if set_resource:
			_sets_by_name[set_resource.surface_name] = set_resource
	if _player and _player.has_signal("landed"):
		_player.connect("landed", _on_landed)


func _physics_process(delta: float) -> void:
	if _player == null or not _player.is_on_floor():
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.4:
		_distance = maxf(_distance - delta, 0.0)
		return

	_distance += speed * delta
	if _distance >= _step_distance():
		_distance = 0.0
		play_step()


func _step_distance() -> float:
	if _player.get("is_crouching"):
		return crouch_step_distance
	if _player.get("is_sprinting"):
		return sprint_step_distance
	return walk_step_distance


func play_step() -> void:
	var sound_set := _current_set()
	if sound_set == null:
		return
	var volume := sound_set.volume_db
	if _player and _player.get("is_crouching"):
		volume += crouch_volume_offset
	Audio.play_sfx_3d(sound_set.random_step(), global_position, volume, sound_set.random_pitch(), 25.0)


func _on_landed(fall_speed: float) -> void:
	var sound_set := _current_set()
	if sound_set == null or sound_set.landing == null:
		return
	var volume: float = sound_set.volume_db + clampf(fall_speed * 0.4, 0.0, 6.0)
	Audio.play_sfx_3d(sound_set.landing, global_position, volume, sound_set.random_pitch(), 30.0)


func current_surface() -> String:
	if _ground_ray and _ground_ray.is_colliding():
		var collider := _ground_ray.get_collider()
		if collider and collider.has_meta("surface"):
			return String(collider.get_meta("surface"))
	return default_surface


func _current_set() -> SurfaceSoundSet:
	var surface := current_surface()
	if _sets_by_name.has(surface):
		return _sets_by_name[surface]
	return _sets_by_name.get(default_surface)
