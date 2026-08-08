extends Node
## Player-facing options, persisted to user://settings.cfg.

const CONFIG_PATH := "user://settings.cfg"

# --- Audio (linear 0..1) ---
var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 1.0
var ambience_volume := 0.9
var voice_volume := 1.0

# --- Controls ---
var mouse_sensitivity := 0.0025
var invert_y := false
var toggle_crouch := false
var toggle_sprint := false

# --- Video ---
var fullscreen := true
var vsync := true
var fov := 75.0
var brightness := 1.0
var resolution_scale := 1.0

# --- Accessibility / style ---
var subtitles_enabled := true
var head_bob_strength := 1.0
var camera_shake_strength := 1.0
## Strength of the found-footage grain / chromatic aberration overlay.
var film_grain_strength := 1.0

var _loaded := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_all()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		_loaded = true
		return
	master_volume = config.get_value("audio", "master", master_volume)
	music_volume = config.get_value("audio", "music", music_volume)
	sfx_volume = config.get_value("audio", "sfx", sfx_volume)
	ambience_volume = config.get_value("audio", "ambience", ambience_volume)
	voice_volume = config.get_value("audio", "voice", voice_volume)

	mouse_sensitivity = config.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
	invert_y = config.get_value("controls", "invert_y", invert_y)
	toggle_crouch = config.get_value("controls", "toggle_crouch", toggle_crouch)
	toggle_sprint = config.get_value("controls", "toggle_sprint", toggle_sprint)

	fullscreen = config.get_value("video", "fullscreen", fullscreen)
	vsync = config.get_value("video", "vsync", vsync)
	fov = config.get_value("video", "fov", fov)
	brightness = config.get_value("video", "brightness", brightness)
	resolution_scale = config.get_value("video", "resolution_scale", resolution_scale)

	subtitles_enabled = config.get_value("game", "subtitles", subtitles_enabled)
	head_bob_strength = config.get_value("game", "head_bob", head_bob_strength)
	camera_shake_strength = config.get_value("game", "camera_shake", camera_shake_strength)
	film_grain_strength = config.get_value("game", "film_grain", film_grain_strength)
	_loaded = true


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("audio", "ambience", ambience_volume)
	config.set_value("audio", "voice", voice_volume)

	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("controls", "invert_y", invert_y)
	config.set_value("controls", "toggle_crouch", toggle_crouch)
	config.set_value("controls", "toggle_sprint", toggle_sprint)

	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("video", "vsync", vsync)
	config.set_value("video", "fov", fov)
	config.set_value("video", "brightness", brightness)
	config.set_value("video", "resolution_scale", resolution_scale)

	config.set_value("game", "subtitles", subtitles_enabled)
	config.set_value("game", "head_bob", head_bob_strength)
	config.set_value("game", "camera_shake", camera_shake_strength)
	config.set_value("game", "film_grain", film_grain_strength)
	config.save(CONFIG_PATH)


func apply_all() -> void:
	_apply_audio()
	_apply_video()
	EventBus.settings_changed.emit()


func set_value(section: String, key: String, value: Variant) -> void:
	var property := key
	if section == "audio":
		property = "%s_volume" % key
	if not (property in self):
		push_warning("Settings: unknown option %s/%s" % [section, key])
		return
	set(property, value)
	apply_all()
	save_settings()


func _apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Ambience", ambience_volume)
	_set_bus_volume("Voice", voice_volume)
	_set_bus_volume("UI", sfx_volume)


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, is_zero_approx(linear))
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))


func _apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	var viewport := get_viewport()
	if viewport:
		viewport.scaling_3d_scale = clampf(resolution_scale, 0.5, 2.0)
