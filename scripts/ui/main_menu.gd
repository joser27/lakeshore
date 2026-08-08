extends Control
## Title screen. Also the scene the game boots into.

@export var menu_ambience: AudioStream
@export var menu_music: AudioStream

@onready var _buttons: VBoxContainer = $Center/Layout/Buttons
@onready var _continue: Button = $Center/Layout/Buttons/Continue
@onready var _new_game: Button = $Center/Layout/Buttons/NewGame
@onready var _options_button: Button = $Center/Layout/Buttons/Options
@onready var _quit: Button = $Center/Layout/Buttons/Quit
@onready var _options_panel: Control = $OptionsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_options_panel.visible = false
	_continue.disabled = not SaveManager.has_save(0)

	_continue.pressed.connect(_on_continue)
	_new_game.pressed.connect(_on_new_game)
	_options_button.pressed.connect(_on_options)
	_quit.pressed.connect(func() -> void: GameManager.quit_game())
	_options_panel.connect("closed", _on_options_closed)

	if menu_ambience:
		Audio.play_ambience(menu_ambience, 2.0)
	if menu_music:
		Audio.play_music(menu_music, 2.0)

	_new_game.grab_focus()


func _on_continue() -> void:
	_buttons.visible = false
	await SaveManager.load_game(0)


func _on_new_game() -> void:
	_buttons.visible = false
	await GameManager.start_new_game()


func _on_options() -> void:
	_buttons.visible = false
	_options_panel.call("open")


func _on_options_closed() -> void:
	_buttons.visible = true
	_new_game.grab_focus()
