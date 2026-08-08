class_name NoteInteractable
extends Interactable
## Readable note, sign, or phone screen. Opens the full-screen note panel.

@export var title := "Note"
@export_multiline var body := ""
## Optional scanned page shown instead of plain text.
@export var page_texture: Texture2D
@export var mark_read_flag := ""

var has_been_read := false


func _ready() -> void:
	super()
	add_to_group("persistent")
	prompt_verb = "Read"
	if display_name == "Object":
		display_name = title


func _perform(_interactor: Node) -> void:
	has_been_read = true
	if not mark_read_flag.is_empty():
		GameManager.set_flag(mark_read_flag)
	EventBus.note_opened.emit(title, body)


func save_data() -> Dictionary:
	return {"read": has_been_read}


func load_data(data: Dictionary) -> void:
	has_been_read = data.get("read", false)
