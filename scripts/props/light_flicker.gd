extends Light3D
## Unstable bulb: noise-driven flicker with optional dropouts.

@export var enabled := true
@export var flicker_speed := 6.0
@export var min_energy_factor := 0.35
## Chance per second of a full blackout.
@export var dropout_chance := 0.05
@export var dropout_duration := 0.25
@export var buzz_sound: AudioStream

var _base_energy := 1.0
var _noise := FastNoiseLite.new()
var _time := 0.0
var _dropout_timer := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.9
	_noise.seed = randi()
	if buzz_sound:
		var player := AudioStreamPlayer3D.new()
		player.stream = buzz_sound
		player.bus = "Ambience"
		player.volume_db = -18.0
		player.autoplay = true
		player.max_distance = 12.0
		add_child(player)


func _process(delta: float) -> void:
	if not enabled:
		return

	if _dropout_timer > 0.0:
		_dropout_timer -= delta
		light_energy = 0.0
		return

	if dropout_chance > 0.0 and randf() < dropout_chance * delta:
		_dropout_timer = dropout_duration
		return

	_time += delta * flicker_speed
	var n := (_noise.get_noise_1d(_time) + 1.0) * 0.5
	light_energy = _base_energy * lerpf(min_energy_factor, 1.0, n)


func set_base_energy(value: float) -> void:
	_base_energy = value
