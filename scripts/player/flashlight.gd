class_name Flashlight
extends SpotLight3D
## Toggleable light with an optional draining battery and low-power flicker.

@export var enabled_on_start := false
@export var uses_battery := true
## Seconds of continuous light on a full battery.
@export var battery_seconds := 900.0
@export var flicker_below := 0.15
@export var sway_strength := 1.0

@export_group("Audio")
@export var click_on: AudioStream
@export var click_off: AudioStream

var is_on := false
var battery := 1.0

var _base_energy := 4.0
var _base_rotation := Vector3.ZERO
var _flicker_time := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_base_rotation = rotation
	set_on(enabled_on_start, true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight") and GameManager.is_playing():
		toggle()


func _process(delta: float) -> void:
	if not is_on:
		return

	if uses_battery and battery_seconds > 0.0:
		battery = maxf(battery - delta / battery_seconds, 0.0)
		if is_zero_approx(battery):
			set_on(false)
			return

	var energy := _base_energy
	if uses_battery and battery < flicker_below:
		_flicker_time += delta * 18.0
		var dip := sin(_flicker_time) * sin(_flicker_time * 2.7) * 0.5 + 0.5
		energy *= lerpf(0.15, 1.0, dip * (battery / flicker_below))
	light_energy = lerpf(light_energy, energy, delta * 10.0)

	# Slight lag behind the head so the beam feels hand-held.
	if sway_strength > 0.0:
		rotation.x = lerp_angle(rotation.x, _base_rotation.x, delta * 8.0 / sway_strength)
		rotation.y = lerp_angle(rotation.y, _base_rotation.y, delta * 8.0 / sway_strength)


func toggle() -> void:
	set_on(not is_on)


func set_on(value: bool, silent: bool = false) -> void:
	if value and uses_battery and is_zero_approx(battery):
		return
	is_on = value
	visible = value
	light_energy = _base_energy if value else 0.0
	if not silent:
		Audio.play_sfx_3d(click_on if value else click_off, global_position, -6.0)
	EventBus.flashlight_toggled.emit(value)


func add_battery(amount: float) -> void:
	battery = clampf(battery + amount, 0.0, 1.0)


func get_save_data() -> Dictionary:
	return {"on": is_on, "battery": battery}


func load_save_data(data: Dictionary) -> void:
	battery = data.get("battery", 1.0)
	set_on(data.get("on", false), true)
