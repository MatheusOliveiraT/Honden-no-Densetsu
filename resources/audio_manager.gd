extends Node

const SETTINGS_PATH: String = "user://settings.cfg"
const SFX_POOL_SIZE: int = 8

var bgm_intro_player: AudioStreamPlayer
var bgm_loop_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []

var _current_intro: AudioStream = null
var _current_loop: AudioStream = null
var _bgm_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	load_audio_settings()

func _setup_players() -> void:
	bgm_intro_player = AudioStreamPlayer.new()
	bgm_intro_player.bus = "BGM"
	bgm_intro_player.finished.connect(_on_intro_finished)
	add_child(bgm_intro_player)
	bgm_loop_player = AudioStreamPlayer.new()
	bgm_loop_player.bus = "BGM"
	bgm_loop_player.finished.connect(_on_loop_finished)
	add_child(bgm_loop_player)
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		sfx_players.append(player)

func play_bgm(stream: AudioStream, fade_duration: float = 0.5) -> void:
	play_bgm_with_intro(null, stream, fade_duration)

func play_bgm_with_intro(intro_stream: AudioStream, loop_stream: AudioStream, fade_duration: float = 0.5) -> void:
	if not intro_stream and not loop_stream:
		return
	if _is_bgm_playing() and _current_intro == intro_stream and _current_loop == loop_stream:
		return
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_current_intro = intro_stream
	_current_loop = loop_stream
	_set_stream_loop(intro_stream, false)
	_set_stream_loop(loop_stream, true)
	if _is_bgm_playing() and fade_duration > 0.0:
		var active_player := _get_active_bgm_player()
		var start_linear := db_to_linear(active_player.volume_db)
		_bgm_tween = create_tween()
		_bgm_tween.tween_method(func(val: float):
			_set_player_linear_volume(active_player, val)
		, start_linear, 0.0, fade_duration * 0.5)
		_bgm_tween.tween_callback(func():
			_stop_all_bgm_players()
			_start_configured_bgm(0.0)
		)
		var next_player := _get_target_start_player()
		_bgm_tween.tween_method(func(val: float):
			_set_player_linear_volume(next_player, val)
		, 0.0, 1.0, fade_duration * 0.5)
	elif fade_duration > 0.0:
		_stop_all_bgm_players()
		_start_configured_bgm(0.0)
		var target_player := _get_target_start_player()
		_bgm_tween = create_tween()
		_bgm_tween.tween_method(func(val: float):
			_set_player_linear_volume(target_player, val)
		, 0.0, 1.0, fade_duration)
	else:
		_stop_all_bgm_players()
		_start_configured_bgm(1.0)

func stop_bgm(fade_duration: float = 0.5) -> void:
	if not _is_bgm_playing():
		return
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_current_intro = null
	_current_loop = null
	var active_player := _get_active_bgm_player()
	if fade_duration > 0.0 and active_player:
		var start_linear := db_to_linear(active_player.volume_db)
		_bgm_tween = create_tween()
		_bgm_tween.tween_method(func(val: float):
			_set_player_linear_volume(active_player, val)
		, start_linear, 0.0, fade_duration)
		_bgm_tween.tween_callback(func():
			_stop_all_bgm_players()
		)
	else:
		_stop_all_bgm_players()

func _start_configured_bgm(initial_linear: float = 1.0) -> void:
	_set_player_linear_volume(bgm_intro_player, initial_linear)
	_set_player_linear_volume(bgm_loop_player, initial_linear)
	if _current_intro:
		bgm_intro_player.stream = _current_intro
		bgm_intro_player.play()
	elif _current_loop:
		bgm_loop_player.stream = _current_loop
		bgm_loop_player.play()

func _on_intro_finished() -> void:
	if _current_loop:
		bgm_loop_player.volume_db = bgm_intro_player.volume_db
		bgm_loop_player.stream = _current_loop
		bgm_loop_player.play()

func _on_loop_finished() -> void:
	if _current_loop:
		bgm_loop_player.play()

func _set_player_linear_volume(player: AudioStreamPlayer, linear_val: float) -> void:
	if not is_instance_valid(player):
		return
	var clamped := clampf(linear_val, 0.0001, 1.0)
	player.volume_db = linear_to_db(clamped)

func _set_stream_loop(stream: AudioStream, should_loop: bool) -> void:
	if not stream:
		return
	if "loop" in stream:
		stream.loop = should_loop
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED

func _is_bgm_playing() -> bool:
	return bgm_intro_player.playing or bgm_loop_player.playing

func _get_active_bgm_player() -> AudioStreamPlayer:
	return bgm_intro_player if bgm_intro_player.playing else bgm_loop_player

func _get_target_start_player() -> AudioStreamPlayer:
	return bgm_intro_player if _current_intro != null else bgm_loop_player

func _stop_all_bgm_players() -> void:
	bgm_intro_player.stop()
	bgm_loop_player.stop()
	bgm_intro_player.volume_db = 0.0
	bgm_loop_player.volume_db = 0.0

func play_sfx(stream: AudioStream, pitch_variation: float = 0.0) -> void:
	if not stream:
		return
	var player := _get_available_sfx_player()
	player.stream = stream
	if pitch_variation > 0.0:
		player.pitch_scale = randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	else:
		player.pitch_scale = 1.0
	player.play()

func _get_available_sfx_player() -> AudioStreamPlayer:
	for player in sfx_players:
		if not player.playing:
			return player
	return sfx_players[0]

func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		push_warning("AudioManager: Bus '%s' não encontrado." % bus_name)
		return
	var clamped := clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))

func get_bus_volume(bus_name: String) -> float:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1 or AudioServer.is_bus_mute(bus_idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus_idx))

func save_audio_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("audio", "master", get_bus_volume("Master"))
	config.set_value("audio", "bgm", get_bus_volume("BGM"))
	config.set_value("audio", "sfx", get_bus_volume("SFX"))
	config.save(SETTINGS_PATH)

func load_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		set_bus_volume("Master", config.get_value("audio", "master", 1.0))
		set_bus_volume("BGM", config.get_value("audio", "bgm", 0.5))
		set_bus_volume("SFX", config.get_value("audio", "sfx", 1.0))
	else:
		set_bus_volume("Master", 1.0)
		set_bus_volume("BGM", 0.5)
		set_bus_volume("SFX", 1.0)
