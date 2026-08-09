class_name FishingMinigame
extends Control
## Ice fishing on one key.
##
## WAIT  — listen. Nothing to press.
## BITE  — press E inside the window to set the hook.
## FIGHT — HOLD E to reel (line tension rises). RELEASE to let it run
##         (tension falls). The fish surges; reeling through a surge snaps
##         the line. Fill the reeled-in bar to land it.
##
## Coaching lives only on this panel — no HUD hints/subtitles mid-fight.

signal session_finished(success: bool)

enum Phase { IDLE, WAIT, BITE, FIGHT, LOST, RESULT }

@onready var panel: Control = $Panel
@onready var status_label: Label = $Panel/Status
@onready var tension_bg: ColorRect = $Panel/Tension
@onready var tension_fill: ColorRect = $Panel/Tension/Fill
@onready var tension_danger: ColorRect = $Panel/Tension/Danger
@onready var landed_bg: ColorRect = $Panel/Landed
@onready var landed_fill: ColorRect = $Panel/Landed/Fill
@onready var help_label: Label = $Panel/Help
@onready var tension_caption: Label = $Panel/TensionLabel
@onready var landed_caption: Label = $Panel/LandedLabel

@export_group("Waiting")
@export var wait_min := 3.0
@export var wait_max := 7.0
## Cosmetic taps that hint a fish is close. No input, no penalty.
@export var nibble_interval_min := 1.2
@export var nibble_interval_max := 2.8

@export_group("Bite")
## Seconds to press interact before the fish lets go.
@export var bite_window := 1.15

@export_group("Fight")
## Fraction of the reel bar gained per second while reeling calmly.
@export var reel_rate := 0.3
## Line slips back this fast when you are not reeling.
@export var slack_rate := 0.055
## Tension gained per second while reeling with no surge.
@export var tension_rate := 0.42
## Extra tension per second while reeling into a surge.
@export var surge_tension_rate := 1.05
## Tension recovered per second when you let off.
@export var tension_recover := 0.62
## Danger band shown at the top of the tension bar.
@export var danger_threshold := 0.72

var _phase: Phase = Phase.IDLE
var _timer := 0.0
var _nibble_timer := 0.0
var _landed := 0.0
var _tension := 0.0
var _surge := false
var _surge_timer := 0.0
var _telegraph := false
var _success := false
var _flash := 0.0
## Blocks the interact press that opened this session from leaking into WAIT.
var _input_armed := false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	add_to_group("fishing_minigame")


func is_active() -> bool:
	return _phase != Phase.IDLE


func begin_session() -> void:
	visible = true
	_success = false
	_landed = 0.0
	_tension = 0.0
	_surge = false
	_telegraph = false
	_input_armed = false
	set_process(true)
	# Clear any leftover tip / subtitle so only this panel speaks.
	EventBus.hint_requested.emit("", 0.0)
	EventBus.subtitle_requested.emit("", 0.0)
	_enter_wait(true)
	EventBus.fishing_session_started.emit()


func cancel_session() -> void:
	if _phase == Phase.IDLE:
		return
	_finish(false)


# --- Phases ---

func _enter_wait(_first: bool = false) -> void:
	_phase = Phase.WAIT
	_timer = randf_range(wait_min, wait_max)
	_nibble_timer = randf_range(nibble_interval_min, nibble_interval_max)
	_landed = 0.0
	_tension = 0.0
	_set_bars_visible(false)
	status_label.modulate = Color(0.85, 0.87, 0.83, 1)
	status_label.text = "Waiting"
	help_label.text = "Listen. Press E when it bites. G quits."


func _enter_bite() -> void:
	_phase = Phase.BITE
	_timer = bite_window
	_flash = 0.0
	_set_bars_visible(false)
	status_label.text = "BITE — E"
	help_label.text = "Set the hook!"
	_jolt(0.3)


func _enter_fight() -> void:
	_phase = Phase.FIGHT
	_landed = 0.08
	_tension = 0.3
	_surge = false
	_telegraph = false
	_surge_timer = randf_range(1.0, 2.0)
	_set_bars_visible(true)
	status_label.modulate = Color(0.88, 0.9, 0.85, 1)
	status_label.text = "Hooked"
	help_label.text = "HOLD E to reel — release when it runs"


func _snap_off() -> void:
	_phase = Phase.LOST
	_timer = 1.1
	_set_bars_visible(false)
	status_label.modulate = Color(0.95, 0.5, 0.42, 1)
	status_label.text = "Line snapped"
	help_label.text = "Wait it out. Try again."
	_jolt(0.5)


# --- Loop ---

func _process(delta: float) -> void:
	if _phase == Phase.IDLE:
		return

	# Ignore interact until it has been released once after opening the session.
	if not _input_armed and not Input.is_action_pressed("interact"):
		_input_armed = true

	if Input.is_action_just_pressed("drop") or Input.is_action_just_pressed("pause"):
		cancel_session()
		return

	if Input.is_action_just_pressed("skip_sequence"):
		_skip_ahead()
		return

	match _phase:
		Phase.WAIT:
			_update_wait(delta)
		Phase.BITE:
			_update_bite(delta)
		Phase.FIGHT:
			_update_fight(delta)
		Phase.LOST:
			_timer -= delta
			if _timer <= 0.0:
				_enter_wait()
		Phase.RESULT:
			_timer -= delta
			if _timer <= 0.0:
				_hide_and_report()


func _skip_ahead() -> void:
	match _phase:
		Phase.WAIT:
			_enter_bite()
		Phase.BITE:
			_enter_fight()
		Phase.FIGHT:
			_landed = 1.0
			_finish(true)
		_:
			pass


func _update_wait(delta: float) -> void:
	_timer -= delta
	_nibble_timer -= delta
	if _nibble_timer <= 0.0 and _timer > 0.8:
		_nibble_timer = randf_range(nibble_interval_min, nibble_interval_max)
		status_label.text = "Tap…"
		help_label.text = "Soft brush. Not a real bite."
		_jolt(0.08)
	if _timer <= 0.0:
		_enter_bite()


func _update_bite(delta: float) -> void:
	_timer -= delta
	_flash += delta * 12.0
	status_label.modulate = Color(1.0, 0.45 + 0.25 * absf(sin(_flash)), 0.35, 1.0)

	if _input_armed and Input.is_action_just_pressed("interact"):
		_enter_fight()
		return

	if _timer <= 0.0:
		status_label.modulate = Color(0.85, 0.87, 0.83, 1)
		status_label.text = "Missed"
		help_label.text = "Too slow. Waiting again…"
		_enter_wait()


func _update_fight(delta: float) -> void:
	_update_surge(delta)

	var reeling := _input_armed and Input.is_action_pressed("interact")

	if reeling:
		_landed = minf(_landed + reel_rate * delta, 1.0)
		var gain := surge_tension_rate if _surge else tension_rate
		_tension = minf(_tension + gain * delta, 1.0)
	else:
		_landed = maxf(_landed - slack_rate * delta, 0.0)
		_tension = maxf(_tension - tension_recover * delta, 0.0)

	_update_fight_text(reeling)
	_draw_bars()

	if _tension >= 1.0:
		_snap_off()
	elif _landed >= 1.0:
		_finish(true)


func _update_surge(delta: float) -> void:
	_surge_timer -= delta
	if _surge_timer > 0.0:
		return

	if _surge:
		_surge = false
		_telegraph = false
		_surge_timer = randf_range(1.4, 2.6)
	elif _telegraph:
		_telegraph = false
		_surge = true
		_surge_timer = randf_range(0.9, 1.6)
		_jolt(0.22)
	else:
		# Warn just before the run so releasing is a reaction, not a guess.
		_telegraph = true
		_surge_timer = 0.45


func _update_fight_text(reeling: bool) -> void:
	if _surge:
		status_label.modulate = Color(0.98, 0.55, 0.4, 1)
		status_label.text = "IT'S RUNNING — LET GO"
		help_label.text = "Release E until it settles"
		return

	if _telegraph:
		status_label.modulate = Color(0.95, 0.8, 0.45, 1)
		status_label.text = "It's turning…"
		help_label.text = "Get ready to release"
		return

	if reeling:
		if _tension >= danger_threshold:
			status_label.modulate = Color(0.97, 0.62, 0.45, 1)
			status_label.text = "Line straining"
			help_label.text = "Ease off before it snaps"
		else:
			status_label.modulate = Color(0.72, 0.93, 0.68, 1)
			status_label.text = "Reeling"
			help_label.text = "Keep going"
	else:
		status_label.modulate = Color(0.88, 0.9, 0.85, 1)
		status_label.text = "Holding"
		help_label.text = "HOLD E to reel"


func _finish(success: bool) -> void:
	_success = success
	_phase = Phase.RESULT
	_timer = 0.3 if success else 0.45
	_set_bars_visible(false)
	status_label.modulate = Color.WHITE
	status_label.text = "Landed it" if success else "Line up"
	help_label.text = ""


func _hide_and_report() -> void:
	_phase = Phase.IDLE
	visible = false
	set_process(false)
	EventBus.fishing_session_ended.emit(_success)
	session_finished.emit(_success)


# --- Presentation ---

func _set_bars_visible(value: bool) -> void:
	tension_bg.visible = value
	landed_bg.visible = value
	tension_caption.visible = value
	landed_caption.visible = value


func _draw_bars() -> void:
	var tw := tension_bg.size.x
	if tw > 1.0:
		tension_fill.size = Vector2(tw * _tension, tension_bg.size.y)
		tension_fill.position = Vector2.ZERO
		tension_danger.size = Vector2(tw * (1.0 - danger_threshold), tension_bg.size.y)
		tension_danger.position = Vector2(tw * danger_threshold, 0.0)
		var hot := clampf((_tension - danger_threshold) / maxf(1.0 - danger_threshold, 0.01), 0.0, 1.0)
		tension_fill.color = Color(0.85, 0.82, 0.7, 0.9).lerp(Color(0.95, 0.35, 0.28, 0.95), hot)

	var lw := landed_bg.size.x
	if lw > 1.0:
		landed_fill.size = Vector2(lw * _landed, landed_bg.size.y)
		landed_fill.position = Vector2.ZERO


func _jolt(amount: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("add_trauma"):
		player.call("add_trauma", amount)
