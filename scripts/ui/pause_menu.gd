extends Control
## Shown by GameManager whenever the game state is PAUSED.

@onready var _buttons: VBoxContainer = $Center/Layout/Buttons
@onready var _resume: Button = $Center/Layout/Buttons/Resume
@onready var _save: Button = $Center/Layout/Buttons/SaveGame
@onready var _options_button: Button = $Center/Layout/Buttons/Options
@onready var _main_menu: Button = $Center/Layout/Buttons/MainMenu
@onready var _quit: Button = $Center/Layout/Buttons/Quit
@onready var _options_panel: Control = $OptionsPanel
@onready var _status: Label = $Center/Layout/Status


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_options_panel.visible = false
	_status.text = ""

	_resume.pressed.connect(_on_resume)
	_save.pressed.connect(_on_save)
	_options_button.pressed.connect(_on_options)
	_main_menu.pressed.connect(_on_main_menu)
	_quit.pressed.connect(func() -> void: GameManager.quit_game())
	_options_panel.connect("closed", _on_options_closed)
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if visible:
		_options_panel.visible = false
		_buttons.visible = true
		_status.text = ""
		_resume.grab_focus()


func _on_resume() -> void:
	GameManager.set_paused(false)


func _on_save() -> void:
	if SaveManager.save_game():
		_status.text = "Progress saved."
	else:
		_status.text = "Could not save."


func _on_options() -> void:
	_buttons.visible = false
	_options_panel.call("open")


func _on_options_closed() -> void:
	_buttons.visible = true
	_resume.grab_focus()


func _on_main_menu() -> void:
	GameManager.set_paused(false)
	await GameManager.return_to_main_menu()
