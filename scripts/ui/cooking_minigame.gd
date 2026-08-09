class_name CookingMinigame
extends Control
## Frying the lake fish in a real physics pan.
##
## Mouse tilts the pan — gravity does the sliding.
## SPACE (or E) flicks the fish up so it turns over.
## Only the side touching the metal cooks, so the whole game is flip timing:
## pull a side off the heat once it's golden, before it chars.
##
## Grades: perfect (both sides golden) / burnt (a side charred) / raw (pulled early).
## Every grade still finishes the session — this must never dead-end the objective.

signal session_finished(quality: String)

enum Phase { IDLE, COOK, RESULT }

const RAW_COLOR := Color(0.82, 0.68, 0.6)
const GOLDEN_COLOR := Color(0.76, 0.5, 0.2)
const DARK_COLOR := Color(0.4, 0.22, 0.08)
const BURNT_COLOR := Color(0.09, 0.08, 0.07)

@onready var pan: AnimatableBody3D = $Stage/SubViewport/Pan
@onready var fish: RigidBody3D = $Stage/SubViewport/Fish
@onready var side_a_mesh: MeshInstance3D = $Stage/SubViewport/Fish/SideA
@onready var side_b_mesh: MeshInstance3D = $Stage/SubViewport/Fish/SideB
@onready var status_label: Label = $Panel/Status
@onready var help_label: Label = $Panel/Help
@onready var side_a_bg: ColorRect = $Panel/SideA
@onready var side_a_fill: ColorRect = $Panel/SideA/Fill
@onready var side_a_band: ColorRect = $Panel/SideA/Golden
@onready var side_b_bg: ColorRect = $Panel/SideB
@onready var side_b_fill: ColorRect = $Panel/SideB/Fill
@onready var side_b_band: ColorRect = $Panel/SideB/Golden

@export_group("Pan")
## Radians of tilt per pixel of mouse movement.
@export var tilt_sensitivity := 0.0022
## Hard limit so the fish can never be dumped straight off the edge.
@export var max_tilt := 0.3
## Tilt bleeds back to level at this fraction per second — keeps it lively.
@export var tilt_recenter := 1.4
## Gentle pull toward the pan centre. Stops slow drift off the rim.
@export var centering_force := 1.2

@export_group("Flip")
@export var flip_speed := 2.9
## Radians per second of spin. Tuned against airtime and angular damping so one
## flick lands a little either side of a half turn — enough wobble to feel real.
@export var flip_spin := 11.0
@export var flip_cooldown := 0.18

@export_group("Cooking")
## Doneness gained per second by whichever side is against the metal.
## At 0.17 a side turns golden in ~3.5s and chars ~2.5s after that.
@export var cook_rate := 0.17
## Below this a side is still raw.
@export var golden_min := 0.6
## At or past this the side is charred.
@export var burn_at := 1.0
## How square a side must lie to count as cooking (dot with world up).
@export var contact_dot := 0.45

var _phase: Phase = Phase.IDLE
var _tilt := Vector2.ZERO
var _side_a := 0.0
var _side_b := 0.0
var _flip_timer := 0.0
var _result_timer := 0.0
var _quality := "raw"
var _on_pan := false
## Blocks the interact press that opened the session from flipping immediately.
var _input_armed := false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	set_physics_process(false)
	fish.freeze = true
	# Own copies so runtime browning never writes back to the shared resource.
	_localise_material(side_a_mesh)
	_localise_material(side_b_mesh)
	add_to_group("cooking_minigame")


func _localise_material(mesh: MeshInstance3D) -> void:
	if mesh.material_override:
		mesh.material_override = mesh.material_override.duplicate()


func is_active() -> bool:
	return _phase != Phase.IDLE


func begin_session() -> void:
	visible = true
	_phase = Phase.COOK
	_side_a = 0.0
	_side_b = 0.0
	_tilt = Vector2.ZERO
	_flip_timer = 0.0
	_input_armed = false
	_quality = "raw"
	fish.freeze = false
	_reset_fish()
	_paint_fish()
	_draw_bars()
	status_label.text = "Fish is on"
	help_label.text = "Mouse tilts the pan — SPACE to flip. G takes it off."
	set_process(true)
	set_physics_process(true)
	_set_crosshair_visible(false)
	# This panel is the only voice while cooking.
	EventBus.hint_requested.emit("", 0.0)
	EventBus.subtitle_requested.emit("", 0.0)


func cancel_session() -> void:
	if _phase == Phase.IDLE:
		return
	_finish(_grade())


## Teleports through the physics server: this can be called mid-step by the
## stray-fish check, where assigning global_transform directly is unsafe.
func _reset_fish() -> void:
	pan.rotation = Vector3.ZERO
	var body := fish.get_rid()
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM,
			Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.0)))
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)


# --- Input ---

func _input(event: InputEvent) -> void:
	if _phase != Phase.COOK:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_tilt.x += motion.relative.x * tilt_sensitivity
		_tilt.y += motion.relative.y * tilt_sensitivity
		_tilt = _tilt.limit_length(max_tilt)


func _process(delta: float) -> void:
	if _phase == Phase.RESULT:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_hide_and_report()
		return

	if _phase != Phase.COOK:
		return

	if not _input_armed and not Input.is_action_pressed("interact"):
		_input_armed = true

	if Input.is_action_just_pressed("drop"):
		_finish(_grade())
		return

	if Input.is_action_just_pressed("skip_sequence"):
		_side_a = golden_min + 0.1
		_side_b = golden_min + 0.1
		_finish("perfect")
		return

	var flip_pressed := Input.is_action_just_pressed("jump")
	if not flip_pressed and _input_armed:
		flip_pressed = Input.is_action_just_pressed("interact")
	if flip_pressed:
		_try_flip()


# --- Simulation ---

func _physics_process(delta: float) -> void:
	if _phase != Phase.COOK:
		return

	_flip_timer = maxf(_flip_timer - delta, 0.0)

	# Tilt eases back to level so the pan never stays pinned at full lean.
	_tilt = _tilt.lerp(Vector2.ZERO, clampf(tilt_recenter * delta, 0.0, 1.0))
	pan.rotation = Vector3(_tilt.y, 0.0, -_tilt.x)

	_on_pan = pan in fish.get_colliding_bodies()

	if _on_pan:
		var offset := fish.global_position
		fish.apply_central_force(Vector3(-offset.x, 0.0, -offset.z) * centering_force)
		_cook(delta)

	_catch_stray_fish()
	_paint_fish()
	_draw_bars()
	_update_text()
	_check_end()


func _cook(delta: float) -> void:
	var up_dot := fish.global_transform.basis.y.dot(Vector3.UP)
	if up_dot > contact_dot:
		_side_b += cook_rate * delta
	elif up_dot < -contact_dot:
		_side_a += cook_rate * delta


## The pan has no rim, so a bad flick can send the fish over the side.
## Rather than fail the player, drop it back in and let them keep going.
func _catch_stray_fish() -> void:
	var pos := fish.global_position
	if pos.y > -0.5 and Vector2(pos.x, pos.z).length() < 0.6:
		return
	_reset_fish()
	status_label.modulate = Color(0.95, 0.8, 0.45, 1)
	status_label.text = "Nearly lost it"


func _try_flip() -> void:
	if _flip_timer > 0.0 or not _on_pan:
		return
	_flip_timer = flip_cooldown
	var axis := pan.global_transform.basis.x
	var lv := fish.linear_velocity
	fish.linear_velocity = Vector3(lv.x * 0.4, flip_speed, lv.z * 0.4)
	fish.angular_velocity = axis * (flip_spin * randf_range(0.92, 1.08)) + Vector3(0.0, randf_range(-1.0, 1.0), 0.0)


# --- Outcome ---

func _check_end() -> void:
	if _side_a >= burn_at or _side_b >= burn_at:
		_finish("burnt")
	elif _side_a >= golden_min and _side_b >= golden_min:
		_finish("perfect")


func _grade() -> String:
	if _side_a >= burn_at or _side_b >= burn_at:
		return "burnt"
	if _side_a >= golden_min and _side_b >= golden_min:
		return "perfect"
	return "raw"


func _finish(quality: String) -> void:
	_quality = quality
	_phase = Phase.RESULT
	_result_timer = 1.2
	set_physics_process(false)
	# _finish can arrive from _check_end mid-step, so park the body afterwards.
	fish.set_deferred("freeze", true)
	help_label.text = ""
	match quality:
		"perfect":
			status_label.modulate = Color(0.72, 0.93, 0.68, 1)
			status_label.text = "Golden both sides"
		"burnt":
			status_label.modulate = Color(0.95, 0.5, 0.42, 1)
			status_label.text = "Burnt it"
		_:
			status_label.modulate = Color(0.85, 0.87, 0.83, 1)
			status_label.text = "Off the heat early"


func _hide_and_report() -> void:
	_phase = Phase.IDLE
	visible = false
	set_process(false)
	_set_crosshair_visible(true)
	session_finished.emit(_quality)


## The pan fills the screen, so the aiming dot in the middle of it just reads as dirt.
func _set_crosshair_visible(value: bool) -> void:
	var hud := get_parent()
	if hud == null:
		return
	var crosshair := hud.get_node_or_null("Crosshair") as Control
	if crosshair:
		crosshair.visible = value


# --- Presentation ---

func _update_text() -> void:
	if not _on_pan:
		status_label.modulate = Color(0.88, 0.9, 0.85, 1)
		status_label.text = "…"
		help_label.text = "Catch it in the pan"
		return

	var up_dot := fish.global_transform.basis.y.dot(Vector3.UP)
	if absf(up_dot) <= contact_dot:
		status_label.modulate = Color(0.88, 0.9, 0.85, 1)
		status_label.text = "On its edge"
		help_label.text = "Tilt to lay it flat"
		return

	var cooking_side := "B" if up_dot > 0.0 else "A"
	var done: float = _side_b if up_dot > 0.0 else _side_a
	var other: float = _side_a if up_dot > 0.0 else _side_b

	if done >= burn_at * 0.85:
		status_label.modulate = Color(0.97, 0.45, 0.35, 1)
		status_label.text = "FLIP IT — side %s is going" % cooking_side
		help_label.text = "SPACE now"
	elif done >= golden_min:
		if other >= golden_min:
			status_label.modulate = Color(0.72, 0.93, 0.68, 1)
			status_label.text = "Both sides good"
			help_label.text = "Take it off with G"
		else:
			status_label.modulate = Color(0.72, 0.93, 0.68, 1)
			status_label.text = "Side %s is golden" % cooking_side
			help_label.text = "SPACE to turn it over"
	else:
		status_label.modulate = Color(0.85, 0.87, 0.83, 1)
		status_label.text = "Side %s cooking" % cooking_side
		help_label.text = "Let it colour up"


func _paint_fish() -> void:
	_tint(side_a_mesh, _side_a)
	_tint(side_b_mesh, _side_b)


func _tint(mesh: MeshInstance3D, done: float) -> void:
	var material := mesh.material_override as StandardMaterial3D
	if material == null:
		return
	material.albedo_color = _doneness_color(done)


func _doneness_color(done: float) -> Color:
	if done >= burn_at:
		return BURNT_COLOR
	if done <= golden_min:
		return RAW_COLOR.lerp(GOLDEN_COLOR, done / maxf(golden_min, 0.01))
	return GOLDEN_COLOR.lerp(DARK_COLOR, (done - golden_min) / maxf(burn_at - golden_min, 0.01))


func _draw_bars() -> void:
	_draw_bar(side_a_bg, side_a_fill, side_a_band, _side_a)
	_draw_bar(side_b_bg, side_b_fill, side_b_band, _side_b)


func _draw_bar(bg: ColorRect, fill: ColorRect, band: ColorRect, done: float) -> void:
	var width := bg.size.x
	if width <= 1.0:
		return
	var shown := clampf(done / burn_at, 0.0, 1.0)
	fill.position = Vector2.ZERO
	fill.size = Vector2(width * shown, bg.size.y)
	fill.color = _doneness_color(done)
	band.position = Vector2(width * (golden_min / burn_at), 0.0)
	band.size = Vector2(width * (1.0 - golden_min / burn_at), bg.size.y)
