extends Control
## Drives the found-footage post shader and the camcorder HUD.
##
## Gameplay stays clean by default. The menu screens (main menu, pause,
## options) show a light, non-distorting version for atmosphere: grain,
## scanlines, and vignette only — no warp or chromatic aberration, since
## those displace pixels and made buttons hard to line up with a click.
## Pressing the camcorder key during gameplay turns on the full effect.

@export_group("Menu look")
@export var menu_grain := 0.14
@export var menu_scanline := 0.08
@export var menu_vignette := 0.45

@export_group("Recording look")
@export var recording_grain := 0.32
@export var recording_warp := 0.35
@export var recording_chromatic := 1.6
@export var recording_scanline := 0.14
@export var recording_vignette := 0.6
@export var recording_tape_noise := 0.08
@export var recording_bleed := 0.25
## Extra warp/chromatic aberration at maximum fear while recording.
@export var fear_warp := 0.45
@export var fear_chromatic := 3.0
@export var recording_battery_seconds := 5400.0

@onready var screen_effect: ColorRect = $ScreenEffect
@onready var rec_root: Control = $RecUI
@onready var rec_dot: ColorRect = $RecUI/Rec/Dot
@onready var timecode_label: Label = $RecUI/Timecode
@onready var battery_label: Label = $RecUI/Battery

var is_recording := false
var record_time := 0.0
var battery := 1.0

var _material: ShaderMaterial
var _fear := 0.0
var _blink := 0.0
var _in_menu := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = screen_effect.material as ShaderMaterial
	rec_root.visible = false
	EventBus.fear_changed.connect(_on_fear_changed)
	EventBus.game_state_changed.connect(_on_game_state_changed)
	_on_game_state_changed(GameManager.state, GameManager.state)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camcorder") and GameManager.is_playing():
		set_recording(not is_recording)


func _on_game_state_changed(new_state: int, _old_state: int) -> void:
	_in_menu = new_state != GameManager.State.PLAYING and new_state != GameManager.State.CUTSCENE
	if _in_menu:
		set_recording(false)


func _process(delta: float) -> void:
	if _material == null:
		return

	var showing_effect := _in_menu or is_recording
	screen_effect.visible = showing_effect
	if not showing_effect:
		return

	var grain: float
	var warp: float
	var chromatic: float
	if is_recording:
		grain = recording_grain
		warp = recording_warp + _fear * fear_warp
		chromatic = recording_chromatic + _fear * fear_chromatic
		_material.set_shader_parameter("scanline_strength", recording_scanline)
		_material.set_shader_parameter("vignette_strength", recording_vignette)
		_material.set_shader_parameter("tape_noise", recording_tape_noise)
		_material.set_shader_parameter("bleed", recording_bleed)
	else:
		grain = menu_grain
		warp = 0.0
		chromatic = 0.0
		_material.set_shader_parameter("scanline_strength", menu_scanline)
		_material.set_shader_parameter("vignette_strength", menu_vignette)
		_material.set_shader_parameter("tape_noise", 0.0)
		_material.set_shader_parameter("bleed", 0.0)

	_material.set_shader_parameter("grain_strength", grain * Settings.film_grain_strength)
	_material.set_shader_parameter("warp_strength", warp * Settings.film_grain_strength)
	_material.set_shader_parameter("chromatic_aberration", chromatic)
	_material.set_shader_parameter("brightness", Settings.brightness)

	if not is_recording:
		return

	record_time += delta
	battery = maxf(battery - delta / recording_battery_seconds, 0.0)
	_blink += delta
	rec_dot.modulate.a = 1.0 if fmod(_blink, 1.0) < 0.6 else 0.1
	timecode_label.text = _format_timecode(record_time)
	battery_label.text = "BATT %d%%" % roundi(battery * 100.0)
	if is_zero_approx(battery):
		set_recording(false)


func set_recording(value: bool) -> void:
	if value and (is_zero_approx(battery) or _in_menu):
		return
	is_recording = value
	rec_root.visible = value
	EventBus.camcorder_toggled.emit(value)


func _format_timecode(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]


func _on_fear_changed(value: float) -> void:
	_fear = value
