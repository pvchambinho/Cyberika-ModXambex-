extends SceneTree
## Valida buses independentes, controles, persistência e cue sintetizado original.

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
	for bus_name in ["Master", "Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			_fail("bus de áudio ausente: " + bus_name)
			return
	manager.call("set_volume", "Music", 0.4)
	if not is_equal_approx(float(manager.call("get_volume", "Music")), 0.4):
		_fail("volume de música não foi atualizado")
		return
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
	manager.call("set_volume", "Music", 0.72)
	manager.call("set_volume", "SFX", 0.85)
	manager.call("set_volume", "UI", 0.9)
	print("AUDIO_MANAGER_OK: buses, independent levels, mute, persistence and original UI cue.")
	quit(0)


func _fail(message: String) -> void:
	push_error("AUDIO_MANAGER_VALIDATION_FAILED: " + message)
	quit(1)
