extends Node
## Gerenciador de áudio independente: buses, persistência, transições e feedback original.

const SETTINGS_PATH := "user://audio_settings.cfg"
const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_UI := "UI"
const SAMPLE_RATE := 22050
const SFX_POOL_SIZE := 8

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next_player := 0
var _ui_player: AudioStreamPlayer
var _music_tween: Tween
var _settings := {
	"master": 1.0,
	"music": 0.72,
	"sfx": 0.85,
	"ui": 0.9,
	"muted": false
}

func _ready() -> void:
	_ensure_buses()
	_load_settings()
	_music_player = _make_player("MusicPlayer", BUS_MUSIC)
	for player_index in range(SFX_POOL_SIZE):
		_sfx_players.append(_make_player("SfxPlayer_%02d" % (player_index + 1), BUS_SFX))
	_ui_player = _make_player("UiPlayer", BUS_UI)
	play_music(_make_original_ambient_music(), 1.8)


func _ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX, BUS_UI]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, BUS_MASTER)


func _make_player(player_name: String, bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = bus_name
	add_child(player)
	return player


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		_apply_settings()
		return
	for key in ["master", "music", "sfx", "ui"]:
		var stored_value = config.get_value("audio", key, _settings[key])
		_settings[key] = clampf(float(stored_value), 0.0, 1.0) if stored_value is int or stored_value is float else _settings[key]
	var stored_mute = config.get_value("audio", "muted", _settings.muted)
	_settings.muted = stored_mute if stored_mute is bool else false
	_apply_settings()


func _save_settings() -> void:
	var config := ConfigFile.new()
	for key in _settings.keys():
		config.set_value("audio", key, _settings[key])
	var save_error := config.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("AudioManager: não foi possível salvar as preferências de áudio (%s)." % error_string(save_error))


func _apply_settings() -> void:
	_set_bus_level(BUS_MASTER, float(_settings.master))
	_set_bus_level(BUS_MUSIC, float(_settings.music))
	_set_bus_level(BUS_SFX, float(_settings.sfx))
	_set_bus_level(BUS_UI, float(_settings.ui))
	var master_index := AudioServer.get_bus_index(BUS_MASTER)
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, bool(_settings.muted))


func _set_bus_level(bus_name: String, linear_level: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	var safe_level := clampf(linear_level, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(safe_level, 0.0001)))


func set_volume(bus_name: String, linear_level: float) -> void:
	var key := bus_name.to_lower()
	var canonical_buses := {
		"master": BUS_MASTER,
		"music": BUS_MUSIC,
		"sfx": BUS_SFX,
		"ui": BUS_UI
	}
	if not canonical_buses.has(key):
		return
	_settings[key] = clampf(linear_level, 0.0, 1.0)
	_set_bus_level(str(canonical_buses[key]), float(_settings[key]))
	_save_settings()


func get_volume(bus_name: String) -> float:
	var key := bus_name.to_lower()
	return float(_settings.get(key, 1.0))


func set_muted(is_muted: bool) -> void:
	_settings.muted = is_muted
	var master_index := AudioServer.get_bus_index(BUS_MASTER)
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, is_muted)
	_save_settings()


func is_muted() -> bool:
	return bool(_settings.muted)


func play_music(stream: AudioStream, fade_seconds: float = 0.8) -> void:
	if stream == null:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_player.stream = stream
	_music_player.volume_db = -60.0
	_music_player.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", 0.0, maxf(0.0, fade_seconds))


func stop_music(fade_seconds: float = 0.8) -> void:
	if not is_instance_valid(_music_player) or not _music_player.playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -60.0, maxf(0.0, fade_seconds))
	_music_tween.tween_callback(_music_player.stop)


func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null or _sfx_players.is_empty():
		return
	# Usa primeiro um canal livre; em picos, recicla canais em round-robin.
	var selected_player: AudioStreamPlayer
	for offset in range(_sfx_players.size()):
		var index := (_sfx_next_player + offset) % _sfx_players.size()
		var candidate := _sfx_players[index]
		if is_instance_valid(candidate) and not candidate.playing:
			selected_player = candidate
			_sfx_next_player = (index + 1) % _sfx_players.size()
			break
	if selected_player == null:
		selected_player = _sfx_players[_sfx_next_player]
		_sfx_next_player = (_sfx_next_player + 1) % _sfx_players.size()
	selected_player.stream = stream
	selected_player.volume_db = volume_db
	selected_player.play()


func play_ui_feedback() -> void:
	if not is_instance_valid(_ui_player):
		return
	_ui_player.stream = _make_original_ui_tone()
	_ui_player.play()


func _make_original_ui_tone() -> AudioStreamWAV:
	var duration := 0.075
	var frames := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for frame in range(frames):
		var progress := float(frame) / float(frames)
		var envelope := pow(1.0 - progress, 2.2)
		var frequency := lerpf(740.0, 1040.0, progress)
		var sample := sin(TAU * frequency * float(frame) / float(SAMPLE_RATE)) * envelope * 0.16
		pcm.encode_s16(frame * 2, int(round(sample * 32767.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	return stream


func _make_original_ambient_music() -> AudioStreamWAV:
	# Camada ambiente original e procedural: 12 s, estéreo, em loop contínuo.
	# As frequências-base completam ciclos inteiros no intervalo para evitar estalos no loop.
	const ambient_rate := 11025
	const ambient_seconds := 12.0
	var frames := int(ambient_rate * ambient_seconds)
	var pcm := PackedByteArray()
	pcm.resize(frames * 4)
	for frame in range(frames):
		var time := float(frame) / float(ambient_rate)
		var slow_breath := 0.88 + 0.12 * sin(TAU * time / ambient_seconds)
		var distant_pulse := 0.5 + 0.5 * sin(TAU * time / 6.0)
		var bass := sin(TAU * 55.0 * time) * 0.105
		var fifth := sin(TAU * 82.5 * time + 0.18) * 0.052
		var octave := sin(TAU * 110.0 * time + 0.42) * 0.026
		var high_halo := sin(TAU * 165.0 * time + 0.7) * 0.018
		var left_sample := (bass + fifth + octave + high_halo) * slow_breath
		var right_sample := (bass * 0.96 + fifth * 1.04 + octave * 0.9 + high_halo * 1.08) * (0.9 + 0.1 * distant_pulse)
		pcm.encode_s16(frame * 4, int(round(clampf(left_sample, -1.0, 1.0) * 32767.0)))
		pcm.encode_s16(frame * 4 + 2, int(round(clampf(right_sample, -1.0, 1.0) * 32767.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = ambient_rate
	stream.stereo = true
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	stream.data = pcm
	return stream
