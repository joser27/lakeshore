class_name RadioInteractable
extends Interactable
## One-shot radio tune-in. Plays optional music then news audio, and drives
## timed subtitle cues. Drop audio streams in when ready — subtitles work alone.
## Press `skip_sequence` (P) during the broadcast — or anytime the listen
## objective is active — to finish it for playtesting.

@export var completes_objective := "listen_to_radio"
@export var unlock_after_objective := "drill_the_hole"
@export var unlock_flag := "drilled_fishing_hole"

@export_group("Audio")
## Short station music / filler before the bulletin. Optional.
@export var music_stream: AudioStream
@export var music_seconds := 4.0
## News bulletin VO. Optional — subtitles still play without it.
@export var news_stream: AudioStream
@export var audio_player_path: NodePath = NodePath("../Speaker")

@export_group("Broadcast Subtitles")
## Lines shown in order while the radio plays.
@export var subtitle_lines: PackedStringArray = PackedStringArray()
## How long each line stays on screen. If shorter than lines, last duration repeats.
@export var subtitle_durations: PackedFloat32Array = PackedFloat32Array()

var _busy := false
var _skip_requested := false
var _speaker: AudioStreamPlayer3D


func _ready() -> void:
	super._ready()
	one_shot = true
	display_name = "Radio"
	prompt_verb = "Tune"
	use_subtitle = ""
	# Do NOT set heard via Interactable.sets_flag — that would mark the
	# broadcast finished on Tune, which blocks skip_sequence (P).
	sets_flag = ""
	add_to_group("persistent")
	_speaker = get_node_or_null(audio_player_path) as AudioStreamPlayer3D
	if not EventBus.objective_completed.is_connected(_on_objective_completed):
		EventBus.objective_completed.connect(_on_objective_completed)
	set_process_mode(Node.PROCESS_MODE_ALWAYS)
	set_process_unhandled_input(true)
	call_deferred("_apply_unlock_state")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("skip_sequence"):
		return
	# Mid-broadcast always skips, even if flags got set elsewhere.
	if _busy:
		_request_skip()
		get_viewport().set_input_as_handled()
		return
	if _heard():
		return
	if Objectives.is_active(completes_objective):
		_request_skip()
		get_viewport().set_input_as_handled()


func _request_skip() -> void:
	_skip_requested = true
	if not _busy:
		# Debug: complete the listen beat without tuning in.
		_finish_broadcast(true)


func _heard() -> bool:
	return GameManager.has_flag("heard_radio_bulletin") or Objectives.is_completed(completes_objective)


func _is_unlocked() -> bool:
	if not unlock_flag.is_empty() and GameManager.has_flag(unlock_flag):
		return true
	if not unlock_after_objective.is_empty() and Objectives.is_completed(unlock_after_objective):
		return true
	return false


func _apply_unlock_state() -> void:
	# Visibility is owned by camp unpack (`camp_gear`). This only gates interaction.
	if _heard():
		_set_usable(false)
	else:
		_set_usable(_is_unlocked())


func _on_objective_completed(objective: Resource) -> void:
	if objective == null or _heard():
		return
	if str(objective.get("id")) == unlock_after_objective:
		_set_usable(true)


func _set_usable(can_use: bool) -> void:
	enabled = can_use
	monitorable = can_use


func _perform(_interactor: Node) -> void:
	if _busy:
		return
	_busy = true
	_skip_requested = false
	_run_broadcast()


func _run_broadcast() -> void:
	GameManager.set_state(GameManager.State.CUTSCENE)
	EventBus.hint_requested.emit("Press P to skip", 3.5)

	if music_stream and _speaker:
		_speaker.stream = music_stream
		_speaker.play()
	elif music_seconds > 0.0:
		EventBus.subtitle_requested.emit("(Static. Soft night music on a far station.)", minf(music_seconds, 3.5))

	if music_seconds > 0.0 and await _wait_or_skip(music_seconds):
		_finish_broadcast(true)
		return
	if _speaker and _speaker.playing:
		_speaker.stop()

	if news_stream and _speaker:
		_speaker.stream = news_stream
		_speaker.play()

	if await _play_subtitles():
		_finish_broadcast(true)
		return

	_finish_broadcast(false)


func _finish_broadcast(skipped: bool) -> void:
	if _speaker and _speaker.playing:
		_speaker.stop()
	EventBus.subtitle_requested.emit("", 0.0)
	if skipped:
		EventBus.hint_requested.emit("Radio skipped", 1.5)

	GameManager.set_flag("heard_radio_bulletin")
	if not completes_objective.is_empty():
		Objectives.add(completes_objective)
		Objectives.complete(completes_objective)

	GameManager.set_state(GameManager.State.PLAYING)
	_set_usable(false)
	_busy = false
	_skip_requested = false


## Returns true if the wait was cut short by skip.
func _wait_or_skip(seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if _skip_requested:
			return true
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return _skip_requested


## Returns true if skipped mid-subtitles.
func _play_subtitles() -> bool:
	if subtitle_lines.is_empty():
		return _skip_requested
	for i in subtitle_lines.size():
		if _skip_requested:
			return true
		var line := subtitle_lines[i]
		var duration := 4.0
		if subtitle_durations.size() > i:
			duration = maxf(subtitle_durations[i], 1.0)
		elif not subtitle_durations.is_empty():
			duration = maxf(subtitle_durations[subtitle_durations.size() - 1], 1.0)
		EventBus.subtitle_requested.emit(line, duration)
		if await _wait_or_skip(duration):
			return true
	return false


func save_data() -> Dictionary:
	return {
		"heard": _heard(),
		"unlocked": _is_unlocked(),
	}


func load_data(data: Dictionary) -> void:
	if bool(data.get("heard", false)):
		GameManager.set_flag("heard_radio_bulletin")
		_set_usable(false)
	else:
		_set_usable(bool(data.get("unlocked", false)) or _is_unlocked())
