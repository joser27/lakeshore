extends Control
## Gameplay HUD: interaction prompt, subtitles, hints, objective, stamina,
## and the full-screen note reader.

@onready var crosshair: Control = $Crosshair
@onready var prompt_label: Label = $Prompt/PromptLabel
@onready var hold_bar: ProgressBar = $Prompt/HoldBar
@onready var subtitle_label: Label = $Subtitle/SubtitleLabel
@onready var hint_label: Label = $Hint/HintLabel
@onready var objective_root: Control = $Objective
@onready var objective_label: Label = $Objective/ObjectiveLabel
@onready var stamina_bar: ProgressBar = $Stamina/StaminaBar
@onready var note_panel: Control = $NotePanel
@onready var note_title: Label = $NotePanel/Frame/Margin/Layout/Title
@onready var note_body: RichTextLabel = $NotePanel/Frame/Margin/Layout/Body

var _subtitle_timer := 0.0
var _hint_timer := 0.0
var _stamina_fade := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_all()

	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.interaction_hold_progress.connect(_on_hold_progress)
	EventBus.subtitle_requested.connect(_on_subtitle)
	EventBus.hint_requested.connect(_on_hint)
	EventBus.note_opened.connect(_on_note_opened)
	EventBus.player_stamina_changed.connect(_on_stamina_changed)
	EventBus.objective_added.connect(_on_objective_changed)
	EventBus.objective_completed.connect(_on_objective_changed)
	EventBus.objective_progress_changed.connect(_on_objective_progress)


func _hide_all() -> void:
	prompt_label.text = ""
	prompt_label.visible = false
	hold_bar.visible = false
	subtitle_label.visible = false
	hint_label.visible = false
	objective_root.visible = false
	note_panel.visible = false
	stamina_bar.modulate.a = 0.0


func _process(delta: float) -> void:
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			subtitle_label.visible = false
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			hint_label.visible = false
	stamina_bar.modulate.a = lerpf(stamina_bar.modulate.a, _stamina_fade, delta * 6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not note_panel.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_close_note()
		get_viewport().set_input_as_handled()


# --- Interaction ---

func _on_target_changed(interactable: Node) -> void:
	var has_target := interactable != null and interactable.has_method("get_prompt")
	prompt_label.visible = has_target
	crosshair.scale = Vector2.ONE * (1.35 if has_target else 1.0)
	if has_target:
		prompt_label.text = interactable.call("get_prompt")
	hold_bar.visible = false


func _on_hold_progress(value: float) -> void:
	hold_bar.visible = value > 0.0
	hold_bar.value = value * 100.0


# --- Narrative ---

func _on_subtitle(text: String, duration: float) -> void:
	if text.is_empty() or duration <= 0.0:
		subtitle_label.visible = false
		_subtitle_timer = 0.0
		return
	if not Settings.subtitles_enabled:
		return
	subtitle_label.text = text
	subtitle_label.visible = true
	_subtitle_timer = duration


func _on_hint(text: String, duration: float) -> void:
	if text.is_empty() or duration <= 0.0:
		hint_label.visible = false
		_hint_timer = 0.0
		return
	hint_label.text = text
	hint_label.visible = true
	_hint_timer = duration


func _on_note_opened(title: String, body: String) -> void:
	note_title.text = title
	note_body.text = body
	note_panel.visible = true
	GameManager.open_modal()


func _close_note() -> void:
	note_panel.visible = false
	GameManager.close_modal()
	EventBus.note_closed.emit()


# --- Status ---

func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
	_stamina_fade = 0.0 if current >= maximum - 0.01 else 1.0


func _on_objective_changed(_objective: Resource) -> void:
	_refresh_objective()


func _on_objective_progress(_objective: Resource, _current: int, _required: int) -> void:
	_refresh_objective()


func _refresh_objective() -> void:
	var objective: ObjectiveData = Objectives.get_current()
	if objective == null:
		objective_root.visible = false
		return
	objective_root.visible = true
	var text := objective.title
	if objective.required_count > 1:
		text += "  (%d/%d)" % [Objectives.get_progress(objective.id), objective.required_count]
	objective_label.text = text
