class_name Stalker
extends CharacterBody3D
## Minimal pursuer AI: patrol -> investigate -> chase -> search.
##
## Needs a baked NavigationRegion3D in the level. Works with an invisible
## capsule until a real model exists.

signal state_changed(new_state: int)
signal player_caught(player: Node3D)

enum State { IDLE, PATROL, INVESTIGATE, CHASE, SEARCH }

@export_group("Movement")
@export var patrol_speed := 1.4
@export var chase_speed := 4.2
@export var turn_speed := 6.0
@export var acceleration := 8.0

@export_group("Senses")
@export var sight_range := 18.0
@export var sight_angle_degrees := 70.0
@export var hearing_range := 22.0
## Seconds of unbroken sight before it commits to a chase.
@export var detection_time := 0.45
## Seconds it keeps hunting after losing sight.
@export var lose_interest_time := 8.0
@export var catch_distance := 1.3

@export_group("Patrol")
@export var patrol_points: Array[NodePath] = []
@export var wait_at_point := 2.0

@export_group("Audio")
@export var chase_music: AudioStream
@export var detect_sound: AudioStream

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var eyes: Node3D = $Eyes

var state: State = State.PATROL
var target: Node3D

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _detection := 0.0
var _lost_timer := 0.0
var _wait_timer := 0.0
var _patrol_index := 0
var _last_known_position := Vector3.ZERO


func _ready() -> void:
	add_to_group("threat")
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.8
	agent.avoidance_enabled = false
	target = get_tree().get_first_node_in_group("player")
	_advance_patrol()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player")

	_update_senses(delta)
	_update_state(delta)
	_move(delta)


func _update_senses(delta: float) -> void:
	if target == null:
		return
	var sees := can_see_target()
	if sees:
		_detection = minf(_detection + delta, detection_time)
		_last_known_position = target.global_position
		_lost_timer = 0.0
		if _detection >= detection_time and state != State.CHASE:
			_on_detected()
	else:
		_detection = maxf(_detection - delta * 0.5, 0.0)
		if state == State.CHASE:
			_lost_timer += delta
			if _lost_timer >= lose_interest_time:
				set_state(State.SEARCH)


func can_see_target() -> bool:
	if target == null:
		return false
	var origin := eyes.global_position
	var to_target: Vector3 = target.global_position + Vector3.UP * 1.4 - origin
	if to_target.length() > sight_range:
		return false
	var forward := -global_basis.z
	if rad_to_deg(forward.angle_to(to_target.normalized())) > sight_angle_degrees * 0.5:
		return false

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + to_target, 1 | 2)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	var hit_node := hit["collider"] as Node
	return hit_node == target or target.is_ancestor_of(hit_node)


## Call from noise sources (doors, dropped props, gunfire).
func hear_noise(world_position: Vector3, loudness: float = 1.0) -> void:
	if global_position.distance_to(world_position) > hearing_range * loudness:
		return
	if state == State.CHASE:
		return
	_last_known_position = world_position
	set_state(State.INVESTIGATE)


func _on_detected() -> void:
	set_state(State.CHASE)
	if detect_sound:
		Audio.play_sfx_3d(detect_sound, global_position, 0.0, 1.0, 60.0)
	if chase_music:
		Audio.play_music(chase_music, 0.5)


func _update_state(delta: float) -> void:
	match state:
		State.IDLE:
			pass
		State.PATROL:
			if agent.is_navigation_finished():
				_wait_timer -= delta
				if _wait_timer <= 0.0:
					_advance_patrol()
		State.INVESTIGATE, State.SEARCH:
			agent.target_position = _last_known_position
			if agent.is_navigation_finished():
				_wait_timer -= delta
				if _wait_timer <= 0.0:
					set_state(State.PATROL)
		State.CHASE:
			if target:
				agent.target_position = target.global_position
				if global_position.distance_to(target.global_position) <= catch_distance:
					_catch()


func _move(delta: float) -> void:
	var speed := chase_speed if state == State.CHASE else patrol_speed
	if state == State.IDLE or agent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
		move_and_slide()
		return

	var next_point := agent.get_next_path_position()
	var direction := (next_point - global_position)
	direction.y = 0.0
	direction = direction.normalized()

	velocity.x = lerpf(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = lerpf(velocity.z, direction.z * speed, acceleration * delta)

	if direction.length_squared() > 0.01:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, turn_speed * delta)

	move_and_slide()


func _advance_patrol() -> void:
	if patrol_points.is_empty():
		set_state(State.IDLE)
		return
	_patrol_index = (_patrol_index + 1) % patrol_points.size()
	var point := get_node_or_null(patrol_points[_patrol_index]) as Node3D
	if point:
		agent.target_position = point.global_position
	_wait_timer = wait_at_point


func set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	_wait_timer = wait_at_point
	if new_state == State.PATROL:
		_advance_patrol()
	elif new_state != State.CHASE:
		Audio.stop_music(1.5)
	state_changed.emit(new_state)


func _catch() -> void:
	if target == null:
		return
	player_caught.emit(target)
	GameManager.game_over("caught")
	set_state(State.IDLE)
