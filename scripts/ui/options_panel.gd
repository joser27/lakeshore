extends Control
## Reusable options panel. Rows are declared in `_spec` and built at runtime so
## adding a new setting is a one-line change.

signal closed()

const ROW_MIN_WIDTH := 260.0

@onready var _rows: VBoxContainer = $Frame/Margin/Layout/Scroll/Rows
@onready var _back_button: Button = $Frame/Margin/Layout/BackButton

# label, Settings property, type, min, max, step
var _spec := [
	["Master volume", "master_volume", "slider", 0.0, 1.0, 0.05],
	["Music", "music_volume", "slider", 0.0, 1.0, 0.05],
	["Sound effects", "sfx_volume", "slider", 0.0, 1.0, 0.05],
	["Ambience", "ambience_volume", "slider", 0.0, 1.0, 0.05],
	["Voice", "voice_volume", "slider", 0.0, 1.0, 0.05],
	["Mouse sensitivity", "mouse_sensitivity", "slider", 0.0005, 0.008, 0.0005],
	["Invert look", "invert_y", "check", 0.0, 0.0, 0.0],
	["Toggle crouch", "toggle_crouch", "check", 0.0, 0.0, 0.0],
	["Field of view", "fov", "slider", 60.0, 110.0, 1.0],
	["Brightness", "brightness", "slider", 0.5, 1.5, 0.05],
	["Fullscreen", "fullscreen", "check", 0.0, 0.0, 0.0],
	["V-Sync", "vsync", "check", 0.0, 0.0, 0.0],
	["Subtitles", "subtitles_enabled", "check", 0.0, 0.0, 0.0],
	["Head bob", "head_bob_strength", "slider", 0.0, 1.5, 0.1],
	["Camera shake", "camera_shake_strength", "slider", 0.0, 1.5, 0.1],
	["Film grain", "film_grain_strength", "slider", 0.0, 1.5, 0.1],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_rows()
	_back_button.pressed.connect(_on_back)


func _build_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()

	for entry: Array in _spec:
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = ROW_MIN_WIDTH
		row.add_theme_constant_override("separation", 16)

		var label := Label.new()
		label.text = entry[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)

		var property: String = entry[1]
		match entry[2]:
			"slider":
				var slider := HSlider.new()
				slider.min_value = entry[3]
				slider.max_value = entry[4]
				slider.step = entry[5]
				slider.value = Settings.get(property)
				slider.custom_minimum_size.x = 220
				slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				slider.value_changed.connect(_on_value_changed.bind(property))
				row.add_child(slider)
			"check":
				var check := CheckButton.new()
				check.button_pressed = Settings.get(property)
				check.toggled.connect(_on_value_changed.bind(property))
				row.add_child(check)

		_rows.add_child(row)


func _on_value_changed(value: Variant, property: String) -> void:
	Settings.set(property, value)
	Settings.apply_all()
	Settings.save_settings()


func _on_back() -> void:
	visible = false
	closed.emit()


func open() -> void:
	_build_rows()
	visible = true
