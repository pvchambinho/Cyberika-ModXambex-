extends Node
## Instancia a residência em headless com os autoloads do projeto e valida sistemas conectados.
## Esta integração cobre residência, inventário, menu, HUD e dano de combate com os autoloads reais.

class CombatTarget extends CharacterBody3D:
	var health := 100
	var last_damage_source := Vector3.ZERO
	func _init() -> void:
		var collider := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.45
		collider.shape = sphere
		collider.position.y = 1.0
		add_child(collider)
	func take_damage(amount: int, source_position: Vector3 = Vector3.ZERO) -> void:
		health -= amount
		last_damage_source = source_position

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Cada execução de integração precisa começar com save isolado e válido.
	# Sem XDG_DATA_HOME próprio, outros testes do mesmo job podem deixar um
	# save de derrota/corrupção no diretório global do Godot e contaminar o teste.
	for save_path in ["user://tobias_city_save.json", "user://tobias_city_save.bak", "user://tobias_city_save.tmp"]:
		var absolute_path := ProjectSettings.globalize_path(save_path)
		if FileAccess.file_exists(save_path):
			var remove_result := DirAccess.remove_absolute(absolute_path)
			if remove_result != OK:
				_fail("Não foi possível limpar o save isolado do teste residencial: " + save_path)
				return
	SaveManager.new_game()
	var packed: PackedScene = load("res://scenes/home_interior.tscn")
	if packed == null:
		_fail("Não foi possível carregar a cena da residência.")
		return
	var home: Node3D = packed.instantiate()
	add_child(home)
	await get_tree().process_frame
	await get_tree().physics_frame
	var player := home.get_node_or_null("Player")
	if player == null or not player.is_in_group("player"):
		_fail("Protagonista não foi instanciado no interior.")
		return
	# Simula a suspensão do Android e garante que posição/cena sejam persistidas imediatamente.
	player.global_position = Vector3(-2.5, 0.0, 4.25)
	player.notification(NOTIFICATION_APPLICATION_PAUSED)
	if str(SaveManager.state.get("player", {}).get("scene_id", "")) != "lagoa_da_porta_home" or SaveManager.get_player_position().distance_to(Vector3(-2.5, 0.0, 4.25)) > 0.01:
		_fail("suspensão do aplicativo não persistiu a posição atual da residência.")
		return
	SaveManager.new_game()
	# Verifica se o controlador anima o GLB real em resposta ao movimento e ao ataque.
	var animation_controller := player.get_node_or_null("AnimationController")
	var player_animators := player.find_children("*", "AnimationPlayer", true, false)
	if animation_controller == null or player_animators.is_empty():
		_fail("Controlador de animação ou AnimationPlayer do protagonista ausente.")
		return
	var player_animator := player_animators[0] as AnimationPlayer
	player.velocity = Vector3(1.0, 0.0, 0.0)
	animation_controller.call("_physics_process", 0.016)
	if player_animator.current_animation != "walk":
		_fail("Movimento do protagonista não acionou a animação walk.")
		return
	player.velocity = Vector3(float(player.get("walk_speed")) * 1.2, 0.0, 0.0)
	animation_controller.call("_physics_process", 0.016)
	if player_animator.current_animation != "run":
		_fail("Movimento rápido do protagonista não acionou a animação run.")
		return
	player.velocity = Vector3.ZERO
	animation_controller.call("_physics_process", 0.016)
	if player_animator.current_animation != "idle":
		_fail("Parada do protagonista não retornou à animação idle.")
		return
	# A validação headless não injeta eventos pelo loop de entrada do SO.
	# Testa diretamente a seleção do clip real, mantendo a verificação do AnimationPlayer.
	if not player_animator.has_animation("attack"):
		_fail("Clip attack ausente no modelo do protagonista.")
		return
	animation_controller.call("_play", &"attack")
	if player_animator.current_animation != "attack":
		_fail("Controlador não conseguiu reproduzir a animação attack do protagonista.")
		return
	SaveManager.new_game()
	# A cena pode ter restaurado um estado de derrota carregado no _ready.
	# O teste de dano começa explicitamente com protagonista vivo e animação livre.
	player.set("is_dead", false)
	animation_controller.call("play_idle")
	player.call("apply_damage", 10)
	if player_animator.current_animation != "hit":
		_fail("Dano recebido não acionou a animação hit do protagonista.")
		return
	animation_controller.call("play_idle")
	if player_animator.current_animation != "idle":
		_fail("Controlador não conseguiu retornar de hit para idle.")
		return
	var portals := home.find_children("*", "Area3D", true, false)
	if portals.is_empty():
		_fail("Porta de saída não foi instanciada.")
		return
	# Confirma o destino real da porta, não apenas a existência de uma Area3D.
	var exit_portal: Area3D
	var portal_script: Script = load("res://scripts/door_portal.gd")
	for candidate in portals:
		if candidate.get_script() == portal_script:
			exit_portal = candidate as Area3D
			break
	if exit_portal == null:
		_fail("A área de saída não usa o controlador DoorPortal esperado.")
		return
	if exit_portal.destination_scene != "res://scenes/visual_foundation.tscn" or exit_portal.destination_scene_id != "lagoa_da_porta_outside":
		_fail("A porta residencial não aponta para a rua da Lagoa da Porta.")
		return
	if exit_portal.destination_spawn.distance_to(Vector3(0, 0, 3)) > 0.01 or exit_portal.prompt_text.is_empty():
		_fail("Ponto de chegada ou instrução de interação da saída residencial inválido.")
		return
	# Uma chamada tardia após a saída do alcance não pode iniciar uma transição
	# nem acessar um protagonista que já não está associado à porta.
	var portal_prompt := exit_portal.get("prompt") as Label3D
	if portal_prompt == null or portal_prompt.visible:
		_fail("Instrução da porta deve iniciar oculta.")
		return
	var invalid_portal_body := CharacterBody3D.new()
	add_child(invalid_portal_body)
	exit_portal.call("_on_body_entered", invalid_portal_body)
	if exit_portal.get("nearby_player") != null:
		_fail("Porta residencial aceitou corpo que não pertence ao grupo player.")
		invalid_portal_body.queue_free()
		return
	invalid_portal_body.queue_free()
	exit_portal.call("_process", 0.0)
	if portal_prompt.visible:
		_fail("Corpo inválido exibiu a instrução de interação da porta.")
		return
	exit_portal.call("_on_body_entered", player)
	exit_portal.call("_process", 0.0)
	if exit_portal.get("nearby_player") != player or not portal_prompt.visible:
		_fail("Protagonista próximo não ativou a instrução de interação da porta.")
		return
	exit_portal.call("_on_body_exited", player)
	exit_portal.call("_process", 0.0)
	if exit_portal.get("nearby_player") != null or portal_prompt.visible:
		_fail("Saída do alcance não ocultou a instrução da porta.")
		return
	exit_portal.call("_transition")
	if bool(exit_portal.get("transition_started")):
		_fail("Porta iniciou uma transição sem protagonista próximo.")
		return
	exit_portal.set("nearby_player", player)
	exit_portal.set("transition_started", true)
	exit_portal.call("_transition")
	if exit_portal.get("nearby_player") != player or not bool(exit_portal.get("transition_started")):
		_fail("Guarda de transição duplicada alterou inesperadamente o estado da porta.")
		return
	exit_portal.set("nearby_player", null)
	exit_portal.set("transition_started", false)
	var router_script: Script = load("res://scripts/scene_router.gd")
	if router_script == null:
		_fail("Roteador de cenas não foi encontrado.")
		return
	var router = router_script.new()
	if router.call("get_scene_path", "lagoa_da_porta_home") != "res://scenes/home_interior.tscn" or router.call("get_scene_path", "lagoa_da_porta_outside") != "res://scenes/visual_foundation.tscn":
		_fail("Roteador não restaura corretamente os destinos interior e exterior da residência.")
		return
	var bodies := home.find_children("*", "StaticBody3D", true, false)
	if bodies.size() < 2:
		_fail("Piso e paredes físicas não foram instanciados.")
		return
	var architectural_details := get_tree().get_nodes_in_group("home_architectural_details")
	if architectural_details.size() != 1 or architectural_details[0].get_child_count() < 25:
		_fail("Acabamento arquitetônico residencial incompleto ou ausente.")
		return

	var room_finishings := [
		"LivingTextileRug", "BedroomWovenMat", "KitchenFloorRunner",
		"BathroomBathMat", "KitchenCeramicBacksplash", "BathroomMirrorFrame",
		"BathroomMirrorSurface", "LivingCityArtFrame", "LivingPlantPot",
		"LivingPlantStem", "LivingPlantFoliage", "BathroomTowelRail", "BathroomFoldedTowel",
		"LivingWindowFrame", "LivingWindowGlass", "LivingWindowMullion", "LivingWindowSill", "LivingWindowNeon"
	]
	for finishing_name in room_finishings:
		if architectural_details[0].get_node_or_null(finishing_name) == null:
			_fail("Acabamento visual de cômodo ausente: " + finishing_name)
			return
	var window_glass := architectural_details[0].get_node("LivingWindowGlass") as MeshInstance3D
	var window_neon := architectural_details[0].get_node("LivingWindowNeon") as MeshInstance3D
	if window_glass.material_override == null or window_neon.material_override == null:
		_fail("Janela residencial não possui materiais luminosos próprios.")
		return
	if not (window_glass.material_override is StandardMaterial3D) or not (window_neon.material_override is StandardMaterial3D):
		_fail("Materiais da janela residencial não usam shader padrão compatível.")
		return
	if not (window_glass.material_override as StandardMaterial3D).emission_enabled or not (window_neon.material_override as StandardMaterial3D).emission_enabled:
		_fail("Vidro urbano e filete neon precisam manter emissão visual ativa.")
		return
	var room_lights := get_tree().get_nodes_in_group("home_room_lights")
	if room_lights.size() != 4:
		_fail("a residência precisa de quatro focos de luz dedicados, um por cômodo.")
		return
	for room_light in room_lights:
		if not room_light is OmniLight3D or room_light.omni_range < 5.5 or room_light.omni_range > 7.0:
			_fail("iluminação localizada fora dos limites previstos para dispositivos móveis.")
			return
	var furniture_nodes := get_tree().get_nodes_in_group("home_furniture")
	if furniture_nodes.size() != 1:
		_fail("Mobiliário 3D original não foi instanciado na residência.")
		return
	var furniture_meshes := furniture_nodes[0].find_children("*", "MeshInstance3D", true, false)
	if furniture_meshes.size() < 25:
		_fail("Conjunto residencial precisa conter pelo menos 25 partes de malha detalhadas.")
		return
	# Verifica o eixo vertical e a escala geral para impedir que uma exportação Blender Z-up
	# deixe camas, armários e eletrodomésticos tombados no Godot Y-up.
	var furniture_bounds := AABB()
	var has_bounds := false
	for mesh_node in furniture_meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			_fail("Mobiliário importado contém uma malha vazia.")
			return
		var mesh_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		if not has_bounds:
			furniture_bounds = mesh_bounds
			has_bounds = true
		else:
			furniture_bounds = furniture_bounds.merge(mesh_bounds)
	if not has_bounds or furniture_bounds.size.y < 2.3 or furniture_bounds.size.y > 3.5:
		_fail("Mobiliário não está em pé no eixo Y ou a altura total está fora da escala residencial.")
		return
	if furniture_bounds.size.x < 14.0 or furniture_bounds.size.z < 10.0:
		_fail("Mobiliário não cobre os quatro cômodos nas dimensões esperadas.")
		return
	var required_decor := ["Living woven rug", "Living textile picture frame", "Bedside lamp shade", "Kitchen pantry jar", "Bathroom hanging towel"]
	var furniture_names: Array[String] = []
	for mesh_node in furniture_meshes:
		furniture_names.append(str(mesh_node.name))
	for required_name in required_decor:
		if not furniture_names.has(required_name):
			_fail("Detalhe cotidiano residencial ausente: " + required_name)
			return
	var furniture_colliders := get_tree().get_nodes_in_group("home_furniture_colliders")
	if furniture_colliders.size() < 13:
		_fail("Colisões dos móveis principais não foram integradas aos cômodos.")
		return
	var storage := home.get_node_or_null("HomeStorage")
	if storage == null:
		_fail("Armário de armazenamento interativo não foi instanciado.")
		return
	var storage_panel := storage.get("panel") as PanelContainer
	if storage_panel == null:
		_fail("Interface do armazenamento residencial não foi instanciada.")
		return
	storage.call("_fit_panel_to_viewport")
	var viewport_size := get_viewport().get_visible_rect().size
	var expected_panel_width := maxf(1.0, minf(460.0, viewport_size.x - 32.0))
	var expected_panel_height := maxf(1.0, minf(440.0, viewport_size.y - 64.0))
	if not is_equal_approx(storage_panel.custom_minimum_size.x, expected_panel_width) or not is_equal_approx(storage_panel.custom_minimum_size.y, expected_panel_height):
		_fail("Painel de armazenamento não respeitou os limites responsivos do viewport.")
		return
	if storage_panel.position.distance_to(-storage_panel.custom_minimum_size * 0.5) > 0.01:
		_fail("Painel de armazenamento não permaneceu centralizado após ajuste responsivo.")
		return
	var rest_station := home.get_node_or_null("HomeRestStation")
	if rest_station == null:
		_fail("Ponto de descanso junto à cama não foi instanciado.")
		return
	SaveManager.new_game()
	var full_health_player: Dictionary = SaveManager.state["player"].duplicate(true)
	full_health_player["hp"] = int(full_health_player.get("max_hp", 100))
	SaveManager.state["player"] = full_health_player
	rest_station.call("_rest")
	var full_health_prompt := rest_station.get("prompt") as Label3D
	if full_health_prompt == null or full_health_prompt.text != "INTEGRIDADE JÁ ESTÁ COMPLETA":
		_fail("descanso em integridade completa não informou corretamente que a recuperação é desnecessária.")
		return
	if int(SaveManager.state["home"].get("last_rest_unix", 0)) != 0:
		_fail("descanso sem necessidade consumiu o intervalo persistente.")
		return
	var injured_player: Dictionary = SaveManager.state["player"].duplicate(true)
	injured_player["hp"] = 42
	SaveManager.state["player"] = injured_player
	rest_station.call("_rest")
	if int(SaveManager.state["player"].get("hp", 0)) != 100 or int(SaveManager.state["home"].get("last_rest_unix", 0)) <= 0:
		_fail("descanso não restaurou vida ou não persistiu o intervalo.")
		return
	var persisted_rest_time := int(SaveManager.state["home"].get("last_rest_unix", 0))
	injured_player = SaveManager.state["player"].duplicate(true)
	injured_player["hp"] = 25
	SaveManager.state["player"] = injured_player
	rest_station.call("_rest")
	var cooldown_prompt := rest_station.get("prompt") as Label3D
	if int(SaveManager.state["player"].get("hp", 0)) != 25:
		_fail("intervalo de descanso permitiu recuperar vida repetidamente.")
		return
	if int(SaveManager.state["home"].get("last_rest_unix", 0)) != persisted_rest_time:
		_fail("tentativa durante o intervalo alterou o horário persistido do último descanso.")
		return
	if cooldown_prompt == null or not cooldown_prompt.text.begins_with("DESCANSO EM "):
		_fail("intervalo de descanso não apresentou a contagem regressiva ao jogador.")
		return
	SaveManager.add_inventory_item("scrap", 2)
	storage.call("_deposit", "scrap", 2)
	var stored_after_deposit := SaveManager.get_home_storage()
	if SaveManager.get_inventory_quantity("scrap") != 3 or stored_after_deposit.size() != 1 or int(stored_after_deposit[0].get("quantity", 0)) != 2:
		_fail("depósito de itens no armário residencial falhou.")
		return
	storage.call("_withdraw", "scrap", 1)
	if SaveManager.get_inventory_quantity("scrap") != 4 or int(SaveManager.get_home_storage()[0].get("quantity", 0)) != 1:
		_fail("retirada de itens do armário residencial falhou.")
		return
	# Verifica limite de espaços, quantidade insuficiente e operações inválidas do armazenamento.
	SaveManager.new_game()
	SaveManager.state["home"]["storage_capacity"] = 1
	if not SaveManager.deposit_inventory_item("scrap", 1):
		_fail("armazenamento vazio recusou o primeiro tipo de item.")
		return
	var medkits_before_capacity_check := SaveManager.get_inventory_quantity("medkit")
	if SaveManager.deposit_inventory_item("medkit", 1):
		_fail("armazenamento excedeu o limite de espaços configurado.")
		return
	if SaveManager.get_inventory_quantity("medkit") != medkits_before_capacity_check or SaveManager.get_home_storage().size() != 1:
		_fail("falha de capacidade alterou inventário ou armazenamento parcialmente.")
		return
	if SaveManager.withdraw_home_item("scrap", 99) or SaveManager.deposit_inventory_item("scrap", 0):
		_fail("armazenamento aceitou transferência com quantidade inválida ou insuficiente.")
		return
	if SaveManager.get_inventory_quantity("scrap") != 2 or int(SaveManager.get_home_storage()[0].get("quantity", 0)) != 1:
		_fail("transferência inválida modificou o estado persistido do armazenamento.")
		return
	var mod_menu := home.get_node_or_null("ModXambexMenu")
	if mod_menu == null:
		_fail("Menu flutuante ModXambex não foi instanciado no interior.")
		return
	SaveManager.new_game()
	mod_menu.call("_emergency_credits")
	mod_menu.call("_emergency_hypercoins")
	mod_menu.call("_emergency_angel_tokens")
	if int(SaveManager.state["player"].get("credits", 0)) != 1000250 or int(SaveManager.state["player"].get("hypercoins", 0)) != 10000 or int(SaveManager.state["player"].get("angel_tokens", 0)) != 10000:
		_fail("menu ModXambex não aplicou os três auxílios de moeda.")
		return
	mod_menu.call("_toggle_assistance")
	if bool(SaveManager.state["modxambex"].get("assist_enabled", true)):
		_fail("menu ModXambex não desativou a assistência.")
		return
	mod_menu.call("_emergency_credits")
	if int(SaveManager.state["player"].get("credits", 0)) != 1000250 or int(SaveManager.state["player"].get("hypercoins", 0)) != 10000 or int(SaveManager.state["player"].get("angel_tokens", 0)) != 10000:
		_fail("assistência desativada alterou o saldo existente.")
		return
	mod_menu.call("_toggle_assistance")
	var game_hud := home.get_node_or_null("GameHUD")
	if game_hud == null:
		_fail("HUD de campanha não foi instanciado no interior.")
		return
	# Simula um telefone estreito e confirma que todos os painéis do HUD cabem na largura segura.
	var original_viewport_size := get_viewport().get_visible_rect().size
	game_hud.call("_layout_for_viewport", Vector2(360.0, 640.0))
	var mobile_safe_width := 328.0
	for hud_control_name in ["", "EconomyServicesPanel", "MissionTracker"]:
		var hud_control: Control
		if hud_control_name.is_empty():
			hud_control = game_hud.get("status_panel") as Control
		else:
			hud_control = game_hud.get_node_or_null(hud_control_name) as Control
		if hud_control == null or hud_control.position.x < 0.0 or hud_control.position.x + hud_control.custom_minimum_size.x > 360.01 or hud_control.custom_minimum_size.x > mobile_safe_width + 0.01:
			_fail("Painel do HUD ultrapassou a largura segura em viewport móvel: " + hud_control_name)
			return
	var mobile_inventory_panel := game_hud.get("inventory_panel") as Control
	if mobile_inventory_panel == null or mobile_inventory_panel.position.x + mobile_inventory_panel.custom_minimum_size.x > 360.01 or mobile_inventory_panel.custom_minimum_size.x > mobile_safe_width + 0.01:
		_fail("Painel do inventário ultrapassou a largura segura em viewport móvel.")
		return
	var mobile_inventory_button := game_hud.get("inventory_button") as Control
	var mobile_service_row := game_hud.get("service_access_row") as Control
	if mobile_inventory_button == null or mobile_service_row == null or mobile_inventory_button.position.x + mobile_inventory_button.custom_minimum_size.x > 360.01 or mobile_service_row.position.x + mobile_service_row.custom_minimum_size.x > 360.01:
		_fail("Controles de inventário ou serviços ultrapassaram a largura do telefone.")
		return
	game_hud.call("_layout_for_viewport", original_viewport_size)
	# Alternância dos painéis evita sobreposição no HUD de uma única coluna.
	game_hud.call("_toggle_inventory")
	if not bool(mobile_inventory_panel.visible) or bool(game_hud.get("mission_panel").visible) or bool(game_hud.get("economy_panel").visible):
		_fail("Abrir inventário não ocultou os painéis concorrentes do HUD.")
		return
	game_hud.call("_open_economy_panel", "clinic")
	if bool(mobile_inventory_panel.visible) or bool(game_hud.get("mission_panel").visible) or not bool(game_hud.get("economy_panel").visible):
		_fail("Abrir serviço não alternou corretamente os painéis do HUD.")
		return
	game_hud.call("_close_economy_panel")
	if bool(game_hud.get("economy_panel").visible) or not bool(game_hud.get("mission_panel").visible):
		_fail("Fechar serviço não restaurou o rastreador de contratos.")
		return
	# Também cobre a direção inversa: inventário aberto a partir de um serviço.
	game_hud.call("_open_economy_panel", "shop")
	game_hud.call("_toggle_inventory")
	if not bool(mobile_inventory_panel.visible) or bool(game_hud.get("economy_panel").visible) or bool(game_hud.get("mission_panel").visible):
		_fail("Abrir inventário durante um serviço deixou painéis concorrentes visíveis.")
		return
	game_hud.call("_toggle_inventory")
	if bool(mobile_inventory_panel.visible) or bool(game_hud.get("economy_panel").visible) or not bool(game_hud.get("mission_panel").visible):
		_fail("Fechar inventário não restaurou o rastreador após alternância de serviço.")
		return
	# Garante que a bancada da cozinha abre o painel de fabricação real da campanha.
	var kitchen_station := home.get_node_or_null("HomeKitchenStation")
	if kitchen_station == null or not kitchen_station.has_method("_open_workshop"):
		_fail("Bancada de fabricação residencial não foi instanciada ou perdeu sua integração.")
		return
	var kitchen_prompt := kitchen_station.get("prompt") as Label3D
	if kitchen_prompt == null or kitchen_prompt.text != "E — USAR BANCADA" or kitchen_prompt.visible:
		_fail("Bancada residencial não inicializou a instrução de interação oculta.")
		return
	# Isola os testes de callback do sinal físico para impedir que a sobreposição
	# inicial do protagonista interfira na verificação de rejeição de entidades.
	kitchen_station.set("monitoring", false)
	await get_tree().physics_frame
	kitchen_station.set("nearby_player", null)
	var non_player_body := Node3D.new()
	kitchen_station.call("_on_body_entered", non_player_body)
	if kitchen_station.get("nearby_player") != null:
		_fail("Bancada residencial aceitou uma entidade que não é o protagonista.")
		non_player_body.free()
		return
	non_player_body.free()
	kitchen_station.call("_process", 0.0)
	if kitchen_prompt.visible:
		_fail("Entidade inválida exibiu a instrução de interação da bancada.")
		return
	kitchen_station.call("_on_body_entered", player)
	kitchen_station.call("_process", 0.0)
	if kitchen_station.get("nearby_player") != player or not kitchen_prompt.visible:
		_fail("Proximidade do protagonista não exibiu a instrução da bancada.")
		return
	kitchen_station.call("_on_body_exited", player)
	kitchen_station.call("_process", 0.0)
	if kitchen_station.get("nearby_player") != null or kitchen_prompt.visible:
		_fail("Saída do alcance não ocultou a instrução da bancada.")
		return
	kitchen_station.set("monitoring", true)
	if not bool(kitchen_station.call("_open_workshop")):
		_fail("Bancada residencial não encontrou o HUD para abrir a fabricação.")
		return
	# Os controles antigos da lista são liberados via queue_free; aguarda
	# a árvore processar a remoção antes de validar o novo conteúdo da oficina.
	await get_tree().process_frame
	var economy_panel = game_hud.get("economy_panel")
	var economy_list = game_hud.get("economy_list")
	if str(game_hud.get("economy_mode")) != "crafting" or economy_panel == null or not economy_panel.visible:
		_fail("Bancada residencial não abriu o painel de fabricação no modo correto.")
		return
	if economy_list == null or economy_list.get_child_count() < 2 or str(economy_list.get_child(0).text) != "OFICINA // FABRICAÇÃO":
		_fail("Painel de fabricação não apresentou a oficina e suas receitas.")
		return
	SaveManager.new_game()
	var hud_player: Dictionary = SaveManager.state["player"]
	hud_player["hp"] = 50
	SaveManager.state["player"] = hud_player
	game_hud.call("_use_consumable", "medkit")
	if int(SaveManager.state["player"].get("hp", 0)) != 95 or SaveManager.get_inventory_quantity("medkit") != 1:
		_fail("uso do injetor médico pelo inventário falhou.")
		return
	SaveManager.add_inventory_item("pistol_mk2", 1)
	SaveManager.add_inventory_item("armor_patch", 1)
	game_hud.call("_equip_inventory_item", "pistol_mk2")
	game_hud.call("_equip_inventory_item", "armor_patch")
	if int(SaveManager.state["player"].get("weapon_damage", 0)) != 42 or int(SaveManager.state["player"].get("armor_level", 0)) != 5:
		_fail("equipamento de arma ou armadura não foi aplicado.")
		return
	if SaveManager.get_inventory_quantity("pistol_mk2") != 0 or SaveManager.get_inventory_quantity("armor_patch") != 0:
		_fail("instalação de equipamento não consumiu os itens do inventário.")
		return
	game_hud.call("_equip_inventory_item", "pistol_mk2")
	game_hud.call("_equip_inventory_item", "armor_patch")
	if SaveManager.get_inventory_quantity("pistol_mk2") != 0 or SaveManager.get_inventory_quantity("armor_patch") != 0:
		_fail("equipamento já instalado foi duplicado sem item no inventário.")
		return
	var kitchen := home.get_node_or_null("HomeKitchenStation")
	if kitchen == null:
		_fail("bancada doméstica da cozinha não foi instanciada.")
		return
	if not bool(kitchen.call("_open_workshop")):
		_fail("bancada doméstica não encontrou o HUD para abrir a fabricação.")
		return
	await get_tree().process_frame
	economy_panel = game_hud.get("economy_panel") as Control
	if str(game_hud.get("economy_mode")) != "crafting" or economy_panel == null or not economy_panel.visible:
		_fail("bancada doméstica não abriu o painel compartilhado da Oficina.")
		return
	game_hud.call("_service_craft_item", "medkit")
	if SaveManager.get_inventory_quantity("medkit") != 2 or SaveManager.get_inventory_quantity("scrap") != 1 or int(SaveManager.state["player"].get("credits", 0)) != 230:
		_fail("fabricação pela cozinha não consumiu materiais e créditos ou não entregou o item.")
		return
	game_hud.call("_close_economy_panel")
	# A morte deve congelar o protagonista e oferecer retorno gratuito ou revive pago.
	SaveManager.new_game()
	var death_test_player: Dictionary = SaveManager.state["player"].duplicate(true)
	death_test_player["hp"] = 10
	death_test_player["hypercoins"] = 3
	SaveManager.state["player"] = death_test_player
	player.global_position = Vector3(2.0, 0.0, -1.0)
	player.call("apply_damage", 20)
	if player_animator.current_animation != "death":
		_fail("Derrota não acionou a animação death do protagonista.")
		return
	if not bool(player.get("is_dead")) or int(SaveManager.state["player"].get("hp", -1)) != 0 or not bool(SaveManager.state["player"].get("death_pending", false)):
		_fail("derrota não congelou o protagonista ou não persistiu o estado de morte.")
		return
	if SaveManager.get_player_position().distance_to(Vector3(2.0, 0.0, -1.0)) > 0.01:
		_fail("local exato da derrota não foi persistido para recuperação após reinício.")
		return
	if float(game_hud.get("death_panel").custom_minimum_size.x) > 360.0:
		_fail("painel de derrota excede a largura segura para celulares.")
		return
	if not bool(game_hud.get("death_panel").get_parent().get_parent().visible):
		_fail("HUD não apresentou as opções de retorno após a derrota.")
		return
	if not bool(player.call("revive_at_death")):
		_fail("reviver no local falhou mesmo com Hypercoins suficientes.")
		return
	if player_animator.current_animation != "idle":
		_fail("Reviver não restaurou a animação idle do protagonista.")
		return
	var revived_player: Dictionary = SaveManager.state["player"]
	if int(revived_player.get("hypercoins", -1)) != 1 or int(revived_player.get("hp", 0)) != int(revived_player.get("max_hp", 100)) or bool(revived_player.get("death_pending", false)):
		_fail("revive não cobrou exatamente 2 Hypercoins ou não restaurou a vida.")
		return
	game_hud.call("_close_death_choices")
	if bool(player.call("revive_at_death")) or int(SaveManager.state["player"].get("hypercoins", -1)) != 1:
		_fail("revive duplicado cobrou Hypercoins mais de uma vez.")
		return
	death_test_player = SaveManager.state["player"].duplicate(true)
	death_test_player["hp"] = 10
	death_test_player["hypercoins"] = 1
	SaveManager.state["player"] = death_test_player
	player.call("apply_damage", 20)
	if not bool(game_hud.get("death_revive_button").disabled):
		_fail("botão de revive não foi bloqueado quando o saldo é insuficiente.")
		return
	if bool(player.call("revive_at_death")):
		_fail("revive foi permitido sem as 2 Hypercoins necessárias.")
		return
	player.set("is_dead", false)
	game_hud.call("_close_death_choices")
	SaveManager.new_game()
	var combat_script: Script = load("res://scripts/player_combat.gd")
	if combat_script == null or not combat_script.can_instantiate():
		_fail("Script de combate não compilou corretamente.")
		return
	var combat := player.get_node_or_null("PlayerCombat")
	if combat == null:
		_fail("Componente de combate do protagonista não foi instanciado.")
		return
	# Usa o mesmo equipamento de 42 de dano já validado no mercado; new_game inicia com a pistola MK-I de 28.
	var combat_loadout: Dictionary = SaveManager.state["player"].duplicate(true)
	combat_loadout["equipped_weapon"] = "pistol_mk2"
	combat_loadout["weapon_damage"] = 42
	SaveManager.state["player"] = combat_loadout
	# Usa um alvo com corpo físico real em um trecho livre, como os inimigos do jogo.
	player.global_position = Vector3(35.0, 0.0, 35.0)
	player.get_node("VisualRoot").rotation.y = 0.0
	var target := CombatTarget.new()
	target.add_to_group("enemies")
	add_child(target)
	target.global_position = player.global_position + Vector3(0, 0, -1.2)
	# Aguarda o servidor de física registrar o collider recém-instanciado antes do raycast.
	await get_tree().physics_frame
	player.set("is_dead", true)
	combat.call("_attack")
	if target.health != 100:
		_fail("protagonista derrotado ainda consegue atacar.")
		return
	player.set("is_dead", false)
	combat.call("_attack")
	if target.health != 58:
		_fail("ataque do protagonista não aplicou o dano da arma equipada.")
		return
	if target.last_damage_source.distance_to(player.global_position) > 0.01:
		_fail("ataque não transmitiu a origem correta para a reação direcional do inimigo.")
		return
	target.remove_from_group("enemies")
	target.queue_free()
	var cameras := home.find_children("*", "Camera3D", true, false)
	if cameras.is_empty():
		_fail("Câmera isométrica da residência ausente.")
		return
	home.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("HOME_SCENE_OK: original furniture meshes, 13 furniture colliders, player, portal, storage, ModXambex menu and camera instantiated.")
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("HOME_SCENE_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
