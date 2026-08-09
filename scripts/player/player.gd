class_name Player
extends CharacterBody3D
## First-person survival-horror controller: walk / sprint / crouch, stamina,
## head bob, camera trauma shake, and a fear value that drives presentation.

signal landed(fall_speed: float)

@export_group("Movement")
@export var walk_speed := 2.6 #2.6 default
@export var sprint_speed := 20.6
@export var crouch_speed := 1.35
@export var acceleration := 12.0
@export var air_acceleration := 3.0
@export var friction := 14.0
@export var jump_velocity := 4.0
@export var can_jump := true

@export_group("Stamina")
@export var max_stamina := 100.0
@export var stamina_drain := 20.0
@export var stamina_regen := 14.0
@export var stamina_regen_delay := 1.2
## Sprinting is blocked until stamina recovers above this fraction.
@export var exhausted_recovery := 0.25

@export_group("Camera")
@export var min_pitch := -89.0
@export var max_pitch := 89.0
@export var bob_frequency := 2.1
@export var bob_amplitude := 0.045
@export var sprint_fov_kick := 6.0

@export_group("Body")
@export var stand_height := 1.8
@export var crouch_height := 1.2
@export var eye_offset := 0.15

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_check: RayCast3D = $CeilingCheck

var stamina := 100.0
var is_crouching := false
var is_sprinting := false
var input_enabled := true
## 0.0 calm .. 1.0 terrified. Read by the camcorder overlay and audio.
var fear := 0.0: set = set_fear

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _bob_time := 0.0
var _trauma := 0.0
var _regen_timer := 0.0
var _exhausted := false
var _capsule: CapsuleShape3D
var _base_fov := 75.0
var _was_on_floor := true


func _ready() -> void:
	add_to_group("player")
	_capsule = body_shape.shape as CapsuleShape3D
	if _capsule:
		# Local copy so edits never leak into the shared .tscn resource.
		_capsule = _capsule.duplicate()
		body_shape.shape = _capsule
	stamina = max_stamina
	_base_fov = Settings.fov
	camera.fov = _base_fov
	_apply_height(stand_height, true)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.player_spawned.emit(self)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not GameManager.is_playing():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sensitivity: float = Settings.mouse_sensitivity
		var pitch_dir := 1.0 if Settings.invert_y else -1.0
		rotate_y(-motion.relative.x * sensitivity)
		head.rotate_x(pitch_dir * motion.relative.y * sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	elif event.is_action_pressed("jump") and can_jump and is_on_floor() and not is_crouching:
		velocity.y = jump_velocity
	elif event.is_action_pressed("drop"):
		_try_drop_held()
		get_viewport().set_input_as_handled()


func _try_drop_held() -> void:
	var inventory := get_node_or_null("Inventory") as Inventory
	if inventory == null:
		return
	var items := inventory.drop_all_held_items()
	if items.is_empty():
		return
	var parent := get_tree().current_scene
	if parent == null:
		for item in items:
			inventory.add_item(item, 1)
		return

	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	else:
		forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.001:
		right = right.normalized()
	else:
		right = Vector3.RIGHT

	var names: PackedStringArray = PackedStringArray()
	for i in items.size():
		var item := items[i]
		var prop := item.pickup_scene.instantiate() as Node3D
		if prop == null:
			inventory.add_item(item, 1)
			continue
		parent.add_child(prop)
		# Fan drops slightly so knife + firewood don't stack in one spot.
		var side := right * (0.2 if i == 0 else -0.2) if items.size() > 1 else Vector3.ZERO
		prop.global_position = global_position + forward * 0.85 + side + Vector3.UP * 0.05
		prop.rotation.y = rotation.y
		names.append(item.display_name)

	if names.is_empty():
		return
	if names.size() == 1:
		EventBus.hint_requested.emit("Dropped %s" % names[0], 1.8)
	else:
		EventBus.hint_requested.emit("Dropped %s" % ", ".join(names), 2.0)


func _physics_process(delta: float) -> void:
	var playing := GameManager.is_playing() and input_enabled

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif not _was_on_floor:
		var impact: float = absf(velocity.y)
		landed.emit(impact)
		add_trauma(clampf(impact / 12.0, 0.0, 0.4))
	_was_on_floor = is_on_floor()

	var input_dir := Vector2.ZERO
	if playing:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	_update_crouch(playing, delta)
	_update_stamina(playing, direction, delta)

	var speed := _current_speed()
	var accel := acceleration if is_on_floor() else air_acceleration
	if direction.is_zero_approx():
		var damping := friction if is_on_floor() else air_acceleration
		velocity.x = move_toward(velocity.x, 0.0, damping * delta)
		velocity.z = move_toward(velocity.z, 0.0, damping * delta)
	else:
		velocity.x = lerpf(velocity.x, direction.x * speed, accel * delta)
		velocity.z = lerpf(velocity.z, direction.z * speed, accel * delta)

	move_and_slide()
	_update_camera(delta)


func _current_speed() -> float:
	if is_crouching:
		return crouch_speed
	return sprint_speed if is_sprinting else walk_speed


func _update_crouch(playing: bool, delta: float) -> void:
	var wants_crouch := is_crouching
	if playing:
		if Settings.toggle_crouch:
			if Input.is_action_just_pressed("crouch"):
				wants_crouch = not is_crouching
		else:
			wants_crouch = Input.is_action_pressed("crouch")

	# Never stand up into geometry.
	if not wants_crouch and is_crouching and ceiling_check.is_colliding():
		wants_crouch = true

	is_crouching = wants_crouch
	var target_height := crouch_height if is_crouching else stand_height
	_apply_height(target_height, false, delta)


func _apply_height(target_height: float, instant: bool = false, delta: float = 0.0) -> void:
	if _capsule == null:
		return
	var new_height := target_height if instant else lerpf(_capsule.height, target_height, minf(delta * 12.0, 1.0))
	_capsule.height = new_height
	body_shape.position.y = new_height * 0.5
	head.position.y = new_height - eye_offset


func _update_stamina(playing: bool, direction: Vector3, delta: float) -> void:
	var wants_sprint := (
		playing
		and Input.is_action_pressed("sprint")
		and not is_crouching
		and not direction.is_zero_approx()
		and not _exhausted
	)
	is_sprinting = wants_sprint and stamina > 0.0

	if is_sprinting:
		stamina = maxf(stamina - stamina_drain * delta, 0.0)
		_regen_timer = stamina_regen_delay
		if is_zero_approx(stamina):
			_exhausted = true
	else:
		_regen_timer = maxf(_regen_timer - delta, 0.0)
		if is_zero_approx(_regen_timer):
			stamina = minf(stamina + stamina_regen * delta, max_stamina)
		if _exhausted and stamina >= max_stamina * exhausted_recovery:
			_exhausted = false

	EventBus.player_stamina_changed.emit(stamina, max_stamina)


func _update_camera(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var bob_scale: float = Settings.head_bob_strength

	if is_on_floor() and planar_speed > 0.3:
		_bob_time += delta * planar_speed * bob_frequency
	else:
		_bob_time = lerpf(_bob_time, 0.0, delta * 4.0)

	var bob := Vector3(
		cos(_bob_time * 0.5) * bob_amplitude * 1.2,
		sin(_bob_time) * bob_amplitude,
		0.0
	) * bob_scale

	_trauma = maxf(_trauma - delta * 1.4, 0.0)
	var shake_power: float = _trauma * _trauma * Settings.camera_shake_strength
	var shake := Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	) * shake_power * 0.06

	camera.position = camera.position.lerp(bob + shake, delta * 12.0)
	camera.rotation.z = lerpf(camera.rotation.z, shake.x * 0.5, delta * 10.0)

	var target_fov: float = _base_fov + (sprint_fov_kick if is_sprinting else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 6.0)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func set_fear(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, fear):
		return
	fear = value
	EventBus.fear_changed.emit(fear)


func teleport_to(target: Transform3D) -> void:
	velocity = Vector3.ZERO
	global_transform = target
	head.rotation.x = 0.0


func _on_settings_changed() -> void:
	_base_fov = Settings.fov


func get_save_data() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"pitch": head.rotation.x,
		"stamina": stamina,
		"fear": fear,
	}


func load_save_data(data: Dictionary) -> void:
	var pos: Array = data.get("position", [])
	if pos.size() == 3:
		global_position = Vector3(pos[0], pos[1], pos[2])
	rotation.y = data.get("yaw", rotation.y)
	head.rotation.x = data.get("pitch", head.rotation.x)
	stamina = data.get("stamina", max_stamina)
	set_fear(data.get("fear", 0.0))
