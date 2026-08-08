extends Node
## Pooled one-shot playback plus fading music and ambience beds.

const SFX_POOL_SIZE := 12
const SFX_3D_POOL_SIZE := 16

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
## Linear scale on ambience bed loudness (1 = full, 0.3 = ducked 70%).
var _ambience_volume_scale := 1.0
var _ambience_volume_tween: Tween
var _indoors_depth := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_sfx_pool.append(player)

	for i in SFX_3D_POOL_SIZE:
		var player_3d := AudioStreamPlayer3D.new()
		player_3d.bus = "SFX"
		player_3d.max_distance = 40.0
		player_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		add_child(player_3d)
		_sfx_3d_pool.append(player_3d)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	add_child(_ambience_player)


## Non-positional one-shot. Returns the player so callers can stop it early.
func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> AudioStreamPlayer:
	if stream == null:
		return null
	var player := _free_sfx_player()
	if player == null:
		return null
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = bus
	player.play()
	return player


## Positional one-shot played at a world position.
func play_sfx_3d(stream: AudioStream, global_position: Vector3, volume_db: float = 0.0, pitch: float = 1.0, max_distance: float = 40.0) -> AudioStreamPlayer3D:
	if stream == null:
		return null
	var player := _free_sfx_3d_player()
	if player == null:
		return null
	player.stream = stream
	player.global_position = global_position
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = max_distance
	player.play()
	return player


func play_music(stream: AudioStream, fade_time: float = 1.5, loop_stream: bool = true) -> void:
	_crossfade(_music_player, stream, fade_time, loop_stream)


func stop_music(fade_time: float = 1.5) -> void:
	_crossfade(_music_player, null, fade_time, false)


func play_ambience(stream: AudioStream, fade_time: float = 2.0) -> void:
	_crossfade(_ambience_player, stream, fade_time, true)


func stop_ambience(fade_time: float = 2.0) -> void:
	_crossfade(_ambience_player, null, fade_time, false)


## Set ambience bed loudness as a linear scale (1 = full). Does not change the Ambience bus.
func set_ambience_volume_scale(scale: float, fade_time: float = 1.0) -> void:
	_ambience_volume_scale = clampf(scale, 0.0, 1.0)
	_tween_ambience_volume(fade_time)


## Called by IndoorsZone; nests so overlapping interiors stay ducked until all are exited.
func enter_indoors(ambience_reduction: float = 0.7, fade_time: float = 1.0) -> void:
	_indoors_depth += 1
	if _indoors_depth == 1:
		set_ambience_volume_scale(1.0 - clampf(ambience_reduction, 0.0, 1.0), fade_time)


func exit_indoors(fade_time: float = 1.0) -> void:
	_indoors_depth = maxi(_indoors_depth - 1, 0)
	if _indoors_depth == 0:
		set_ambience_volume_scale(1.0, fade_time)


func _ambience_target_db() -> float:
	return linear_to_db(maxf(_ambience_volume_scale, 0.0001))


func _tween_ambience_volume(fade_time: float) -> void:
	if _ambience_player == null:
		return
	if _ambience_volume_tween and _ambience_volume_tween.is_valid():
		_ambience_volume_tween.kill()
	var target := _ambience_target_db()
	if fade_time <= 0.0:
		_ambience_player.volume_db = target
		return
	_ambience_volume_tween = create_tween()
	_ambience_volume_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ambience_volume_tween.tween_property(_ambience_player, "volume_db", target, fade_time)


func _crossfade(player: AudioStreamPlayer, stream: AudioStream, fade_time: float, loop_stream: bool) -> void:
	if player == null:
		return
	if player.stream == stream and player.playing:
		return

	if player.playing and fade_time > 0.0:
		var out_tween := create_tween()
		out_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		out_tween.tween_property(player, "volume_db", -40.0, fade_time)
		await out_tween.finished
	player.stop()

	if stream == null:
		return

	var target_db := _ambience_target_db() if player == _ambience_player else 0.0
	_set_stream_loop(stream, loop_stream)
	player.stream = stream
	player.volume_db = -40.0 if fade_time > 0.0 else target_db
	player.play()
	if fade_time > 0.0:
		var in_tween := create_tween()
		in_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		in_tween.tween_property(player, "volume_db", target_db, fade_time)


func _set_stream_loop(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = should_loop


func _free_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_pool:
		if not player.playing:
			return player
	return _sfx_pool[0] if not _sfx_pool.is_empty() else null


func _free_sfx_3d_player() -> AudioStreamPlayer3D:
	for player in _sfx_3d_pool:
		if not player.playing:
			return player
	return _sfx_3d_pool[0] if not _sfx_3d_pool.is_empty() else null
