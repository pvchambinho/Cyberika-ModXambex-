extends SceneTree
## Valida trilha ambiente original em loop, buses independentes, controles, persistência e cue sintetizado.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager_script: Script = load("res://scripts/audio_manager.gd")
	if manager_script == null:
		_fail("AudioManager não pôde ser carregado")
		return
	var manager: Node = manager_script.new()
	root.add_child(manager)
	await process_frame
	var music_player := manager.get("_music_player") as AudioStreamPlayer
	if music_player == null or not music_player.playing or not music_player.stream is AudioStreamWAV:
		_fail("trilha ambiente original não iniciou automaticamente")
		return
	var ambient_stream := music_player.stream as AudioStreamWAV
	if ambient_stream.mix_rate != 11025 or not ambient_stream.stereo:
		_fail("trilha ambiente precisa manter taxa de 11025 Hz e estéreo")
		return
	if ambient_stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or ambient_stream.loop_end <= 0:
		_fail("trilha ambiente não está configurada para loop contínuo")
		return
	if ambient_stream.data.size() < 11025 * 12 * 4:
		_fail("trilha ambiente está incompleta ou curta demais")
		return
	for bus_name in ["Master", "Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			_fail("bus de áudio ausente: " + bus_name)
			return
	manager.call("set_volume", "Music", 0.4)
	if not is_equal_approx(float(manager.call("get_volume", "Music")), 0.4):
		_fail("volume de música não foi atualizado")
		return
	# A API aceita nomes de buses sem distinção entre maiúsculas e minúsculas.
	manager.call("set_volume", "music", 0.3)
	var music_bus_index := AudioServer.get_bus_index("Music")
	if music_bus_index < 0 or not is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus_index)), 0.3):
		_fail("nome de bus em minúsculas não aplicou o volume ao bus real")
		return
	manager.call("set_volume", "Music", 0.4)
	manager.call("set_volume", "Music", 1.5)
	if not is_equal_approx(float(manager.call("get_volume", "Music")), 1.0):
		_fail("volume acima do limite não foi restringido")
		return
	manager.call("set_volume", "Music", -0.5)
	if not is_equal_approx(float(manager.call("get_volume", "Music")), 0.0):
		_fail("volume abaixo do limite não foi restringido")
		return
	manager.call("set_volume", "Music", 0.4)
	manager.call("set_volume", "UnknownBus", 0.9)
	manager.call("set_volume", "SFX", 0.6)
	if not is_equal_approx(float(manager.call("get_volume", "SFX")), 0.6):
		_fail("volume de efeitos não foi atualizado")
		return
	manager.call("set_muted", true)
	if not bool(manager.call("is_muted")):
		_fail("mute global não foi ativado")
		return
	manager.call("set_muted", false)
	manager.call("play_ui_feedback")
	var ui_player: AudioStreamPlayer = manager.get_node("UiPlayer")
	if ui_player.stream == null:
		_fail("feedback original da interface não gerou stream")
		return
	if ui_player.stream.get_length() <= 0.0:
		_fail("stream de feedback da interface está vazio")
		return

	# Dois efeitos simultâneos devem ocupar canais distintos, sem cortar o primeiro.
	var test_sfx: AudioStream = manager.call("_make_original_ui_tone")
	manager.call("play_sfx", test_sfx)
	manager.call("play_sfx", test_sfx, -3.0)
	var active_sfx_channels := 0
	for sfx_player in manager.get("_sfx_players"):
		if sfx_player.playing:
			active_sfx_channels += 1
	if active_sfx_channels != 2:
		_fail("efeitos simultâneos não ocuparam dois canais independentes")
		return

	# Uma segunda instância comprova a leitura dos valores gravados em disco.
	manager.call("set_muted", true)
	var restored_manager: Node = manager_script.new()
	root.add_child(restored_manager)
	await process_frame
	if not is_equal_approx(float(restored_manager.call("get_volume", "Music")), 0.4):
		_fail("volume de música não foi restaurado do arquivo")
		return
	if not is_equal_approx(float(restored_manager.call("get_volume", "SFX")), 0.6):
		_fail("volume de efeitos não foi restaurado do arquivo")
		return
	if not bool(restored_manager.call("is_muted")):
		_fail("mute global não foi restaurado do arquivo")
		return

	# Restaura os padrões para que a execução de CI não deixe estado de teste.
	restored_manager.call("set_muted", false)
	restored_manager.call("set_volume", "Music", 0.72)
	restored_manager.call("set_volume", "SFX", 0.85)
	restored_manager.call("set_volume", "UI", 0.9)
	restored_manager.call("set_volume", "Master", 1.0)
	print("AUDIO_MANAGER_OK: original looping ambient music, buses, independent levels, mute, disk persistence and original UI cue.")
	quit(0)


func _fail(message: String) -> void:
	push_error("AUDIO_MANAGER_VALIDATION_FAILED: " + message)
	quit(1)
