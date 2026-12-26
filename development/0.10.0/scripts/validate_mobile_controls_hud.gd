extends Node
## Exercita joystick, botões táteis e geometria responsiva da HUD.

const MOBILE_CONTROLS = preload("res://scripts/mobile_controls.gd")
const GAME_HUD = preload("res://scripts/game_hud.gd")

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var controls := MOBILE_CONTROLS.new()
	add_child(controls)
	await get_tree().process_frame

	if controls.movement_joystick == null:
		_fail("joystick virtual não foi criado")
		return
	if controls.action_buttons.size() != 3:
		_fail("HUD de controles deve criar interação, ataque e corrida")
		return
	for action in ["interact", "attack", "run"]:
		var button: Button = controls.action_buttons.get(action)
		if button == null or button.mouse_filter != Control.MOUSE_FILTER_STOP:
			_fail("botão tátil ausente ou sem receber toque: " + action)
			return

	# Vetor omnidirecional, zona morta, limite radial e liberação do movimento.
	var joystick = controls.movement_joystick
	joystick.active = true
	joystick.call("_update_vector", joystick.size * 0.5 + Vector2(joystick.radius, 0.0))
	if not Input.is_action_pressed("move_right") or Input.is_action_pressed("move_left"):
		_fail("joystick não converteu movimento horizontal para a direita")
		return
	if absf(joystick.vector.length() - 1.0) > 0.02:
		_fail("joystick não limitou o vetor ao raio máximo")
		return
	joystick.call("_update_vector", joystick.size * 0.5 + Vector2(0.0, -joystick.radius))
	if not Input.is_action_pressed("move_up") or Input.is_action_pressed("move_down"):
		_fail("joystick não converteu movimento vertical para cima")
		return
	joystick.call("_update_vector", joystick.size * 0.5 + Vector2(joystick.radius * 0.05, 0.0))
	if joystick.vector != Vector2.ZERO:
		_fail("zona morta do joystick não neutralizou toque leve")
		return
	joystick.cancel_input()
	if Input.is_action_pressed("move_up") or Input.is_action_pressed("move_right"):
		_fail("cancelamento do joystick deixou movimento pressionado")
		return

	# Pressionar/soltar cada botão deve refletir no InputMap.
	for action in ["interact", "attack", "run"]:
		var button: Button = controls.action_buttons[action]
		button.emit_signal("button_down")
		if not Input.is_action_pressed(action):
			_fail("pressionamento não acionou a ação: " + action)
			return
		button.emit_signal("button_up")
		if Input.is_action_pressed(action):
			_fail("soltura não liberou a ação: " + action)
			return

	controls._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	for action in ["move_left", "move_right", "move_up", "move_down", "interact", "attack", "run"]:
		if Input.is_action_pressed(action):
			_fail("perda de foco deixou ação presa: " + action)
			return
	remove_child(controls)
	controls.free()

	# A HUD é instanciada com os autoloads reais do projeto.
	var hud := GAME_HUD.new()
	add_child(hud)
	await get_tree().process_frame
	if hud.status_panel == null or hud.mission_panel == null or hud.inventory_button == null:
		_fail("HUD principal não construiu os painéis obrigatórios")
		return

	hud.call("_layout_for_viewport", Vector2(360.0, 640.0))
	if hud.minimap.visible:
		_fail("minimapa deveria ficar oculto no layout móvel estreito")
		return
	if hud.status_panel.position != Vector2(16.0, 16.0) or hud.inventory_button.position != Vector2(16.0, 146.0):
		_fail("HUD móvel não aplicou os alinhamentos superiores esperados")
		return
	if hud.status_panel.custom_minimum_size.x != 328.0 or hud.inventory_button.custom_minimum_size.x != 328.0:
		_fail("painéis móveis não respeitaram a largura útil e as margens laterais")
		return
	if not hud.mission_panel.visible or not hud.service_access_row.visible:
		_fail("contratos e acessos de serviço devem iniciar visíveis no layout móvel")
		return
	if hud.inventory_panel.visible or hud.economy_panel.visible:
		_fail("painéis secundários devem iniciar fechados para não cobrir a HUD")
		return

	hud.call("_toggle_inventory")
	if not hud.inventory_panel.visible or hud.mission_panel.visible or hud.service_access_row.visible:
		_fail("abertura do inventário não ocultou painéis concorrentes")
		return
	hud.call("_toggle_inventory")
	if hud.inventory_panel.visible or not hud.mission_panel.visible or not hud.service_access_row.visible:
		_fail("fechamento do inventário não restaurou a HUD móvel")
		return

	hud.call("_open_economy_panel", "shop")
	if not hud.economy_panel.visible or hud.mission_panel.visible or hud.service_access_row.visible:
		_fail("abertura de serviço não isolou o painel econômico")
		return
	hud.call("_layout_for_viewport", Vector2(412.0, 915.0))
	if hud.economy_panel.custom_minimum_size.x != 380.0:
		_fail("painel econômico não acompanhou a largura de um segundo formato móvel")
		return

	hud.call("_layout_for_viewport", Vector2(1280.0, 720.0))
	if not hud.minimap.visible or hud.minimap.position != Vector2(1106.0, 18.0):
		_fail("minimapa não foi restaurado no layout amplo")
		return

	print("MOBILE_CONTROLS_HUD_OK: joystick vectors/deadzone/cancel, action buttons, focus release, mobile layouts, panel toggles and minimap visibility.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("MOBILE_CONTROLS_HUD_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
