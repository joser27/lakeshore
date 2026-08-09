extends Node
## Owns the game state machine, pausing, scene transitions, and story flags.
##
## Also builds the persistent UI layer (HUD, pause menu, camcorder overlay,
## fade rect) so individual levels only need to contain the world and a player.

enum State { BOOT, MAIN_MENU, PLAYING, PAUSED, CUTSCENE, GAME_OVER }

const HUD_SCENE := "res://scenes/ui/hud.tscn"
const PAUSE_MENU_SCENE := "res://scenes/ui/pause_menu.tscn"
const CAMCORDER_OVERLAY_SCENE := "res://scenes/ui/camcorder_overlay.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const FIRST_LEVEL_SCENE := "res://scenes/test/greybox_lakeshore.tscn"

var state: State = State.BOOT
## True while a full-screen reading panel or journal is open.
var modal_open := false
## Story flags survive scene changes and are written to save files.
var flags: Dictionary = {}
var current_level_path: String = ""
var last_checkpoint: String = ""

var _ui_layer: CanvasLayer
var _fade: ColorRect
var _hud: CanvasItem
var _pause_menu: CanvasItem
var _camcorder_overlay: CanvasItem
var _is_transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui_layer()
	# A level launched directly with F6 should behave like a fresh run.
	await get_tree().process_frame
	var scene := get_tree().current_scene
	if scene and scene.scene_file_path != MAIN_MENU_SCENE:
		flags.clear()
		Objectives.clear()
		current_level_path = scene.scene_file_path
		set_state(State.PLAYING)
	else:
		set_state(State.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if state == State.PLAYING:
			set_paused(true)
			get_viewport().set_input_as_handled()
		elif state == State.PAUSED:
			set_paused(false)
			get_viewport().set_input_as_handled()


# --- State ---

func set_state(new_state: State) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	get_tree().paused = new_state == State.PAUSED
	_apply_mouse_mode()
	if is_instance_valid(_hud):
		_hud.visible = new_state == State.PLAYING or new_state == State.CUTSCENE
	if is_instance_valid(_pause_menu):
		_pause_menu.visible = new_state == State.PAUSED
	EventBus.game_state_changed.emit(new_state, old)


func set_paused(value: bool) -> void:
	if value and state == State.PLAYING:
		set_state(State.PAUSED)
	elif not value and state == State.PAUSED:
		set_state(State.PLAYING)


## True only when the player should have full control of the character.
func is_playing() -> bool:
	return state == State.PLAYING and not modal_open


## Opens a reading panel / journal: frees the mouse and locks player input
## without pausing the world, so ambience and scripted events keep running.
func open_modal() -> void:
	modal_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_player_input(false)


func close_modal() -> void:
	modal_open = false
	_apply_mouse_mode()
	_set_player_input(true)


func _set_player_input(value: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and "input_enabled" in player:
		player.set("input_enabled", value)


func _apply_mouse_mode() -> void:
	match state:
		State.PLAYING, State.CUTSCENE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Temporarily frees the mouse without pausing (note reading, journal, etc).
func request_mouse_visible(visible_mouse: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible_mouse else Input.MOUSE_MODE_CAPTURED


# --- Story flags ---

func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value


func get_flag(flag: String, default_value: Variant = false) -> Variant:
	return flags.get(flag, default_value)


func has_flag(flag: String) -> bool:
	return flags.has(flag) and flags[flag]


# --- Scene flow ---

func start_new_game() -> void:
	flags.clear()
	last_checkpoint = ""
	Objectives.clear()
	EventBus.new_game_started.emit()
	await change_level(FIRST_LEVEL_SCENE)


func return_to_main_menu() -> void:
	set_state(State.MAIN_MENU)
	await _change_scene(MAIN_MENU_SCENE)
	current_level_path = ""


func change_level(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("GameManager: level does not exist: %s" % path)
		return
	await _change_scene(path)
	current_level_path = path
	set_state(State.PLAYING)


func restart_level() -> void:
	if current_level_path.is_empty():
		return
	await change_level(current_level_path)


func game_over(cause: String = "") -> void:
	if state == State.GAME_OVER:
		return
	set_state(State.GAME_OVER)
	EventBus.player_died.emit(cause)
	await fade_out(1.5)
	await get_tree().create_timer(0.75, true, false, true).timeout
	await restart_level()


func quit_game() -> void:
	Settings.save_settings()
	get_tree().quit()


func _change_scene(path: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	await fade_out(0.4)
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("GameManager: failed to load scene %s (error %d)" % [path, err])
	await get_tree().process_frame
	await get_tree().process_frame
	await fade_in(0.5)
	_is_transitioning = false


# --- Screen fade ---

func fade_out(duration: float = 0.4, color: Color = Color.BLACK) -> void:
	await _fade_to(Color(color.r, color.g, color.b, 1.0), duration)


func fade_in(duration: float = 0.5) -> void:
	await _fade_to(Color(0, 0, 0, 0), duration)


func _fade_to(target: Color, duration: float) -> void:
	if not is_instance_valid(_fade):
		return
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade, "color", target, duration)
	await tween.finished


# --- UI layer construction ---

func _build_ui_layer() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "PersistentUI"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	# Order matters: the overlay grabs the screen texture, so it must be added
	# before the HUD or the grain would be applied on top of the text.
	_camcorder_overlay = _instantiate_ui(CAMCORDER_OVERLAY_SCENE)
	_hud = _instantiate_ui(HUD_SCENE)
	_pause_menu = _instantiate_ui(PAUSE_MENU_SCENE)

	_fade = ColorRect.new()
	_fade.name = "FadeRect"
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(_fade)


func _instantiate_ui(path: String) -> CanvasItem:
	if not ResourceLoader.exists(path):
		push_warning("GameManager: missing UI scene %s" % path)
		return null
	var packed: PackedScene = load(path)
	var instance := packed.instantiate()
	_ui_layer.add_child(instance)
	return instance as CanvasItem


func get_hud() -> CanvasItem:
	return _hud


# --- Persistence ---

func get_save_data() -> Dictionary:
	return {
		"flags": flags,
		"level_path": current_level_path,
		"checkpoint": last_checkpoint,
	}


func load_save_data(data: Dictionary) -> void:
	flags = data.get("flags", {})
	current_level_path = data.get("level_path", "")
	last_checkpoint = data.get("checkpoint", "")
