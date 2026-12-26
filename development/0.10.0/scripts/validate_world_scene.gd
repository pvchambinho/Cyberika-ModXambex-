extends Node
## Testa a fatia de rua com protagonista, raider 3D e recompensas de combate.

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# Cada execução automatizada usa um perfil isolado: testes anteriores podem
	# deixar um save propositalmente inválido para exercitar a recuperação.
	for save_path in [
		"user://tobias_city_save.json",
		"user://tobias_city_save.tmp",
		"user://tobias_city_save.bak",
		"user://tobias_city_save.0.9.3.bak"
	]:
		var absolute_path := ProjectSettings.globalize_path(save_path)
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(absolute_path)
	# O autoload pode ter inicializado antes da limpeza e bloqueado gravações
	# ao encontrar um save corrompido deixado por outra validação; o teste usa
	# diretório de usuário isolado e recria explicitamente um estado limpo.
	SaveManager.save_write_blocked = false
	SaveManager.new_game()
	if not SaveManager.save_game():
		_fail("Não foi possível preparar o salvamento limpo do teste de mundo.")
		return
	# Um temporário truncado nunca pode substituir o último save válido.
	var invalid_temp := FileAccess.open("user://tobias_city_save.tmp", FileAccess.WRITE)
	if invalid_temp == null:
		_fail("Não foi possível preparar o teste de integridade do arquivo temporário.")
		return
	invalid_temp.store_string("{invalid-json")
	invalid_temp.close()
	if SaveManager.call("_verify_temporary_save"):
		_fail("A verificação aceitou um arquivo temporário JSON inválido.")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.tmp"))
	if not SaveManager.save_game():
		_fail("Salvamento válido falhou após rejeitar o temporário corrompido.")
		return
	var credits_before := int(SaveManager.state["player"].get("credits", 0))
	var xp_before := int(SaveManager.state["player"].get("experience", 0))
	var packed: PackedScene = load("res://scenes/visual_foundation.tscn")
	if packed == null:
		_fail("Cena da rua não carregou.")
		return
	var world: Node3D = packed.instantiate()
	add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame
	var player_nodes := get_tree().get_nodes_in_group("player_character")
	if player_nodes.size() != 1:
		_fail("A cena principal precisa registrar exatamente um protagonista para os sistemas de navegação.")
		return
	var player := player_nodes[0] as CharacterBody3D
	var hud_nodes := get_tree().get_nodes_in_group("game_hud")
	if hud_nodes.size() != 1:
		_fail("A cena principal precisa instanciar exatamente uma HUD de campanha.")
		return
	var minimap := hud_nodes[0].get_node_or_null("WorldMiniMap")
	if minimap == null or minimap.get("tracked_player") != player_nodes[0]:
		_fail("O minimapa precisa estar integrado à HUD e acompanhar o protagonista ativo.")
		return
	if (minimap as Control).custom_minimum_size != Vector2(156.0, 156.0):
		_fail("O minimapa precisa manter dimensões mínimas consistentes.")
		return
	print("WORLD_TEST_STAGE: minimap linked to player")
	var mobile_control_layers := get_tree().get_nodes_in_group("mobile_controls")
	if mobile_control_layers.size() != 1:
		_fail("A cena principal precisa instanciar exatamente uma camada de controles táteis.")
		return
	var mobile_controls: Node = mobile_control_layers[0]
	var joystick := mobile_controls.get_node_or_null("MovementJoystick")
	if joystick == null or not joystick is Control:
		_fail("O analógico virtual de movimento está ausente.")
		return
	for required_button in ["InteractButton", "AttackButton", "RunButton"]:
		var action_button := mobile_controls.get_node_or_null(required_button) as Button
		if action_button == null or action_button.custom_minimum_size.x < 56.0 or action_button.custom_minimum_size.y < 56.0:
			_fail("Botão tátil ausente ou pequeno demais para uso em celular: " + required_button)
			return
	mobile_controls.call("_set_move_vector", Vector2(1.0, 0.0))
	if not Input.is_action_pressed("move_right"):
		_fail("O analógico virtual não transmite movimento para a direita.")
		return
	mobile_controls.call("_set_move_vector", Vector2(-1.0, 0.0))
	if not Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		_fail("O analógico virtual não atualiza corretamente a troca de direção.")
		return
	mobile_controls.call("_set_move_vector", Vector2.ZERO)
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		_fail("O analógico virtual não libera as ações ao retornar ao centro.")
		return
	print("WORLD_TEST_STAGE: mobile controls and movement mapping validated")
	# Integração física: a ação recebida do controle precisa deslocar o CharacterBody3D.
	var movement_start: Vector3 = player.global_position
	Input.action_press("move_right")
	for movement_frame in range(8):
		await get_tree().physics_frame
	Input.action_release("move_right")
	await get_tree().physics_frame
	var physical_displacement := Vector2(player.global_position.x - movement_start.x, player.global_position.z - movement_start.z).length()
	if physical_displacement < 0.05:
		_fail("Input de movimento foi recebido, mas não deslocou fisicamente o protagonista.")
		return
	print("WORLD_TEST_STAGE: physical player movement validated; displacement=", physical_displacement)
	# Exercise responsive HUD layout at a common Android portrait resolution.
	var hud: Node = hud_nodes[0]
	hud.call("_layout_for_viewport", Vector2(393.0, 873.0))
	if minimap.visible:
		_fail("O minimapa deve ficar oculto em viewport móvel estreita.")
		return
	if (hud.get("status_panel") as Control).custom_minimum_size.x > 361.0:
		_fail("O painel de status excede a largura útil do celular.")
		return
	if (hud.get("inventory_panel") as Control).position != (hud.get("mission_panel") as Control).position:
		_fail("Painéis móveis sobrepostos precisam compartilhar a mesma âncora para alternância exclusiva.")
		return
	for button_name in ["InteractButton", "AttackButton", "RunButton"]:
		var mobile_button := mobile_controls.get_node(button_name) as Control
		if mobile_button.custom_minimum_size.x < 56.0 or mobile_button.custom_minimum_size.y < 56.0:
			_fail("Controle móvel abaixo do alvo mínimo de toque após layout responsivo: " + button_name)
			return
	hud.call("_layout_for_viewport", Vector2(1280.0, 720.0))
	if not minimap.visible or minimap.position != Vector2(1106.0, 18.0):
		_fail("O minimapa deve retornar à posição desktop ao ampliar a viewport.")
		return
	print("WORLD_TEST_STAGE: responsive HUD validated at mobile and desktop sizes")
	print("WORLD_TEST_STAGE: world instantiated")
	# O Centro deve usar módulos de pavimentação próprios sem remover a colisão
	# contínua que sustenta as rotas e os pontos de gameplay.
	var center_paving_modules := get_tree().get_nodes_in_group("center_paving_modules")
	var center_paving_roots := get_tree().get_nodes_in_group("center_paving_modules_root")
	if center_paving_modules.size() != 16 or center_paving_roots.size() != 1:
		_fail("O núcleo do Centro precisa de 16 módulos de pavimentação e um conjunto raiz.")
		return
	for paving_module in center_paving_modules:
		if paving_module.find_children("*", "MeshInstance3D", true, false).size() < 5:
			_fail("Módulo de pavimentação do Centro sem superfície e juntas visuais: " + paving_module.name)
			return
	var center_ground_colliders := get_tree().get_nodes_in_group("continuous_world_ground_collision")
	if center_ground_colliders.size() != 1:
		_fail("A substituição visual do piso do Centro não pode remover a colisão contínua do mundo.")
		return
	print("WORLD_TEST_STAGE: 16 center paving modules and continuous ground collision validated")
	# Duas fachadas prioritárias do Centro recebem acabamento modular sem
	# criar novos volumes físicos nem alterar as interações já existentes.
	var center_facades := get_tree().get_nodes_in_group("center_facade_modules")
	if center_facades.size() != 2:
		_fail("O Centro precisa dos módulos de fachada da clínica e da feira têxtil.")
		return
	var facade_types: Dictionary = {}
	for facade in center_facades:
		var facade_type := str(facade.get_meta("facade_type", ""))
		if not ["clinic", "textile_market"].has(facade_type) or facade_types.has(facade_type):
			_fail("Módulo de fachada central com tipo inválido ou duplicado: " + facade_type)
			return
		if not bool(facade.get_meta("visual_only", false)):
			_fail("Módulo de fachada central não pode alterar a colisão de gameplay.")
			return
		if facade.find_children("*", "MeshInstance3D", true, false).size() < 8:
			_fail("Fachada central sem densidade mínima de detalhes: " + facade.name)
			return
		facade_types[facade_type] = true
	for required_facade in ["clinic", "textile_market"]:
		if not facade_types.has(required_facade):
			_fail("Fachada prioritária ausente no Centro: " + required_facade)
			return
	print("WORLD_TEST_STAGE: clinic and textile market facade modules validated")

	# Seis fachadas originais compõem a avenida central; os dois edifícios
	# novos substituem as oficinas repetidas sem alterar posição ou volume físico.
	var center_avenue_buildings := get_tree().get_nodes_in_group("street_buildings")
	var center_avenue_building_colliders := get_tree().get_nodes_in_group("street_building_colliders")
	if center_avenue_buildings.size() != 6 or center_avenue_building_colliders.size() != 6:
		_fail("A avenida central precisa de seis edifícios originais e seis colisores correspondentes.")
		return
	var street_asset_paths: Dictionary = {}
	var street_building_data: Dictionary = {}
	for street_building in center_avenue_buildings:
		var asset_path := str(street_building.get_meta("asset_path", ""))
		if asset_path.is_empty() or street_asset_paths.has(asset_path):
			_fail("Edifício da avenida sem identidade de asset ou com asset duplicado: " + street_building.name)
			return
		if street_building.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Edifício original sem malha importada: " + asset_path)
			return
		if not street_building.has_meta("collision_size"):
			_fail("Edifício original sem registro do volume físico: " + asset_path)
			return
		street_asset_paths[asset_path] = true
		street_building_data[asset_path] = {
			"origin": street_building.position,
			"collision_size": street_building.get_meta("collision_size")
		}
	for required_asset in [
		"res://art/environment/street/centro_commercial.glb",
		"res://art/environment/street/centro_civic_hub.glb",
		"res://art/environment/street/centro_residential_gallery.glb",
		"res://art/environment/street/centro_gallery_annex.glb"
	]:
		if not street_asset_paths.has(required_asset):
			_fail("Edifício original obrigatório ausente na avenida central: " + required_asset)
			return
	# Envelopes físicos dos seis edifícios não podem invadir o lote vizinho.
	var checked_assets: Array[String] = []
	for asset_path in street_building_data:
		var current_origin: Vector3 = street_building_data[asset_path]["origin"]
		var current_size: Vector3 = street_building_data[asset_path]["collision_size"]
		for previous_path in checked_assets:
			var previous_origin: Vector3 = street_building_data[previous_path]["origin"]
			var previous_size: Vector3 = street_building_data[previous_path]["collision_size"]
			var overlap_x := (current_size.x + previous_size.x) * 0.5 - absf(current_origin.x - previous_origin.x)
			var overlap_z := (current_size.z + previous_size.z) * 0.5 - absf(current_origin.z - previous_origin.z)
			if overlap_x > 0.05 and overlap_z > 0.05:
				_fail("Volumes de edifícios invadem o mesmo espaço: " + previous_path + " / " + asset_path)
				return
		checked_assets.append(asset_path)
	var annex_path := "res://art/environment/street/centro_gallery_annex.glb"
	var annex_data: Dictionary = street_building_data.get(annex_path, {})
	if annex_data.is_empty():
		_fail("Anexo comercial da Galeria Centro não foi instanciado.")
		return
	var annex_origin: Vector3 = annex_data["origin"]
	if not annex_origin.is_equal_approx(Vector3(-0.75, 0.0, 14.0)):
		_fail("Anexo da Galeria Centro saiu do vão previsto entre o ateliê e a galeria.")
		return
	var annex_collision_size: Vector3 = annex_data["collision_size"]
	if not annex_collision_size.is_equal_approx(Vector3(4.5, 9.2, 6.4)):
		_fail("Envelope físico do anexo da Galeria Centro não corresponde ao módulo original.")
		return
	print("WORLD_TEST_STAGE: six original Centro buildings have non-overlapping matching collision envelopes")
	var street_collision_assets: Dictionary = {}
	for street_collider in center_avenue_building_colliders:
		var collider_asset := str(street_collider.get_meta("asset_path", ""))
		if not street_asset_paths.has(collider_asset) or street_collision_assets.has(collider_asset):
			_fail("Colisão de edifício ausente, duplicada ou sem asset correspondente: " + collider_asset)
			return
		var street_shape := street_collider.get_child(0) as CollisionShape3D if street_collider.get_child_count() > 0 else null
		if street_shape == null or not street_shape.shape is BoxShape3D:
			_fail("Edifício da avenida sem colisão física retangular: " + collider_asset)
			return
		var expected_size: Vector3 = street_building_data[collider_asset]["collision_size"]
		if not (street_shape.shape as BoxShape3D).size.is_equal_approx(expected_size):
			_fail("Volume físico não corresponde ao envelope original do edifício: " + collider_asset)
			return
		var expected_body_position: Vector3 = street_building_data[collider_asset]["origin"] + Vector3(0.0, expected_size.y * 0.5, 0.0)
		if not street_collider.position.is_equal_approx(expected_body_position):
			_fail("Posição do colisor alterou a implantação original do edifício: " + collider_asset)
			return
		street_collision_assets[collider_asset] = true
	if street_collision_assets.size() != street_asset_paths.size():
		_fail("A correspondência entre seis fachadas e seis volumes de colisão está incompleta.")
		return
	print("WORLD_TEST_STAGE: six original Centro street buildings and matching collision bodies validated")
	var street_lamps := get_tree().get_nodes_in_group("street_lamps")
	if street_lamps.size() != 4:
		_fail("A avenida precisa instanciar os quatro postes modulares originais.")
		return
	for street_lamp in street_lamps:
		if street_lamp.get_node_or_null("StreetLampAsset") == null or not street_lamp.get_node_or_null("StreetLampLED") is OmniLight3D:
			_fail("Poste urbano sem o módulo GLB original ou iluminação LED.")
			return
	# Cada território deve apresentar marcações de entrada no piso, sem colisores.
	# Cada uma das quatro zonas recebe quatro módulos de quadra com fachadas,
	# letreiros, cobertura técnica e colisão física independente.
	var zone_block_buildings := get_tree().get_nodes_in_group("zone_block_buildings")
	var zone_block_colliders := get_tree().get_nodes_in_group("zone_block_building_colliders")
	if zone_block_buildings.size() != 16 or zone_block_colliders.size() != 16:
		_fail("As quatro zonas precisam de quatro edifícios de quadra, cada um com colisão própria.")
		return
	# Cada território recebe um banco e uma lixeira com colisores próprios.
	var zone_furniture := get_tree().get_nodes_in_group("zone_public_furniture")
	var zone_furniture_colliders := get_tree().get_nodes_in_group("zone_public_furniture_colliders")
	if zone_furniture.size() != 8 or zone_furniture_colliders.size() != 8:
		_fail("As quatro zonas precisam de um banco e uma lixeira, ambos com colisão própria.")
		return
	var furniture_counts: Dictionary = {}
	for furniture in zone_furniture:
		var furniture_zone := str(furniture.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(furniture_zone):
			_fail("Mobiliário público associado a território desconhecido: " + furniture_zone)
			return
		if furniture.get_child_count() == 0 or not ["ZoneBench_", "ZoneBin_"].any(func(prefix): return furniture.name.begins_with(prefix)):
			_fail("Mobiliário territorial sem malha ou identificação esperada: " + furniture.name)
			return
		furniture_counts[furniture_zone] = int(furniture_counts.get(furniture_zone, 0)) + 1
	for furniture_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(furniture_counts.get(furniture_zone, 0)) != 2:
			_fail("Cada zona precisa de exatamente dois elementos de mobiliário público: " + furniture_zone)
			return

	# Um terminal informativo por zona garante acesso visual aos serviços locais.
	var zone_terminals := get_tree().get_nodes_in_group("zone_public_information_terminals")
	var zone_terminal_colliders := get_tree().get_nodes_in_group("zone_public_information_terminal_colliders")
	if zone_terminals.size() != 4 or zone_terminal_colliders.size() != 4:
		_fail("Cada zona precisa de um terminal público com colisão própria.")
		return
	var terminal_zones: Dictionary = {}
	for terminal in zone_terminals:
		var terminal_zone := str(terminal.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(terminal_zone) or terminal_zones.has(terminal_zone):
			_fail("Terminal público associado a zona inválida ou duplicada: " + terminal_zone)
			return
		var terminal_label := terminal.get_node_or_null("ZoneTerminalLabel") as Label3D
		if terminal_label == null or terminal.get_node_or_null("ZoneTerminalStatusLight") == null:
			_fail("Terminal público sem identificação visual ou indicador de estado: " + terminal.name)
			return
		if terminal_label.text.is_empty() or terminal.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Terminal público sem texto de zona ou malha importada: " + terminal.name)
			return
		terminal_zones[terminal_zone] = true
	var collider_zones: Dictionary = {}
	for terminal_collider in zone_terminal_colliders:
		var collider_zone := str(terminal_collider.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(collider_zone) or collider_zones.has(collider_zone):
			_fail("Colisão de terminal associada a zona inválida ou duplicada: " + collider_zone)
			return
		var collision_shape := terminal_collider.get_node_or_null("TerminalCollisionShape") as CollisionShape3D
		if collision_shape == null or collision_shape.shape == null or not collision_shape.shape is BoxShape3D:
			_fail("Terminal público sem forma de colisão válida: " + terminal_collider.name)
			return
		if not (collision_shape.shape as BoxShape3D).size.is_equal_approx(Vector3(0.72, 1.64, 0.68)):
			_fail("Volume físico do terminal público diverge do modelo: " + terminal_collider.name)
			return
		collider_zones[collider_zone] = true
	for collider_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if not collider_zones.has(collider_zone):
			_fail("Colisão de terminal ausente na zona: " + collider_zone)
			return
	for terminal_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if not terminal_zones.has(terminal_zone):
			_fail("Terminal público ausente na zona: " + terminal_zone)
			return
	# Cada território deve receber dois postes originais com luz e colisão física.
	var zone_street_lamps := get_tree().get_nodes_in_group("zone_street_lamps")
	var street_lamp_colliders := get_tree().get_nodes_in_group("zone_street_lamp_colliders")
	if zone_street_lamps.size() != 8 or street_lamp_colliders.size() != 8:
		_fail("As quatro zonas precisam de dois postes urbanos iluminados e colisores próprios.")
		return
	var lamp_counts: Dictionary = {}
	var lamp_ids: Dictionary = {}
	for street_lamp in zone_street_lamps:
		var lamp_zone := str(street_lamp.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(lamp_zone):
			_fail("Poste urbano associado a território desconhecido: " + lamp_zone)
			return
		if street_lamp.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Poste urbano sem malha visual importada: " + street_lamp.name)
			return
		var lamp_light := street_lamp.get_node_or_null("StreetLampLight") as OmniLight3D
		var lamp_body := street_lamp.get_node_or_null("StreetLampCollision") as StaticBody3D
		var lamp_shape := street_lamp.get_node_or_null("StreetLampCollision/LampCollisionShape") as CollisionShape3D
		if lamp_light == null or lamp_light.light_energy <= 0.0 or lamp_light.omni_range < 5.0:
			_fail("Poste urbano sem iluminação funcional: " + street_lamp.name)
			return
		if lamp_body == null or lamp_shape == null or not lamp_shape.shape is BoxShape3D:
			_fail("Poste urbano sem colisão física válida: " + street_lamp.name)
			return
		lamp_ids[street_lamp.name] = true
		lamp_counts[lamp_zone] = int(lamp_counts.get(lamp_zone, 0)) + 1
	for lamp_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(lamp_counts.get(lamp_zone, 0)) != 2:
			_fail("Cada zona precisa de exatamente dois postes urbanos: " + lamp_zone)
			return
	var collider_counts: Dictionary = {}
	for lamp_collider in street_lamp_colliders:
		var collider_zone := str(lamp_collider.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(collider_zone):
			_fail("Colisor de poste associado a território desconhecido: " + collider_zone)
			return
		collider_counts[collider_zone] = int(collider_counts.get(collider_zone, 0)) + 1
	for collider_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(collider_counts.get(collider_zone, 0)) != 2:
			_fail("Cada zona precisa de dois colisores de poste: " + collider_zone)
			return
	var block_counts: Dictionary = {}
	for block_building in zone_block_buildings:
		var block_zone := str(block_building.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(block_zone):
			_fail("Edifício de quadra associado a território desconhecido: " + block_zone)
			return
		if block_building.get_node_or_null("BlockEntranceFrame") == null or block_building.get_node_or_null("BlockFacadeSign") == null or block_building.get_node_or_null(block_building.name + "_Collision") == null:
			_fail("Módulo de quadra sem entrada, identificação ou colisão: " + block_building.name)
			return
		if block_building.get_node_or_null("BlockEntranceCanopy") == null or block_building.get_node_or_null("BlockACUnit_01") == null or block_building.get_node_or_null("BlockACUnit_02") == null:
			_fail("Módulo de quadra sem marquise ou unidades de climatização: " + block_building.name)
			return
		if block_building.find_children("*", "MeshInstance3D", true, false).size() < 9:
			_fail("Fachada de quadra sem densidade mínima de detalhes: " + block_building.name)
			return
		block_counts[block_zone] = int(block_counts.get(block_zone, 0)) + 1
	for expected_block_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(block_counts.get(expected_block_zone, 0)) != 4:
			_fail("Cada zona precisa de quatro módulos arquitetônicos distintos: " + expected_block_zone)
			return
	# Duas fachadas comerciais por território devem apresentar toldo, vitrine,
	# letreiro próprio e luz de identificação, sem depender de interação fictícia.
	var zone_shopfronts := get_tree().get_nodes_in_group("zone_shopfronts")
	if zone_shopfronts.size() != 8:
		_fail("As quatro zonas precisam de duas fachadas comerciais identificadas cada.")
		return
	var shopfront_counts: Dictionary = {}
	for shopfront in zone_shopfronts:
		var shopfront_zone := str(shopfront.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(shopfront_zone):
			_fail("Fachada comercial associada a território desconhecido: " + shopfront_zone)
			return
		var shop_sign := shopfront.get_node_or_null("ShopfrontSign") as Label3D
		var shop_light := shopfront.get_node_or_null("ShopfrontSignLight") as OmniLight3D
		if shopfront.get_node_or_null("ShopfrontCanopy") == null or shopfront.get_node_or_null("ShopfrontCanopyEdge") == null or shopfront.get_node_or_null("ShopfrontDisplayGlass") == null or shopfront.get_node_or_null("ShopfrontSignPanel") == null:
			_fail("Fachada comercial sem toldo, vitrine ou painel de identificação: " + shopfront.name)
			return
		if shop_sign == null or shop_sign.text.is_empty() or shop_light == null or shop_light.light_energy <= 0.0:
			_fail("Fachada comercial sem letreiro legível ou iluminação: " + shopfront.name)
			return
		if shopfront.get_node_or_null("ShopfrontDisplayShelf") == null:
			_fail("Vitrine comercial sem prateleira de exposição: " + shopfront.name)
			return
		for product_index in range(3):
			var display_product := shopfront.get_node_or_null("ShopfrontDisplayProduct_%02d" % (product_index + 1))
			if display_product == null or not display_product is MeshInstance3D:
				_fail("Produto cenográfico ausente na vitrine comercial: " + shopfront.name)
				return
		shopfront_counts[shopfront_zone] = int(shopfront_counts.get(shopfront_zone, 0)) + 1
	for expected_shopfront_zone in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(shopfront_counts.get(expected_shopfront_zone, 0)) != 2:
			_fail("Cada zona precisa de exatamente duas fachadas comerciais: " + expected_shopfront_zone)
			return
	var entry_markings := get_tree().get_nodes_in_group("zone_entry_markings")
	var entry_marking_zones: Dictionary = {}
	if entry_markings.size() != 4:
		_fail("Cada zona precisa de um conjunto de marcações luminosas de entrada.")
		return
	for markings in entry_markings:
		var zone_id := str(markings.get_meta("zone_id", ""))
		if not ["zone_a", "zone_b", "zone_c", "zone_d"].has(zone_id) or entry_marking_zones.has(zone_id):
			_fail("Marcações de entrada associadas a zona inválida ou duplicada: " + zone_id)
			return
		if markings.get_child_count() != 7 or markings.get_node_or_null("EntryMarkingBase") == null or markings.get_node_or_null("EntryGuidanceEdgeLeft") == null or markings.get_node_or_null("EntryGuidanceEdgeRight") == null:
			_fail("Conjunto de marcações de entrada incompleto: " + zone_id)
			return
		if not markings.get_node_or_null("EntryMarkingBase") is MeshInstance3D:
			_fail("Base das marcações de entrada não é uma malha visual: " + zone_id)
			return
		for stripe_index in range(4):
			if markings.get_node_or_null("EntryGuidanceStripe_%02d" % (stripe_index + 1)) == null:
				_fail("Faixa direcional ausente nas marcações de entrada: " + zone_id)
				return
		entry_marking_zones[zone_id] = true
	if get_tree().get_nodes_in_group("zone_entry_markings").size() != get_tree().get_nodes_in_group("zone_entry_markings").filter(func(node): return node.get_child_count() == 7).size():
		_fail("As marcações de entrada possuem estruturas inesperadas.")
		return
	# O acesso da residência da Lagoa da Porta recebe quatro balizadores
	# luminosos baixos, sem colisores, para guiar a chegada à entrada.
	var home_path_lighting := get_tree().get_nodes_in_group("home_path_lighting")
	var home_path_fixtures := get_tree().get_nodes_in_group("home_path_light_fixtures")
	if home_path_lighting.size() != 1 or home_path_fixtures.size() != 4:
		_fail("A entrada da Lagoa da Porta precisa de quatro balizadores luminosos.")
		return
	for fixture in home_path_fixtures:
		if fixture.get_node_or_null("EmissiveCap") == null or not fixture.get_node_or_null("PathOmniLight") is OmniLight3D:
			_fail("Balizador residencial sem acabamento emissivo ou luz de proximidade.")
			return
		if fixture.get_child_count() != 4:
			_fail("Balizador residencial possui componentes inesperados.")
			return
	# A cena Android precisa expor controles táteis reais ligados às Input Actions.
	mobile_controls = world.get_node_or_null("MobileControls")
	var modxambex_menu := world.get_node_or_null("ModXambexMenu")
	if mobile_controls == null or modxambex_menu == null:
		_fail("Controles móveis ou menu ModXambex não foram instanciados.")
		return
	joystick = mobile_controls.find_child("MovementJoystick", true, false)
	var interact_touch := mobile_controls.find_child("InteractButton", true, false) as Button
	var attack_touch := mobile_controls.find_child("AttackButton", true, false) as Button
	if joystick == null or joystick.size.x < 150.0 or joystick.size.y < 150.0 or interact_touch == null or attack_touch == null:
		_fail("Analógico virtual 360 graus ou botões de ação ausentes.")
		return
	# Exercita o analógico em diagonal e confirma que os dois eixos recebem intensidade.
	joystick.active = true
	joystick._update_vector(joystick.size * 0.5 + Vector2(-40.0, -40.0))
	if not Input.is_action_pressed("move_left") or not Input.is_action_pressed("move_up"):
		_fail("Analógico virtual não ativa movimento diagonal nos dois eixos.")
		return
	joystick.active = false
	joystick._update_vector(joystick.size * 0.5)
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_up"):
		_fail("Analógico virtual não libera os eixos ao retornar ao centro.")
		return
	# Confere os quatro quadrantes/cardinais e o limite circular do analógico.	
	var joystick_center: Vector2 = joystick.size * 0.5
	var joystick_radius: float = minf(joystick.size.x, joystick.size.y) * 0.5 - 10.0
	var cardinal_checks := [
		{"offset": Vector2(-1.0, 0.0), "negative": "move_left", "positive": "move_right"},
		{"offset": Vector2(1.0, 0.0), "negative": "move_right", "positive": "move_left"},
		{"offset": Vector2(0.0, -1.0), "negative": "move_up", "positive": "move_down"},
		{"offset": Vector2(0.0, 1.0), "negative": "move_down", "positive": "move_up"}
	]
	for check in cardinal_checks:
		joystick.active = true
		joystick._update_vector(joystick_center + check["offset"] * joystick_radius)
		if not Input.is_action_pressed(str(check["negative"])) or Input.is_action_pressed(str(check["positive"])):
			_fail("Analógico virtual falhou em uma direção cardinal: " + str(check["negative"]))
			return
	joystick._update_vector(joystick_center + Vector2(-joystick_radius * 3.0, -joystick_radius * 3.0))
	var radial_vector: Vector2 = joystick.get("vector")
	if radial_vector.length() > 1.001:
		_fail("Analógico virtual ultrapassou o limite radial ao arrastar além da borda.")
		return
	joystick.active = false
	joystick._update_vector(joystick_center)
	# Um segundo dedo não pode assumir nem liberar o analógico que pertence ao primeiro.
	var first_touch := InputEventScreenTouch.new()
	first_touch.index = 4
	first_touch.position = joystick_center + Vector2(-30.0, 0.0)
	first_touch.pressed = true
	joystick._gui_input(first_touch)
	if not Input.is_action_pressed("move_left") or joystick.get("touch_index") != 4:
		_fail("Analógico não capturou o primeiro dedo que iniciou o toque.")
		return
	var second_touch := InputEventScreenTouch.new()
	second_touch.index = 5
	second_touch.position = joystick_center + Vector2(30.0, 0.0)
	second_touch.pressed = true
	joystick._gui_input(second_touch)
	second_touch.pressed = false
	joystick._gui_input(second_touch)
	if not Input.is_action_pressed("move_left") or joystick.get("touch_index") != 4:
		_fail("Toque secundário alterou ou liberou indevidamente o analógico principal.")
		return
	first_touch.pressed = false
	joystick._gui_input(first_touch)
	if Input.is_action_pressed("move_left") or int(joystick.get("touch_index")) != -1:
		_fail("Liberação do dedo principal não encerrou o movimento do analógico.")
		return
	# Perder foco/pausar o aplicativo não pode deixar movimento ou ações presos.
	first_touch.position = joystick_center + Vector2(40.0, -40.0)
	first_touch.pressed = true
	joystick._gui_input(first_touch)
	interact_touch.button_down.emit()
	attack_touch.button_down.emit()
	if not Input.is_action_pressed("move_right") or not Input.is_action_pressed("move_up") or not Input.is_action_pressed("interact") or not Input.is_action_pressed("attack"):
		_fail("Não foi possível preparar os controles ativos para o teste de perda de foco.")
		return
	mobile_controls.call("_notification", NOTIFICATION_APPLICATION_FOCUS_OUT)
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right") or Input.is_action_pressed("move_up") or Input.is_action_pressed("move_down") or Input.is_action_pressed("interact") or Input.is_action_pressed("attack") or int(joystick.get("touch_index")) != -1 or bool(joystick.get("active")) or not Vector2(joystick.get("vector")).is_zero_approx():
		_fail("Perda de foco não liberou todos os controles táteis, eixos e vetor do analógico.")
		return
	# Pausar o aplicativo também precisa cancelar os quatro eixos e os dois botões.
	joystick.active = true
	joystick._update_vector(joystick.size * 0.5 + Vector2(-40.0, 40.0))
	interact_touch.button_down.emit()
	attack_touch.button_down.emit()
	if not Input.is_action_pressed("move_left") or not Input.is_action_pressed("move_down") or not Input.is_action_pressed("interact") or not Input.is_action_pressed("attack"):
		_fail("Não foi possível preparar os controles ativos para o teste de pausa do aplicativo.")
		return
	mobile_controls.call("_notification", NOTIFICATION_APPLICATION_PAUSED)
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right") or Input.is_action_pressed("move_up") or Input.is_action_pressed("move_down") or Input.is_action_pressed("interact") or Input.is_action_pressed("attack") or int(joystick.get("touch_index")) != -1 or bool(joystick.get("active")) or not Vector2(joystick.get("vector")).is_zero_approx():
		_fail("Pausa do aplicativo não liberou todos os eixos, botões e o vetor do analógico.")
		return
	# Os botões táteis devem manter a Input Action pressionada somente durante o toque.
	interact_touch.button_down.emit()
	if not Input.is_action_pressed("interact"):
		_fail("Botão tátil de interação não aciona a Input Action interact.")
		return
	interact_touch.button_up.emit()
	if Input.is_action_pressed("interact"):
		_fail("Botão tátil de interação não libera a Input Action interact.")
		return
	attack_touch.button_down.emit()
	if not Input.is_action_pressed("attack"):
		_fail("Botão tátil de ataque não aciona a Input Action attack.")
		return
	attack_touch.button_up.emit()
	if Input.is_action_pressed("attack"):
		_fail("Botão tátil de ataque não libera a Input Action attack.")
		return
	# Deixa o ciclo de entrada terminar antes de testar o disparo físico; os
	# sinais sintéticos de button_down/button_up acima não devem contaminar
	# Input.is_action_just_pressed no teste de combate.
	await get_tree().process_frame
	var mod_toggle := modxambex_menu.find_child("ModXambexToggle", true, false) as Button
	var mod_panel := modxambex_menu.find_child("ModXambexPanel", true, false) as PanelContainer
	if mod_toggle == null or mod_panel == null or mod_panel.visible:
		_fail("Menu flutuante ModXambex não iniciou fechado e acessível.")
		return
	mod_toggle.pressed.emit()
	if not mod_panel.visible:
		_fail("Botão flutuante ModXambex não abre o painel.")
		return
	mod_toggle.pressed.emit()
	if mod_panel.visible:
		_fail("Botão flutuante ModXambex não fecha o painel.")
		return
	mod_toggle.pressed.emit()
	var audio_sliders := modxambex_menu.find_children("Audio*Volume", "HSlider", true, false)
	if audio_sliders.size() != 4:
		_fail("O menu ModXambex precisa expor os quatro controles independentes de áudio.")
		return
	for bus_slider in audio_sliders:
		if bus_slider.min_value != 0.0 or bus_slider.max_value != 1.0 or bus_slider.step != 0.01:
			_fail("Controle de volume com faixa ou precisão incorreta: " + bus_slider.name)
			return
	var music_slider := modxambex_menu.find_child("AudioMusicVolume", true, false) as HSlider
	music_slider.value = 0.37
	if not is_equal_approx(AudioManager.get_volume("Music"), 0.37):
		_fail("O controle de música não atualiza o volume persistente.")
		return
	var music_value_label := modxambex_menu.find_child("AudioMusicValue", true, false) as Label
	if music_value_label == null or music_value_label.text != "37%":
		_fail("O indicador percentual do volume não acompanha o slider em tempo real.")
		return
	music_slider.value = 0.72
	if music_value_label.text != "72%":
		_fail("O indicador percentual não atualiza ao restaurar o volume.")
		return
	var mute_toggle := modxambex_menu.find_child("AudioMuteToggle", true, false) as Button
	if mute_toggle == null:
		_fail("Botão de mute do áudio não foi encontrado.")
		return
	mute_toggle.pressed.emit()
	if not AudioManager.is_muted():
		_fail("O controle de mute não silenciou o áudio.")
		return
	mute_toggle.pressed.emit()
	if AudioManager.is_muted():
		_fail("O controle de mute não restaurou o áudio.")
		return
	if modxambex_menu.find_child("AudioMasterVolume", true, false) == null or modxambex_menu.find_child("AudioMusicVolume", true, false) == null or modxambex_menu.find_child("AudioSFXVolume", true, false) == null or modxambex_menu.find_child("AudioUIVolume", true, false) == null:
		_fail("Controles de volume de áudio incompletos.")
		return
	print("WORLD_TEST_STAGE: Android touch controls and ModXambex menu validated")
	# O mundo precisa ser uma única superfície contínua com Centro e quatro zonas cardeais.
	var regions := get_tree().get_nodes_in_group("world_regions")
	var faction_zones := get_tree().get_nodes_in_group("world_faction_zones")
	var roads := get_tree().get_nodes_in_group("world_roads")
	if regions.size() != 5 or faction_zones.size() != 4 or roads.size() != 2:
		_fail("O mapa contínuo precisa ter Centro, quatro zonas e duas avenidas conectadas.")
		return
	var civic_plazas := get_tree().get_nodes_in_group("civic_plazas")
	if civic_plazas.size() != 1 or civic_plazas[0].get_node_or_null("CivicServiceKiosk/CivicServiceDisplay") == null or civic_plazas[0].get_node_or_null("CivicPlazaLight") == null or civic_plazas[0].find_children("CivicPlazaBench_*", "Node3D", true, false).size() != 2:
		_fail("A praça cívica central precisa de quiosque, iluminação e dois bancos.")
		return
	var civic_planters := get_tree().get_nodes_in_group("civic_plaza_planter_instances")
	var civic_shrubs := get_tree().get_nodes_in_group("civic_plaza_shrubs")
	if get_tree().get_nodes_in_group("civic_plaza_planters").size() != 1 or civic_planters.size() != 2 or civic_shrubs.size() != 6:
		_fail("A praça cívica precisa de dois canteiros vegetados com seis arbustos decorativos.")
		return
	for planter in civic_planters:
		if planter.find_children("PlanterShrub_*", "MeshInstance3D", true, false).size() != 3:
			_fail("Canteiro cívico sem o conjunto completo de vegetação.")
			return
	var civic_solar_arrays := get_tree().get_nodes_in_group("civic_solar_arrays")
	var civic_solar_panels := get_tree().get_nodes_in_group("civic_solar_panels")
	if civic_solar_arrays.size() != 1 or civic_solar_panels.size() != 6:
		_fail("A cobertura da praça precisa de uma matriz fotovoltaica com seis módulos.")
		return
	for solar_panel in civic_solar_panels:
		if solar_panel.get_node_or_null("SolarPanelSurface") == null:
			_fail("Módulo fotovoltaico sem superfície de células solares: " + solar_panel.name)
			return
	var textile_artworks := get_tree().get_nodes_in_group("center_civic_textile_art")
	var textile_art_colliders := get_tree().get_nodes_in_group("center_civic_textile_art_colliders")
	if textile_artworks.size() != 1 or textile_art_colliders.size() != 1:
		_fail("O Centro precisa de uma instalação pública têxtil com colisão de base.")
		return
	var textile_artwork := textile_artworks[0]
	if textile_artwork.get_node_or_null("CivicTextileArtworkLabel") == null or textile_artwork.get_node_or_null("CivicTextileArtworkLight") == null or textile_artwork.find_children("TextileWarpThread_*", "MeshInstance3D", true, false).size() != 9 or textile_artwork.find_children("TextileWeftBand_*", "MeshInstance3D", true, false).size() != 5:
		_fail("A instalação têxtil precisa de letreiro, iluminação e trama visual completa.")
		return
	var civic_streetscapes := get_tree().get_nodes_in_group("center_civic_streetscape")
	var civic_streetscape_colliders := get_tree().get_nodes_in_group("center_civic_streetscape_colliders")
	if civic_streetscapes.size() != 1 or civic_streetscape_colliders.size() != 4:
		_fail("O Centro precisa de orientação, paraciclo, água e coleta seletiva com colisões.")
		return
	var civic_streetscape := civic_streetscapes[0]
	for feature_name in ["CivicWayfindingTotem", "CivicBikeRack", "CivicWaterStation", "CivicRecyclingStation"]:
		if civic_streetscape.get_node_or_null(feature_name) == null:
			_fail("Equipamento urbano do Centro ausente: " + feature_name)
			return
	if civic_streetscape.get_node_or_null("CivicWayfindingTotem/CivicWayfindingLabel") == null or civic_streetscape.get_node_or_null("CivicWaterStation/CivicWaterLabel") == null or civic_streetscape.get_node_or_null("CivicRecyclingStation/CivicRecyclingLabel") == null:
		_fail("Sinalização de orientação ou identificação do bebedouro está ausente.")
		return
	var shade_groves := get_tree().get_nodes_in_group("center_civic_shade_trees")
	var shade_trees := get_tree().get_nodes_in_group("center_shade_tree_instances")
	var shade_colliders := get_tree().get_nodes_in_group("center_shade_tree_colliders")
	if shade_groves.size() != 1 or shade_trees.size() != 2 or shade_colliders.size() != 2:
		_fail("A praça central precisa de duas árvores de sombra com canteiros e colisões.")
		return
	for tree in shade_trees:
		if tree.get_node_or_null("ShadeCanopy_Main") == null or tree.get_node_or_null(tree.name + "_Collision") == null:
			_fail("Árvore cívica sem copa visual ou colisão do canteiro: " + tree.name)
			return
	var textile_stalls := get_tree().get_nodes_in_group("textile_craft_stalls")
	var textile_colliders := get_tree().get_nodes_in_group("textile_stall_colliders")
	if textile_stalls.size() != 1 or textile_colliders.size() != 1:
		_fail("A feira têxtil do Centro precisa de uma banca e uma colisão física.")
		return
	var textile_stall := textile_stalls[0]
	if textile_stall.get_node_or_null("TextileCraftSign") == null or textile_stall.get_node_or_null("TextileCraftLight") == null or textile_stall.find_children("*", "MeshInstance3D", true, false).size() < 24:
		_fail("A banca têxtil precisa de letreiro, luz e exposição visual completa.")
		return
	var clinic_fronts := get_tree().get_nodes_in_group("center_clinic_fronts")
	var clinic_colliders := get_tree().get_nodes_in_group("center_clinic_colliders")
	if clinic_fronts.size() != 1 or clinic_colliders.size() != 1:
		_fail("A clínica do Dr. Ícaro precisa de fachada e colisão física próprias.")
		return
	var clinic_front := clinic_fronts[0]
	if clinic_front.get_node_or_null("ClinicFrontSign") == null or clinic_front.get_node_or_null("ClinicServiceLabel") == null or clinic_front.get_node_or_null("ClinicFrontLight") == null or clinic_front.find_children("*", "MeshInstance3D", true, false).size() < 20:
		_fail("A fachada da clínica precisa de identificação, serviços, iluminação e estrutura visual completa.")
		return
	var icaro_contact_found := false
	for contact in get_tree().get_nodes_in_group("street_contacts"):
		if str(contact.get("contact_id")) == "dr_icaro":
			icaro_contact_found = true
			if not contact.global_position.distance_to(clinic_front.global_position) < 5.0:
				_fail("Dr. Ícaro precisa permanecer próximo à fachada da clínica.")
				return
			for medical_detail in ["ClinicUniform", "ClinicMedicalBadge", "ClinicBadgeCrossHorizontal", "ClinicBadgeCrossVertical", "ClinicPatientTablet"]:
				if contact.get_node_or_null(medical_detail) == null:
					_fail("Dr. Ícaro precisa de identificação visual clínica própria: " + medical_detail)
					return
	if not icaro_contact_found:
		_fail("A clínica visual precisa manter o contato Dr. Ícaro associado.")
		return
	var expected_zones := {
		"zone_a": Vector3(0.0, 0.0, -50.0),
		"zone_b": Vector3(50.0, 0.0, 0.0),
		"zone_c": Vector3(0.0, 0.0, 50.0),
		"zone_d": Vector3(-50.0, 0.0, 0.0)
	}
	var landmarks := get_tree().get_nodes_in_group("zone_landmarks")
	var landmark_buildings := get_tree().get_nodes_in_group("zone_landmark_buildings")
	if landmarks.size() != 4 or landmark_buildings.size() != 8:
		_fail("Cada zona precisa de dois marcos arquitetônicos identificáveis.")
		return
	var landmark_zones: Dictionary = {}
	for landmark in landmarks:
		var landmark_zone := str(landmark.get_meta("zone_id", ""))
		if not expected_zones.has(landmark_zone) or landmark_zones.has(landmark_zone):
			_fail("Marco arquitetônico associado a zona inválida ou duplicada.")
			return
		landmark_zones[landmark_zone] = true
	# Os oito edifícios de referência precisam exibir módulos de fachada habitada.
	var facade_modules := get_tree().get_nodes_in_group("zone_facade_modules")
	var facade_windows := get_tree().get_nodes_in_group("zone_facade_windows")
	var facade_zones: Dictionary = {}
	if facade_modules.size() != 8 or facade_windows.size() != 32:
		_fail("Cada distrito precisa de dois módulos de fachada, com quatro janelas cada.")
		return
	for facade_module in facade_modules:
		var facade_zone := str(facade_module.get_meta("zone_id", ""))
		if not expected_zones.has(facade_zone):
			_fail("Módulo de fachada associado a distrito inválido: " + facade_zone)
			return
		facade_zones[facade_zone] = int(facade_zones.get(facade_zone, 0)) + 1
		# 12 malhas: quatro janelas, quatro peitoris, duas unidades e dois frisos.
		if facade_module.get_child_count() != 12:
			_fail("Módulo de fachada deve conter exatamente 12 componentes visuais: " + facade_zone)
			return
		for window_name in ["UpperWindow_1_1", "UpperWindow_1_2", "UpperWindow_2_1", "UpperWindow_2_2"]:
			var facade_window := facade_module.get_node_or_null(window_name)
			if facade_window == null or not facade_window is MeshInstance3D:
				_fail("Janela visual ausente no módulo de fachada: " + facade_zone)
				return
		for sill_name in ["WindowSill_1_1", "WindowSill_1_2", "WindowSill_2_1", "WindowSill_2_2"]:
			var facade_sill := facade_module.get_node_or_null(sill_name)
			if facade_sill == null or not facade_sill is MeshInstance3D:
				_fail("Peitoril visual ausente no módulo de fachada: " + facade_zone)
				return
		for unit_name in ["RoofClimateUnit_01", "RoofClimateUnit_02"]:
			var climate_unit := facade_module.get_node_or_null(unit_name)
			if climate_unit == null or not climate_unit is MeshInstance3D:
				_fail("Unidade técnica de cobertura ausente: " + facade_zone)
				return
		for trim_name in ["RoofClimateTrim_01", "RoofClimateTrim_02"]:
			var climate_trim := facade_module.get_node_or_null(trim_name)
			if climate_trim == null or not climate_trim is MeshInstance3D:
				_fail("Friso luminoso de cobertura ausente: " + facade_zone)
				return
	for facade_zone in expected_zones:
		if int(facade_zones.get(facade_zone, 0)) != 2:
			_fail("Distrito sem os dois módulos de fachada esperados: " + facade_zone)
			return
	var streetscapes := get_tree().get_nodes_in_group("zone_streetscape_details")
	var streetscape_zones: Dictionary = {}
	if streetscapes.size() != 4:
		_fail("Cada zona precisa de um conjunto próprio de mobiliário territorial.")
		return
	for streetscape in streetscapes:
		var streetscape_zone := str(streetscape.get_meta("zone_id", ""))
		if not expected_zones.has(streetscape_zone) or streetscape_zones.has(streetscape_zone) or streetscape.get_child_count() != 4:
			_fail("Mobiliário territorial ausente, duplicado ou incompleto: " + streetscape_zone)
			return
		for fixture_index in range(4):
			var fixture := streetscape.get_node_or_null("TerritorialFixture_%02d" % (fixture_index + 1)) as Node3D
			if fixture == null or fixture.get_child_count() < 8:
				_fail("Marco de rua sem componentes de identidade completos: " + streetscape_zone)
				return
			var plaque := fixture.get_node_or_null("FixtureFactionPlaque") as MeshInstance3D
			var plaque_text := fixture.get_node_or_null("FixtureFactionCode") as Label3D
			if plaque == null or plaque_text == null or plaque_text.text.is_empty():
				_fail("Placa de facção ausente em marco de rua: " + streetscape_zone)
				return
			var service_panel := fixture.get_node_or_null("FixtureServicePanel") as MeshInstance3D
			var service_status := fixture.get_node_or_null("FixtureServiceStatus") as MeshInstance3D
			if service_panel == null or service_status == null:
				_fail("Painel técnico ou indicador de manutenção ausente: " + streetscape_zone)
				return
			for vent_index in range(3):
				var vent := fixture.get_node_or_null("FixtureServiceVent_%02d" % (vent_index + 1)) as MeshInstance3D
				if vent == null:
					_fail("Abertura de ventilação ausente no painel técnico: " + streetscape_zone)
					return
		streetscape_zones[streetscape_zone] = true
	# Duas grelhas pluviais por zona completam a infraestrutura dos passeios.
	var drain_sets := get_tree().get_nodes_in_group("zone_storm_drain_sets")
	var storm_drains := get_tree().get_nodes_in_group("zone_storm_drains")
	var drain_zone_counts: Dictionary = {}
	if drain_sets.size() != 4 or storm_drains.size() != 8:
		_fail("Cada zona precisa de um conjunto com duas grelhas pluviais.")
		return
	for drain_set in drain_sets:
		var drain_zone := str(drain_set.get_meta("zone_id", ""))
		if not expected_zones.has(drain_zone) or drain_zone_counts.has(drain_zone) or drain_set.get_child_count() != 2:
			_fail("Conjunto de drenagem ausente, duplicado ou incompleto: " + drain_zone)
			return
		for drain_index in range(2):
			var drain := drain_set.get_node_or_null("StormDrain_%02d" % (drain_index + 1)) as Node3D
			if drain == null or drain.get_meta("zone_id", "") != drain_zone:
				_fail("Grelha pluvial sem identificação territorial: " + drain_zone)
				return
			if drain.get_node_or_null("DrainFrame") == null or drain.get_node_or_null("DrainChannel") == null or drain.get_node_or_null("DrainZoneMarker") == null:
				_fail("Grelha pluvial sem moldura, canal ou marcador: " + drain_zone)
				return
			for bar_index in range(7):
				if drain.get_node_or_null("DrainGrateBar_%02d" % (bar_index + 1)) == null:
					_fail("Barra de grelha pluvial ausente: " + drain_zone)
					return
		drain_zone_counts[drain_zone] = true
	for drain_zone in expected_zones:
		if not drain_zone_counts.has(drain_zone):
			_fail("Zona sem conjunto de drenagem pluvial: " + drain_zone)
			return
	# Cada distrito apresenta duas bandeiras com sigla e nome da facção.
	var faction_banners := get_tree().get_nodes_in_group("zone_faction_banners")
	var banner_counts: Dictionary = {}
	if faction_banners.size() != 8:
		_fail("Cada uma das quatro zonas precisa de duas bandeiras de facção.")
		return
	for banner in faction_banners:
		var banner_zone := str(banner.get_meta("zone_id", ""))
		if not expected_zones.has(banner_zone):
			_fail("Bandeira associada a uma zona inválida: " + banner_zone)
			return
		if banner.get_node_or_null("BannerPole") == null or banner.get_node_or_null("BannerCloth") == null or banner.get_node_or_null("BannerTopTrim") == null or banner.get_node_or_null("BannerLowerTrim") == null:
			_fail("Bandeira territorial sem estrutura visual completa: " + banner.name)
			return
		var crest := banner.get_node_or_null("BannerFactionCrest") as Label3D
		var faction_label := banner.get_node_or_null("BannerFactionName") as Label3D
		if crest == null or faction_label == null or str(crest.text).is_empty() or str(faction_label.text).is_empty():
			_fail("Bandeira territorial sem sigla ou nome da facção: " + banner.name)
			return
		banner_counts[banner_zone] = int(banner_counts.get(banner_zone, 0)) + 1
	for banner_zone in expected_zones:
		if int(banner_counts.get(banner_zone, 0)) != 2:
			_fail("Distrito sem duas bandeiras de identidade: " + banner_zone)
			return

	# Cada facção também recebe uma instalação de silhueta exclusiva no miolo do distrito.
	var signatures := get_tree().get_nodes_in_group("zone_signature_installations")
	var signature_names := {
		"zone_a": "NorthDataRelay",
		"zone_b": "EastFoundryStack",
		"zone_c": "SouthNebulaPrism",
		"zone_d": "WestTideBeacon"
	}
	var signature_zones: Dictionary = {}
	if signatures.size() != 4:
		_fail("Cada distrito precisa de uma instalação visual exclusiva.")
		return
	for signature in signatures:
		var signature_zone := str(signature.get_meta("zone_id", ""))
		if not expected_zones.has(signature_zone) or signature_zones.has(signature_zone):
			_fail("Instalação de identidade associada a distrito inválido ou duplicado.")
			return
		if signature.name != str(signature_names[signature_zone]):
			_fail("Silhueta exclusiva incorreta para o distrito: " + signature_zone)
			return
		if signature.get_node_or_null("DistrictSignatureLabel") == null or signature.get_child_count() < 7:
			_fail("Instalação territorial sem letreiro ou componentes visuais suficientes: " + signature_zone)
			return
		signature_zones[signature_zone] = true
	var wayfinding_signs := get_tree().get_nodes_in_group("zone_wayfinding_details")
	var wayfinding_zones: Dictionary = {}
	if wayfinding_signs.size() != 4:
		_fail("Cada zona precisa de um marco de orientação visual.")
		return
	for wayfinding in wayfinding_signs:
		var wayfinding_zone := str(wayfinding.get_meta("zone_id", ""))
		if not expected_zones.has(wayfinding_zone) or wayfinding_zones.has(wayfinding_zone):
			_fail("Marco de orientação associado a zona inválida ou duplicada.")
			return
		if wayfinding.get_node_or_null("DistrictWayfindingLabel") == null or wayfinding.get_node_or_null("FactionWayfindingLabel") == null:
			_fail("Marco de orientação sem identificação de distrito e facção: " + wayfinding_zone)
			return
		wayfinding_zones[wayfinding_zone] = true
	var identity_totems := get_tree().get_nodes_in_group("zone_identity_totems")
	var totem_zones: Dictionary = {}
	var expected_crests := {"zone_a":"V","zone_b":"F","zone_c":"N","zone_d":"M"}
	if identity_totems.size() != 4:
		_fail("Cada zona precisa de um totem visual de identidade de facção.")
		return
	for totem in identity_totems:
		var totem_zone := str(totem.get_meta("zone_id", ""))
		if not expected_zones.has(totem_zone) or totem_zones.has(totem_zone):
			_fail("Totem de identidade associado a zona inválida ou duplicada: " + totem_zone)
			return
		var crest := totem.get_node_or_null("FactionCrest") as Label3D
		var faction_tag := totem.get_node_or_null("FactionTotemLabel") as Label3D
		if crest == null or faction_tag == null or crest.text != str(expected_crests.get(totem_zone, "")) or faction_tag.text != str(totem.get_meta("faction_name", "")):
			_fail("Totem sem emblema ou identificação correta da facção: " + totem_zone)
			return
		if totem.get_node_or_null("TotemSupport") == null or totem.get_child_count() != 6:
			_fail("Estrutura visual do totem incompleta: " + totem_zone)
			return
		totem_zones[totem_zone] = true
	if get_tree().get_nodes_in_group("continuous_world_ground").size() != 1 or get_tree().get_nodes_in_group("continuous_world_ground_collision").size() != 1:
		_fail("A cidade expandida precisa de piso contínuo e colisão física de 150 x 150.")
		return
	if world.get_node_or_null("Region_Centro") == null:
		_fail("O núcleo central comercial está ausente.")
		return
	for zone_node in faction_zones:
		var zone_id := str(zone_node.get_meta("zone_id", ""))
		if not expected_zones.has(zone_id) or not (zone_node as Node3D).position.is_equal_approx(expected_zones.get(zone_id, Vector3.ZERO)):
			_fail("Zona territorial fora da posição cardeal esperada: " + zone_id)
			return
	# Cada gangue do roster precisa de um representante jogável na zona correspondente.
	var gang_members := get_tree().get_nodes_in_group("faction_gang_members")
	if gang_members.size() != 8:
		_fail("O mapa precisa instanciar oito patrulhas, uma para cada gangue do roster.")
		return
	var gang_ids: Dictionary = {}
	var gang_counts_by_zone: Dictionary = {}
	var archetype_profiles: Dictionary = {}
	for gang_member in gang_members:
		var gang_id := str(gang_member.get("gang_id"))
		var zone_id := str(gang_member.get_meta("zone_id", ""))
		if gang_id.is_empty() or gang_ids.has(gang_id) or not expected_zones.has(zone_id):
			_fail("Patrulha de gangue com ID duplicado ou zona inválida.")
			return
		gang_ids[gang_id] = true
		gang_counts_by_zone[zone_id] = int(gang_counts_by_zone.get(zone_id, 0)) + 1
		if int(gang_member.get("max_health")) <= 0 or float(gang_member.get("move_speed")) <= 0.0:
			_fail("Arquétipo de combate de gangue sem atributos válidos: " + gang_id)
			return
		var archetype := str(gang_member.get("combat_archetype"))
		var profile: Dictionary = gang_member.call("_archetype_profile")
		for profile_key in ["speed", "detection", "range", "damage", "interval"]:
			if float(profile.get(profile_key, 0.0)) <= 0.0:
				_fail("Perfil tático sem multiplicador positivo: " + archetype + "/" + str(profile_key))
				return
		if archetype_profiles.has(archetype) and archetype_profiles[archetype] != profile:
			_fail("Arquétipo repetido recebeu perfis táticos inconsistentes: " + archetype)
			return
		archetype_profiles[archetype] = profile
		var patrol_origin: Vector3 = gang_member.get("patrol_origin")
		var patrol_destination: Vector3 = gang_member.get("patrol_destination")
		var patrol_radius := float(gang_member.get("patrol_radius"))
		var patrol_distance := Vector2(patrol_destination.x - patrol_origin.x, patrol_destination.z - patrol_origin.z).length()
		if patrol_radius <= 0.0 or patrol_distance <= 0.1 or patrol_distance > patrol_radius + 0.1:
			_fail("Patrulha sem rota local válida: " + gang_id)
			return
	for zone_id in expected_zones:
		if int(gang_counts_by_zone.get(zone_id, 0)) != 2:
			_fail("Cada zona precisa de duas patrulhas de gangue: " + zone_id)
			return
	if get_tree().get_nodes_in_group("world_bounds").size() != 4:
		_fail("Os limites externos da cidade precisam proteger o mapa sem bloquear as avenidas internas.")
		return
	var street_buildings := get_tree().get_nodes_in_group("street_buildings")
	if street_buildings.size() != 6:
		_fail("A rua precisa instanciar os seis módulos arquitetônicos originais.")
		return
	var total_surfaces := 0
	for building in street_buildings:
		if building.position.z > 0.0 and absf(absf(building.rotation.y) - PI) > 0.01:
			_fail("Fachada do lado sul não está orientada para a rua: " + building.name)
			return
		if building.position.z < 0.0 and absf(building.rotation.y) > 0.01:
			_fail("Fachada do lado norte não está orientada para a rua: " + building.name)
			return
		var building_meshes := building.find_children("*", "MeshInstance3D", true, false)
		for mesh_node in building_meshes:
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance.mesh == null:
				_fail("Edifício contém MeshInstance3D sem malha: " + building.name)
				return
			total_surfaces += mesh_instance.mesh.get_surface_count()
	if total_surfaces < 30:
		_fail("Os seis edifícios não carregaram as superfícies de materiais esperadas.")
		return
	var street_props := get_tree().get_nodes_in_group("street_props")
	if street_props.size() != 3:
		_fail("A rua precisa instanciar lixeira, banco e terminal público.")
		return
	for prop in street_props:
		if prop.find_children("*", "MeshInstance3D", true, false).is_empty():
			_fail("Mobiliário urbano sem malha visível: " + prop.name)
			return
	var prop_colliders := get_tree().get_nodes_in_group("street_prop_colliders")
	if prop_colliders.size() != 3:
		_fail("Os três objetos urbanos precisam de colisões físicas próprias.")
		return
	var planters := get_tree().get_nodes_in_group("street_planters")
	var planter_colliders := get_tree().get_nodes_in_group("street_planter_colliders")
	if planters.size() != 4 or planter_colliders.size() != 4:
		_fail("Os passeios precisam de quatro canteiros urbanos com colisões próprias.")
		return
	for planter in planters:
		var planter_meshes := planter.find_children("*", "MeshInstance3D", true, false)
		if planter_meshes.size() < 8 or planter.get_node_or_null("PlanterFrontMetalBand") == null:
			_fail("Canteiro urbano sem recipiente, faixa metálica ou vegetação suficiente: " + planter.name)
			return
	var transit_shelters := get_tree().get_nodes_in_group("street_transit_shelters")
	var transit_shelter_colliders := get_tree().get_nodes_in_group("street_transit_shelter_colliders")
	if transit_shelters.size() != 1 or transit_shelter_colliders.size() != 1:
		_fail("O ponto de ônibus precisa de uma estrutura e colisões próprias.")
		return
	var transit_shelter := transit_shelters[0]
	var shelter_meshes := transit_shelter.find_children("*", "MeshInstance3D", true, false)
	if shelter_meshes.size() < 20 or transit_shelter.get_node_or_null("TransitRoutePanel") == null or transit_shelter.get_node_or_null("TransitShelterLight") == null:
		_fail("O abrigo de transporte precisa de cobertura, assento, painel de rotas e iluminação.")
		return
	for detail_name in ["ShelterFrontCanopyTrim", "ShelterRearCanopyTrim", "ShelterCanopyCrossBrace", "ShelterLeftGlassFrame", "ShelterRightGlassFrame"]:
		if transit_shelter.get_node_or_null(detail_name) == null:
			_fail("Detalhe estrutural ausente no abrigo de transporte: " + detail_name)
			return
	var departure_boards := get_tree().get_nodes_in_group("transit_departure_boards")
	if departure_boards.size() != 1 or departure_boards[0].get_node_or_null("TransitDepartureDisplay") == null or departure_boards[0].get_node_or_null("TransitDepartureText") == null or transit_shelter.get_node_or_null("TransitShelterSolarStrip") == null:
		_fail("O abrigo precisa de painel de partidas legível e faixa fotovoltaica integrada à cobertura.")
		return
	if transit_shelter.find_children("TransitSolarTrace_*", "MeshInstance3D", true, false).size() != 4:
		_fail("A faixa fotovoltaica do abrigo está sem os quatro traços de células.")
		return
	var access_sign := transit_shelter.get_node_or_null("TransitAccessibilitySign")
	if access_sign == null or access_sign.get_node_or_null("TransitAccessibilityDisplay") == null or access_sign.get_node_or_null("TransitAccessibilityText") == null or str(access_sign.get_node("TransitAccessibilityText").text) != "ACESSO\\nLIVRE":
		_fail("O abrigo precisa sinalizar visualmente o acesso livre ao embarque.")
		return
	var departure_text := str(departure_boards[0].get_node("TransitDepartureText").text)
	if not departure_text.contains("LINHA 04") or not departure_text.contains("CENTRO") or not departure_text.contains("SERVIÇO LOCAL"):
		_fail("O painel de partidas precisa identificar a linha, o destino e o tipo de serviço.")
		return
	var shelter_collision_shapes := transit_shelter_colliders[0].find_children("*", "CollisionShape3D", true, false)
	if shelter_collision_shapes.size() != 4:
		_fail("Os quatro montantes do abrigo precisam de colisões individuais.")
		return
	var market_stalls := get_tree().get_nodes_in_group("street_market_stalls")
	var market_stall_colliders := get_tree().get_nodes_in_group("street_market_stall_colliders")
	if market_stalls.size() != 1 or market_stall_colliders.size() != 1:
		_fail("A banca de feira do Mercado Lagus precisa de uma estrutura e colisão próprias.")
		return
	var market_stall := market_stalls[0]
	if market_stall.find_children("*", "MeshInstance3D", true, false).size() < 20 or market_stall.get_node_or_null("MarketStallSign") == null or market_stall.get_node_or_null("MarketStallWarmLight") == null:
		_fail("A banca de feira precisa de cobertura, balcão, produtos, letreiro e iluminação.")
		return
	var tactile_pavings := get_tree().get_nodes_in_group("sidewalk_tactile_pavings")
	if tactile_pavings.size() != 4:
		_fail("As duas travessias precisam de quatro pisos táteis, um em cada acesso dos passeios.")
		return
	for tactile_panel in tactile_pavings:
		var tactile_meshes := tactile_panel.find_children("*", "MeshInstance3D", true, false)
		if tactile_meshes.size() != 16 or tactile_panel.get_node_or_null("TactilePavingSurface") == null:
			_fail("Piso tátil precisa de uma base e quinze relevos visuais: " + tactile_panel.name)
			return
	var crossings := get_tree().get_nodes_in_group("pedestrian_crossings")
	var crossing_stripes := get_tree().get_nodes_in_group("pedestrian_crossing_stripes")
	if crossings.size() != 2 or crossing_stripes.size() != 14:
		_fail("A avenida central precisa de duas faixas de pedestres com sete listras cada.")
		return
	var crossing_signals := get_tree().get_nodes_in_group("pedestrian_crossing_signals")
	if crossing_signals.size() != 4:
		_fail("As duas travessias precisam de quatro sinalizadores de pedestres.")
		return
	for signal_node in crossing_signals:
		var stop_lamp := signal_node.get_node_or_null("StopLamp") as MeshInstance3D
		var walk_lamp := signal_node.get_node_or_null("WalkLamp") as MeshInstance3D
		var phase_label := signal_node.get_node_or_null("PhaseLabel") as Label3D
		var signal_asset := signal_node.get_node_or_null("PedestrianSignalAsset") as Node3D
		if signal_asset == null:
			_fail("Sinalizador sem o módulo GLB original de três aspectos e botão tátil: " + signal_node.name)
			return
		var signal_meshes := signal_asset.find_children("*", "MeshInstance3D", true, false)
		var signal_surface_count := 0
		var signal_material_surface_count := 0
		for mesh_node in signal_meshes:
			var signal_mesh := mesh_node as MeshInstance3D
			if signal_mesh.mesh == null:
				_fail("Módulo GLB do sinalizador contém malha vazia: " + signal_node.name)
				return
			for surface_index in range(signal_mesh.mesh.get_surface_count()):
				signal_surface_count += 1
				if signal_mesh.mesh.surface_get_material(surface_index) != null:
					signal_material_surface_count += 1
		# O pipeline Blender une as peças em uma única malha, preservando os materiais como superfícies GLB.
		if signal_meshes.is_empty() or signal_surface_count < 5 or signal_material_surface_count < 5:
			_fail("Módulo GLB do sinalizador sem as superfícies e materiais das três luzes e botão tátil: " + signal_node.name)
			return
		if signal_node.find_children("*", "MeshInstance3D", true, false).size() < 4 or stop_lamp == null or walk_lamp == null or phase_label == null:
			_fail("Sinalizador de pedestres sem poste, luzes ou indicação de fase: " + signal_node.name)
			return
		if phase_label.text != "WAIT" or bool(signal_node.get_meta("walk_active", true)):
			_fail("Sinalização deve iniciar em WAIT com prioridade para veículos: " + signal_node.name)
			return
		if stop_lamp.material_override != signal_node.get_meta("stop_active_material") or walk_lamp.material_override != signal_node.get_meta("walk_inactive_material"):
			_fail("Fase WAIT não acende somente a luz vermelha: " + signal_node.name)
			return
		world.call("_set_crossing_signal_phase", signal_node, true)
		if phase_label.text != "WALK" or stop_lamp.material_override != signal_node.get_meta("stop_inactive_material") or walk_lamp.material_override != signal_node.get_meta("walk_active_material"):
			_fail("Fase WALK não alternou corretamente as luzes: " + signal_node.name)
			return
		world.call("_set_crossing_signal_phase", signal_node, false)
		if phase_label.text != "WAIT":
			_fail("Sinalizador não retornou à fase WAIT: " + signal_node.name)
			return
	# Exercita o relógio real do mundo: seis segundos WAIT, quatro segundos WALK.
	world.call("_process", 6.1)
	for signal_node in crossing_signals:
		if signal_node.get_node("PhaseLabel").text != "WALK":
			_fail("Ciclo automático não entrou em WALK após seis segundos: " + signal_node.name)
			return
	world.call("_process", 4.1)
	for signal_node in crossing_signals:
		if signal_node.get_node("PhaseLabel").text != "WAIT":
			_fail("Ciclo automático não retornou a WAIT após quatro segundos: " + signal_node.name)
			return
	for crossing_index in range(crossings.size()):
		var crossing := crossings[crossing_index] as Node3D
		var expected_x := -6.0 if crossing_index == 0 else 6.0
		if not is_equal_approx(crossing.position.x, expected_x):
			_fail("Faixa de pedestres fora do eixo de travessia esperado: " + crossing.name)
			return
		var stripes := crossing.find_children("*", "MeshInstance3D", true, false)
		if stripes.size() != 7:
			_fail("Faixa de pedestres sem as sete listras visuais: " + crossing.name)
			return
		for stripe_index in range(stripes.size()):
			var stripe := stripes[stripe_index] as MeshInstance3D
			var stripe_mesh := stripe.mesh as BoxMesh
			var expected_offset := float(stripe_index - 3) * 0.82
			if stripe_mesh == null or not stripe_mesh.size.is_equal_approx(Vector3(0.34, 0.035, 18.4)) or not is_equal_approx(stripe.position.x, expected_offset):
				_fail("Geometria ou espaçamento incorreto na faixa de pedestres: " + crossing.name)
				return
	if world.get_node_or_null("HomeEntryPortal") == null or world.get_node_or_null("HomeEntryFacade") == null:
		_fail("Entrada residencial visível ou portal interativo ausente.")
		return
	# A residência deve manter identificação dos quatro cômodos legível em câmera isométrica.
	var home_scene := load("res://scenes/home_interior.tscn") as PackedScene
	if home_scene == null:
		_fail("Cena da residência da Lagoa da Porta não pôde ser carregada para validar sinalização interna.")
		return
	var home_instance := home_scene.instantiate()
	world.add_child(home_instance)
	for room_name in ["SALA", "QUARTO", "COZINHA", "BANHEIRO"]:
		var room_label: Label3D = null
		for candidate in home_instance.find_children("*", "Label3D", true, false):
			if (candidate as Label3D).text == room_name:
				room_label = candidate as Label3D
				break
		if room_label == null or room_label.outline_size < 6 or room_label.billboard != BaseMaterial3D.BILLBOARD_ENABLED:
			_fail("Identificação do cômodo sem contorno de contraste ou orientação para câmera: " + room_name)
			return
	home_instance.queue_free()
	await get_tree().process_frame
	if world.get_node_or_null("AngelClubEntryPortal") == null:
		_fail("Downtown não oferece entrada interativa para a Boate do Anjo.")
		return
	var gallery_entry := world.get_node_or_null("CentroGalleryEntryPortal") as Area3D
	if gallery_entry == null or str(gallery_entry.get("destination_scene")) != "res://scenes/centro_gallery_interior.tscn" or str(gallery_entry.get("destination_scene_id")) != "centro_gallery_interior":
		_fail("A Galeria Centro precisa ter entrada interativa ligada ao interior comercial.")
		return
	var building_colliders := get_tree().get_nodes_in_group("building_colliders")
	if building_colliders.size() != 6:
		_fail("Os seis edifícios modulares precisam de colisão física.")
		return
	var richelieu_buildings := 0
	for building in get_tree().get_nodes_in_group("street_buildings"):
		if building.name.begins_with("richelieu_atelier_"):
			richelieu_buildings += 1
			var expected_collider_name := building.name + "_Collision"
			var matching_collider := world.get_node_or_null(NodePath(expected_collider_name))
			if matching_collider == null or not matching_collider.is_in_group("building_colliders"):
				_fail("A Casa do Richelieu precisa manter sua colisão física registrada.")
				return
	if richelieu_buildings != 1:
		_fail("A rua precisa instanciar exatamente uma Casa do Richelieu.")
		return
	var walkway_colliders := get_tree().get_nodes_in_group("street_walkway_colliders")
	if walkway_colliders.size() != 2:
		_fail("Os dois passeios precisam de colisão física contínua.")
		return
	var world_bounds := get_tree().get_nodes_in_group("world_bounds")
	if world_bounds.size() != 4:
		_fail("A fatia jogável precisa de quatro limites físicos de segurança.")
		return
	var world_hud := world.get_node_or_null("GameHUD")
	if world_hud == null or world_hud.get_node_or_null("MissionTracker") == null or world_hud.get_node_or_null("EconomyServicesPanel") == null:
		_fail("HUD precisa expor contratos, mercado, oficina e clínica.")
		return
	if hud.find_child("ZoneLabel", true, false) == null:
		_fail("HUD não exibe a zona atual do protagonista.")
		return
	# Painéis roláveis devem caber em paisagem 960x540 e retrato 360x640.
	var inventory_panel := hud.get_node_or_null("InventoryPanel") as PanelContainer
	var economy_panel := hud.get_node_or_null("EconomyServicesPanel") as PanelContainer
	var inventory_scroll := hud.find_child("InventoryScroll", true, false) as ScrollContainer
	var economy_scroll := hud.get_node_or_null("EconomyServicesPanel/EconomyMargin/EconomyScroll") as ScrollContainer
	if inventory_panel == null or economy_panel == null or inventory_scroll == null or economy_scroll == null:
		_fail("HUD não expõe painéis e áreas de rolagem para validação responsiva.")
		return
	for viewport_size in [Vector2(960.0, 540.0), Vector2(360.0, 640.0)]:
		hud.call("_layout_for_viewport", viewport_size)
		for panel in [inventory_panel, economy_panel]:
			if panel.position.y + panel.custom_minimum_size.y > viewport_size.y - 8.0:
				_fail("Painel do HUD ultrapassa o limite inferior em %s: %s" % [str(viewport_size), panel.name])
				return
		if inventory_scroll.custom_minimum_size.y <= 0.0 or economy_scroll.custom_minimum_size.y <= 0.0:
			_fail("Painéis responsivos perderam suas áreas roláveis.")
			return
	hud.call("_layout_for_viewport", get_viewport().get_visible_rect().size)
	if str(hud.call("get_region_name", Vector3.ZERO)) != "CENTRO" or str(hud.call("get_region_name", Vector3(50.0, 0.0, 0.0))) != "ZONA LESTE" or str(hud.call("get_region_name", Vector3(0.0, 0.0, -50.0))) != "ZONA NORTE":
		_fail("HUD não identifica corretamente o Centro e as zonas cardeais.")
		return
	# Reutiliza a referência validada no grupo player_character no início do teste.
	var contacts := get_tree().get_nodes_in_group("street_contacts")
	if contacts.size() != 3:
		_fail("a rua precisa apresentar Maya, Dr. Ícaro e Razor como contatos interativos.")
		return
	var contact_ids: Array[String] = []
	for contact in contacts:
		contact_ids.append(str(contact.get("contact_id")))
	if not contact_ids.has("maya") or not contact_ids.has("dr_icaro") or not contact_ids.has("razor"):
		_fail("os três contatos da campanha 0.9.3 não foram preservados.")
		return
	for contact in contacts:
		var production_model := contact.get_node_or_null("ProductionContactModel") as Node3D
		if production_model == null:
			_fail("Contato sem modelo 3D original integrado: " + str(contact.get("contact_id")))
			return
		var production_animators := production_model.find_children("*", "AnimationPlayer", true, false)
		if production_animators.is_empty() or not (production_animators[0] as AnimationPlayer).is_playing():
			_fail("Contato sem animação idle ativa no modelo de produção: " + str(contact.get("contact_id")))
			return
		var visible_model_meshes := production_model.find_children("*", "MeshInstance3D", true, false).filter(func(node): return (node as MeshInstance3D).visible)
		if visible_model_meshes.size() < 20:
			_fail("Modelo de produção do contato sem malhas visíveis suficientes: " + str(contact.get("contact_id")))
			return
	# Os três contatos devem responder somente à proximidade do protagonista.
	var non_player_contact_body := Node3D.new()
	for contact in contacts:
		# Cada contato precisa exibir o comunicador de pulso com cor de identidade.
		for accessory in ["ContactWristTerminal", "ContactWristTerminalScreen", "ContactWristTerminalStrap"]:
			if contact.get_node_or_null(accessory) == null:
				_fail("Contato sem comunicador de pulso completo: " + str(contact.get("contact_id")) + " / " + accessory)
				return
		# A silhueta dos contatos deve incluir membros e calçados, não apenas tronco/cabeça.
		var contact_legs := contact.find_children("ContactLeg*", "MeshInstance3D", true, false)
		var contact_arms := contact.find_children("ContactArm*", "MeshInstance3D", true, false)
		var contact_boots := [contact.get_node_or_null("ContactBootLeft"), contact.get_node_or_null("ContactBootRight")].filter(func(node): return node is MeshInstance3D)
		if contact_legs.size() != 2 or contact_arms.size() != 2 or contact_boots.size() != 2:
			_fail("Contato sem silhueta humana completa de braços, pernas e botas: " + str(contact.get("contact_id")))
			return
		# Cada rosto e uniforme precisa conter os detalhes visuais essenciais da nova camada.
		# As referências usadas por piscadas e microexpressões devem apontar para as malhas reais.
		for animated_face_node in ["_contact_eye_left", "_contact_eye_right", "_contact_brow_left", "_contact_brow_right", "_contact_mouth"]:
			var animated_face_mesh := contact.get(animated_face_node) as MeshInstance3D
			if animated_face_mesh == null or animated_face_mesh.mesh == null:
				_fail("Animação facial sem referência válida: " + str(contact.get("contact_id")) + " / " + animated_face_node)
				return
		for detail_name in ["ContactHairCap", "ContactHairBack", "ContactEyeLeft", "ContactEyeRight", "ContactEyeHighlightLeft", "ContactEyeHighlightRight", "ContactNose", "ContactEarLeft", "ContactEarRight", "ContactBrowLeft", "ContactBrowRight", "ContactMouth", "ContactCollar", "ContactWaistBelt", "ContactShoulderSeam", "ContactCuffLeft", "ContactCuffRight", "ContactTrouserStripeLeft", "ContactTrouserStripeRight", "ContactNeck", "ContactShoulderPadLeft", "ContactShoulderPadRight", "ContactFrontSeam", "ContactBeltBuckle", "ContactKneeGuardLeft", "ContactKneeGuardRight", "ContactBootSoleLeft", "ContactBootSoleRight", "ContactHairFringe"]:
			var detail_mesh := contact.get_node_or_null(detail_name) as MeshInstance3D
			if detail_mesh == null or detail_mesh.mesh == null:
				_fail("Contato sem detalhe facial ou de vestuário: " + str(contact.get("contact_id")) + " / " + detail_name)
				return
		# Confirma que os novos relevos faciais estão posicionados à frente e nas laterais da cabeça.
		var nose_detail := contact.get_node("ContactNose") as MeshInstance3D
		var left_ear_detail := contact.get_node("ContactEarLeft") as MeshInstance3D
		var right_ear_detail := contact.get_node("ContactEarRight") as MeshInstance3D
		if nose_detail.position.z <= 0.20 or left_ear_detail.position.x >= 0.0 or right_ear_detail.position.x <= 0.0:
			_fail("Relevos do nariz ou das orelhas estão orientados incorretamente: " + str(contact.get("contact_id")))
			return
		for highlight_name in ["ContactEyeHighlightLeft", "ContactEyeHighlightRight"]:
			var eye_highlight := contact.get_node(highlight_name) as MeshInstance3D
			if eye_highlight.position.z <= 0.20:
				_fail("Realce ocular não está voltado para a câmera frontal do contato: " + str(contact.get("contact_id")))
				return
		var contact_nameplate := contact.get_node_or_null("ContactNameplate") as Label3D
		if contact_nameplate == null or contact_nameplate.text != str(contact.get("display_name")) or contact_nameplate.outline_size < 6:
			_fail("Identificação do contato sem texto ou contorno de contraste legível: " + str(contact.get("contact_id")))
			return
		var contact_prompt := contact.get("prompt") as Label3D
		if contact_prompt == null or contact_prompt.name != "ContactInteractionPrompt" or contact_prompt.outline_size < 5:
			_fail("Contato sem instrução visual de interação com contorno legível: " + str(contact.get("contact_id")))
			return
		# Verifica a animação procedural sem permitir deslocamento da raiz física.
		var contact_root_before: Vector3 = contact.global_position
		var collision_node := contact.get_node_or_null("ContactCollision") as StaticBody3D
		if collision_node == null:
			_fail("Contato sem corpo de colisão preservado: " + str(contact.get("contact_id")))
			return
		var collision_before: Vector3 = collision_node.global_position
		contact.call("_process", 0.5)
		var animated_head := contact.get_node_or_null("ContactHairCap") as MeshInstance3D
		var animated_arm := contact.get_node_or_null("ContactArmLeft") as MeshInstance3D
		if float(contact.get("_contact_idle_time")) < 0.5 or animated_head == null or animated_arm == null:
			_fail("Ciclo de animação do contato não foi inicializado: " + str(contact.get("contact_id")))
			return
		if contact.global_position != contact_root_before or collision_node.global_position != collision_before:
			_fail("Animação visual deslocou a raiz ou colisão do contato: " + str(contact.get("contact_id")))
			return
		if is_equal_approx(float((contact.get("_contact_torso") as MeshInstance3D).scale.y), 1.0):
			_fail("Respiração procedural não alterou a malha visual: " + str(contact.get("contact_id")))
			return
		contact.set("_blink_cooldown", 0.01)
		contact.call("_process", 0.02)
		if float(contact.get("_blink_remaining")) <= 0.0 or not is_equal_approx(float((contact.get("_contact_eye_left") as MeshInstance3D).scale.y), 0.12):
			_fail("Ciclo de piscada facial não foi acionado: " + str(contact.get("contact_id")))
			return
		contact.call("_process", 0.16)
		if not is_equal_approx(float((contact.get("_contact_eye_left") as MeshInstance3D).scale.y), 1.0) or not is_equal_approx(float((contact.get("_contact_eye_right") as MeshInstance3D).scale.y), 1.0):
			_fail("Olhos não retornaram ao estado aberto após a piscada: " + str(contact.get("contact_id")))
			return
		contact.call("_on_body_exited", player)
		if bool(contact.get("nearby_player")) or contact_prompt.visible:
			_fail("Contato iniciou com proximidade ou prompt preso: " + str(contact.get("contact_id")))
			return
		contact.call("_on_body_entered", non_player_contact_body)
		if bool(contact.get("nearby_player")) or contact_prompt.visible:
			_fail("Contato aceitou entidade que não é o protagonista: " + str(contact.get("contact_id")))
			return
		contact.call("_on_body_entered", player)
		if not bool(contact.get("nearby_player")) or not contact_prompt.visible:
			_fail("Contato não exibiu interação ao aproximar o protagonista: " + str(contact.get("contact_id")))
			return
		contact.call("_on_body_exited", player)
		if bool(contact.get("nearby_player")) or contact_prompt.visible:
			_fail("Contato não ocultou interação ao afastar o protagonista: " + str(contact.get("contact_id")))
			return
	non_player_contact_body.free()
	var economy_services_panel_ref := hud.get_node_or_null("EconomyServicesPanel")
	var maya_node: Node = null
	for contact in contacts:
		if str(contact.get("contact_id")) == "maya":
			maya_node = contact
			break
	if maya_node == null:
		_fail("Maya não foi instanciada para validar o diálogo.")
		return
	# Aciona o mesmo fluxo de Input usado pelo botão tátil, com Maya em alcance.
	maya_node.call("_on_body_entered", player)
	Input.action_press("interact")
	await get_tree().process_frame
	Input.action_release("interact")
	var economy_list: VBoxContainer = hud.get("economy_list")
	var dialogue_visible := false
	for dialogue_node in economy_list.get_children():
		if dialogue_node is Label and str((dialogue_node as Label).text).contains(str(maya_node.get("dialogue_line"))):
			dialogue_visible = true
			break
	if not dialogue_visible:
		_fail("A interação real com Maya não exibiu a fala definida no contato.")
		return
	if not economy_services_panel_ref.visible:
		_fail("O botão de interação não abriu o serviço de Maya pelo fluxo real do NPC.")
		return
	hud.call("open_contact", "maya")
	if not economy_services_panel_ref.visible:
		_fail("Maya não abriu o Mercado.")
		return
	hud.call("open_contact", "dr_icaro")
	if not economy_services_panel_ref.visible:
		_fail("Dr. Ícaro não abriu a Clínica.")
		return
	hud.call("open_contact", "razor")
	if not economy_services_panel_ref.visible:
		_fail("Razor não abriu o quadro de contratos.")
		return
	hud.call("_open_economy_panel", "angel")
	if not economy_services_panel_ref.visible:
		_fail("HUD não abriu o painel semanal do Jogo do Anjo.")
		return
	print("WORLD_TEST_STAGE: world structure validated")
	# Gangue AI já foi verificada em estrutura/roster; pausar patrulhas secundárias
	# mantém este teste determinístico e concentra o combate no raider de teste.
	for patrol in get_tree().get_nodes_in_group("faction_gang_members"):
		if patrol is Node:
			patrol.set_physics_process(false)
	var raider := world.get_node_or_null("Raider_Street_01")
	if player == null or raider == null:
		_fail("Protagonista ou raider não apareceu na rua.")
		return
	if not raider.is_in_group("enemies"):
		_fail("Raider não entrou no grupo de inimigos.")
		return
	# Um golpe recebido durante a preparação deve cancelar o ataque anunciado.
	# Isso garante que a janela de reação seja uma interrupção real, não apenas visual.
	var raider_health_before_interrupt := int(raider.get("health"))
	raider.set("melee_windup_left", 0.28)
	raider.set("melee_windup_damage", 8)
	raider.set("melee_windup_range", 1.45)
	raider.call("_set_melee_telegraph", true)
	raider.call("take_damage", 1, player.global_position)
	if float(raider.get("melee_windup_left")) != 0.0 or int(raider.get("melee_windup_damage")) != 0 or is_instance_valid(raider.get("melee_telegraph")):
		_fail("Dano recebido não cancelou o ataque corpo a corpo anunciado.")
		return
	if float(raider.get("hit_stun_left")) <= 0.0 or int(raider.get("health")) != raider_health_before_interrupt - 1:
		_fail("Interrupção corpo a corpo não aplicou hit-stun ou dano corretamente.")
		return
	# Repetir a mesma garantia para os especialistas de longo alcance.
	raider.set("hit_stun_left", 0.0)
	raider.set("combat_archetype", "technician")
	raider.set("ranged_windup_left", 0.32)
	raider.set("ranged_windup_damage", 8)
	raider.set("ranged_windup_range", 14.0)
	raider.call("_set_ranged_telegraph", true)
	raider.call("take_damage", 1, player.global_position)
	if float(raider.get("ranged_windup_left")) != 0.0 or int(raider.get("ranged_windup_damage")) != 0 or is_instance_valid(raider.get("ranged_telegraph")):
		_fail("Dano recebido não cancelou o disparo especialista anunciado.")
		return
	if float(raider.get("hit_stun_left")) <= 0.0 or int(raider.get("health")) != raider_health_before_interrupt - 2:
		_fail("Interrupção à distância não aplicou hit-stun ou dano corretamente.")
		return
	# Remover o alvo durante a preparação também deve cancelar ambos os ataques.
	var ranged_target: CharacterBody3D = raider.get("target") as CharacterBody3D
	raider.set("combat_archetype", "technician")
	raider.set("ranged_windup_left", 0.32)
	raider.set("ranged_windup_damage", 8)
	raider.set("ranged_windup_range", 14.0)
	raider.call("_set_ranged_telegraph", true)
	player.remove_from_group("player")
	player.remove_from_group("player_character")
	raider.set("target", null)
	raider.call("_physics_process", 0.016)
	if float(raider.get("ranged_windup_left")) != 0.0 or int(raider.get("ranged_windup_damage")) != 0 or is_instance_valid(raider.get("ranged_telegraph")):
		_fail("Perda do alvo não cancelou o disparo especialista anunciado.")
		return
	# A mesma perda de alvo deve limpar a preparação corpo a corpo.
	raider.set("melee_windup_left", 0.28)
	raider.set("melee_windup_damage", 8)
	raider.set("melee_windup_range", 1.45)
	raider.call("_set_melee_telegraph", true)
	raider.call("_physics_process", 0.016)
	if float(raider.get("melee_windup_left")) != 0.0 or int(raider.get("melee_windup_damage")) != 0 or is_instance_valid(raider.get("melee_telegraph")):
		_fail("Perda do alvo não cancelou o ataque corpo a corpo anunciado.")
		return
	player.add_to_group("player")
	player.add_to_group("player_character")
	raider.set("target", ranged_target)
	# Restaurar o raider-base para que as medições de recompensa continuem determinísticas.
	raider.set("combat_archetype", "raider")
	raider.set("health", raider_health_before_interrupt)
	raider.set("hit_stun_left", 0.0)
	raider.call("_update_health_label")
	# Um ataque concluído deve devolver o raider ao idle e permitir novo ciclo visual.
	raider.current_animation = "attack"
	raider.call("_on_animation_finished", &"attack")
	if raider.current_animation != "idle":
		_fail("Animação do raider não retorna ao idle após o ataque.")
		return
	# Validar o caminho real de ataque do protagonista, não apenas chamar dano no inimigo.
	raider.global_position = player.global_position + Vector3(0.0, 0.0, -8.0)
	var combat: Node = player.get_node_or_null("PlayerCombat")
	if combat == null:
		_fail("Componente de combate do protagonista ausente.")
		return
	print("WORLD_TEST_STAGE: combat target prepared")
	# Percorre o caminho de entrada do botão: Input Action -> PlayerCombat -> alvo.
	combat.set_physics_process(true)
	combat.set("cooldown_left", 0.0)
	# Mantém o alvo vivo durante as medições não letais; a derrota sob falha de save
	# é testada separadamente, com um único golpe letal após armar o bloqueio.
	raider.set("max_health", 1000)
	raider.set("health", 1000)
	raider.call("_update_health_label")
	var health_before_touch_attack := int(raider.get("health"))
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().physics_frame
	if int(raider.get("health")) != health_before_touch_attack - 28:
		_fail("Botão de ataque não percorreu PlayerCombat até causar o dano esperado.")
		return
	print("WORLD_TEST_STAGE: attack input reached combat and damaged target")
	# Desativa o polling apenas para as medições determinísticas de dano/recompensa abaixo.
	combat.set_physics_process(false)
	# O teste de toque já validou um acerto; restaurar o alvo antes da
	# sequência determinística de disparos evita que as etapas se sobreponham.
	raider.set("health", int(raider.get("max_health")))
	raider.call("_update_health_label")
	var initial_raider_health := int(raider.get("health"))
	combat.set("cooldown_left", 0.0)
	combat.call("_attack")
	if int(raider.get("health")) != initial_raider_health - 28:
		_fail("Pistola inicial não acertou um alvo a oito metros.")
		return
	# Congela a IA durante a medição para que perseguição, rotação e knockback
	# não alterem a geometria do alvo entre disparos determinísticos.
	raider.set_physics_process(false)
	for hit_index in range(1):
		# O teste mede consistência do dano da pistola, não a reação física;
		# reposiciona o alvo e sincroniza o collider após o teleporte.
		raider.global_position = player.global_position + Vector3(0.0, 0.0, -8.0)
		raider.velocity = Vector3.ZERO
		raider.set("hit_stun_left", 0.0)
		(player.get_node("VisualRoot") as Node3D).rotation.y = 0.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		combat.set("cooldown_left", 0.0)
		combat.call("_attack")
		var expected_health := maxi(0, initial_raider_health - ((hit_index + 2) * 28))
		if int(raider.get("health")) != expected_health:
			_fail("Pistola falhou no disparo repetido %d: vida esperada=%d, atual=%d." % [hit_index + 2, expected_health, int(raider.get("health"))])
			return
	# Preparar um único golpe letal depois dos testes de dano: o bloqueio
	# precisa estar ativo antes de take_damage chamar _defeat().
	raider.set("health", 28)
	raider.call("_update_health_label")
	var before_failed_defeat: Dictionary = SaveManager.state.duplicate(true)
	SaveManager.save_write_blocked = true
	print("VALIDATION_SAVE_TRACE: armed save_manager_id=", SaveManager.get_instance_id(), " blocked=", SaveManager.save_write_blocked, " raider_health=", raider.get("health"))
	combat.set("cooldown_left", 0.0)
	combat.call("_attack")
	print("VALIDATION_SAVE_TRACE: after_attack save_manager_id=", SaveManager.get_instance_id(), " blocked=", SaveManager.save_write_blocked, " raider_health=", raider.get("health"))
	if int(raider.get("health")) != 1 or SaveManager.state != before_failed_defeat:
		_fail("falha de save na derrota não reverteu recompensas nem preservou o inimigo")
		return
	SaveManager.save_write_blocked = false
	var overflow_state: Dictionary = SaveManager.state.duplicate(true)
	var overflow_player: Dictionary = SaveManager.state.get("player", {}).duplicate(true)
	overflow_player["credits"] = 9223372036854775807
	SaveManager.state["player"] = overflow_player
	var before_overflow_defeat: Dictionary = SaveManager.state.duplicate(true)
	combat.set("cooldown_left", 0.0)
	combat.call("_attack")
	if int(raider.get("health")) != 1 or SaveManager.state != before_overflow_defeat:
		_fail("derrota permitiu overflow de Créditos ou deixou recompensa parcial")
		return
	SaveManager.state = overflow_state
	combat.set("cooldown_left", 0.0)
	combat.call("_attack")
	# A derrota agora preserva o corpo durante o clip death; validar a remoção
	# do alvo/colisão antes de concluir o callback de animação.
	if not is_instance_valid(raider) or raider.is_in_group("enemies") or bool(raider.is_physics_processing()) or str(raider.get("current_animation")) != "death":
		_fail("Derrota não iniciou o lifecycle visual de morte do raider.")
		return
	raider.call("_on_animation_finished", &"death")
	await get_tree().process_frame
	if is_instance_valid(world.get_node_or_null("Raider_Street_01")):
		_fail("Raider não foi removido após concluir a animação de morte.")
		return
	var player_data: Dictionary = SaveManager.state.get("player", {})
	if int(player_data.get("credits", 0)) != credits_before + 45:
		_fail("Derrotar raider não concedeu Créditos.")
		return
	if int(player_data.get("experience", 0)) != xp_before + 35:
		_fail("Derrotar raider não concedeu XP.")
		return
	print("WORLD_TEST_STAGE: combat and rewards validated")
	# O Jogo do Anjo deve estar ligado a um objeto real da rua e impedir prêmio duplicado.
	print("WORLD_TEST_STAGE: Angel search points discovered")
	var angel_spots := get_tree().get_nodes_in_group("angel_search_spots")
	if angel_spots.size() != 11:
		_fail("A cidade precisa oferecer uma lixeira central e dez contentores pesquisáveis.")
		return
	var bin_spot: Area3D
	var container_spots: Array[Area3D] = []
	var unique_spot_ids: Array[String] = []
	for candidate in angel_spots:
		var spot := candidate as Area3D
		var spot_id := str(spot.get("spot_id"))
		if spot_id.is_empty() or unique_spot_ids.has(spot_id):
			_fail("Pontos de busca precisam de identificadores únicos e persistentes.")
			return
		unique_spot_ids.append(spot_id)
		if str(spot.get("spot_kind")) == "bin":
			bin_spot = spot
		elif str(spot.get("spot_kind")) == "container":
			container_spots.append(spot)
	if not is_instance_valid(bin_spot) or container_spots.size() != 10:
		_fail("A distribuição dos pontos de busca não corresponde a 1 lixeira e 10 contentores.")
		return
	if get_tree().get_nodes_in_group("street_search_containers").size() != 10 or get_tree().get_nodes_in_group("street_search_container_colliders").size() != 10:
		_fail("Os dez contentores precisam de malha visual e colisão física.")
		return
	var zone_search_counts: Dictionary = {}
	for zone_spot in container_spots:
		var zone_id := str(zone_spot.get_meta("zone_id", ""))
		if not zone_id.is_empty():
			zone_search_counts[zone_id] = int(zone_search_counts.get(zone_id, 0)) + 1
	for zone_id in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		if int(zone_search_counts.get(zone_id, 0)) != 2:
			_fail("Cada zona precisa oferecer dois contentores de busca: " + zone_id)
			return
	var bin_search: Area3D = bin_spot
	bin_search.set("player_nearby", true)
	var angel_points_before := int(AngelGameManager.get_snapshot().get("points", 0))
	# Simula a Input Action usada pelo teclado E e pelo botão tátil de interação.
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	if int(AngelGameManager.get_snapshot().get("points", 0)) != angel_points_before + 20:
		_fail("A ação de interação não acionou a busca da lixeira ou não concedeu pontos.")
		return
	Input.action_press("interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("interact")
	if int(AngelGameManager.get_snapshot().get("points", 0)) != angel_points_before + 20:
		_fail("A mesma lixeira concedeu recompensa duplicada.")
		return
	# Contentores concedem 40 pontos cada e também não podem ser explorados duas vezes.
	var container_search := container_spots[0]
	container_search.set("player_nearby", true)
	if not container_search.try_search():
		_fail("O primeiro contentor não concedeu a busca.")
		return
	if container_search.try_search():
		_fail("O mesmo contentor concedeu recompensa duplicada.")
		return
	if int(AngelGameManager.get_snapshot().get("points", 0)) != angel_points_before + 60:
		_fail("A pontuação da lixeira e do contentor não corresponde às regras 20 + 40.")
		return
	var second_container := container_spots[1]
	second_container.set("player_nearby", true)
	if not second_container.try_search() or int(AngelGameManager.get_snapshot().get("points", 0)) != angel_points_before + 100:
		_fail("O segundo contentor não concedeu os 40 pontos previstos.")
		return
	# Cada zona territorial também precisa ter contentores pesquisáveis e persistentes.
	for zone_id in ["zone_a", "zone_b", "zone_c", "zone_d"]:
		var zone_container: Area3D
		for candidate in container_spots:
			if str(candidate.get_meta("zone_id", "")) == zone_id:
				zone_container = candidate
				break
		if zone_container == null:
			_fail("Zona sem contentor pesquisável: " + zone_id)
			return
		zone_container.set("player_nearby", true)
		if not zone_container.try_search(false):
			_fail("Contentor territorial não concedeu recompensa: " + zone_id)
			return
		if zone_container.try_search(false):
			_fail("Contentor territorial concedeu recompensa duplicada: " + zone_id)
			return
	if int(AngelGameManager.get_snapshot().get("points", 0)) != angel_points_before + 260:
		_fail("As buscas em quatro zonas não somaram os 160 pontos territoriais esperados.")
		return
	# A busca também concede Créditos aleatórios; medir o saldo imediatamente antes da derrota.
	var credits_before_respawn := int(SaveManager.state.get("player", {}).get("credits", 0))
	if is_instance_valid(world.get_node_or_null("Raider_Street_01")):
		_fail("Raider derrotado não foi removido da cena.")
		return
	print("WORLD_TEST_STAGE: all search containers validated")
	# Uma falha de gravação não pode aplicar dano apenas em memória nem deixar morte pendente.
	var before_failed_player_damage: Dictionary = SaveManager.state.duplicate(true)
	var hp_before_failed_damage := int(SaveManager.state.get("player", {}).get("hp", 100))
	SaveManager.save_write_blocked = true
	player.call("apply_damage", 25)
	if SaveManager.state != before_failed_player_damage or player.is_dead or int(SaveManager.state.get("player", {}).get("hp", -1)) != hp_before_failed_damage:
		_fail("Falha de save no dano do protagonista não restaurou HP e estado anterior.")
		return
	SaveManager.save_write_blocked = false
	# A derrota registra o estado pendente; o jogador escolhe retornar gratuitamente para casa.
	player.global_position = Vector3(4.0, 0.0, 2.0)
	SaveManager.set_player_transform(player.scene_id, player.global_position, 0.0)
	player.call("apply_damage", 200)
	var defeated_data: Dictionary = SaveManager.state.get("player", {})
	if int(defeated_data.get("hp", -1)) != 0 or not bool(defeated_data.get("death_pending", false)):
		_fail("Derrota não registrou HP zero e estado de morte pendente.")
		return
	var saved_death_position: Array = defeated_data.get("death_position", [])
	if saved_death_position.size() != 3 or not Vector3(float(saved_death_position[0]), float(saved_death_position[1]), float(saved_death_position[2])).is_equal_approx(Vector3(4.0, 0.0, 2.0)):
		_fail("Local exato da derrota não foi persistido.")
		return
	# Uma falha ao salvar a revivificação deve restaurar também a transformação física.
	var revive_player_data: Dictionary = SaveManager.state.get("player", {})
	revive_player_data["hypercoins"] = maxi(2, int(revive_player_data.get("hypercoins", 0)))
	SaveManager.state["player"] = revive_player_data
	var before_failed_revive_state: Dictionary = SaveManager.state.duplicate(true)
	var before_failed_revive_position: Vector3 = player.global_position + Vector3(2.0, 0.0, 0.0)
	var before_failed_revive_velocity := Vector3(1.0, 0.0, 0.0)
	player.global_position = before_failed_revive_position
	player.velocity = before_failed_revive_velocity
	SaveManager.save_write_blocked = true
	var failed_revive_result: bool = player.call("revive_at_death")
	if failed_revive_result or SaveManager.state != before_failed_revive_state or not player.global_position.is_equal_approx(before_failed_revive_position) or not player.velocity.is_equal_approx(before_failed_revive_velocity) or not player.is_dead:
		_fail("Falha de save na revivificação não restaurou estado, posição, velocidade e derrota.")
		return
	SaveManager.save_write_blocked = false
	# Uma troca de cena inválida deve reverter também a velocidade física do jogador.
	SaveManager.set_player_transform(player.scene_id, player.global_position, player.visual_root.rotation.y)
	if not SaveManager.save_game():
		_fail("Não foi possível preparar o estado anterior à falha de retorno para casa.")
		return
	var before_failed_home_state: Dictionary = SaveManager.state.duplicate(true)
	var before_failed_home_scene: String = player.scene_id
	var before_failed_home_position: Vector3 = player.global_position
	var before_failed_home_velocity := Vector3(0.75, 0.0, -0.5)
	player.velocity = before_failed_home_velocity
	player.set("home_scene_transition_override", func() -> int: return ERR_CANT_OPEN)
	var failed_home_result: bool = player.call("return_home_after_death", true)
	if failed_home_result or SaveManager.state != before_failed_home_state or player.scene_id != before_failed_home_scene or not player.global_position.is_equal_approx(before_failed_home_position) or not player.velocity.is_equal_approx(before_failed_home_velocity) or not player.is_dead:
		_fail("Falha na troca de cena da residência não restaurou estado, cena, posição, velocidade e derrota.")
		return
	player.set("home_scene_transition_override", Callable())
	if not player.call("return_home_after_death", false):
		_fail("Retorno gratuito à residência falhou.")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var expected_respawn_credits := maxi(0, credits_before_respawn - 50)
	var respawn_data: Dictionary = SaveManager.state.get("player", {})
	if int(respawn_data.get("hp", 0)) != int(respawn_data.get("max_hp", 100)) or bool(respawn_data.get("death_pending", false)):
		_fail("Retorno para casa não restaurou a integridade ou manteve morte pendente.")
		return
	if str(respawn_data.get("scene_id", "")) != "lagoa_da_porta_home" or not SaveManager.get_player_position().is_equal_approx(Vector3(0.0, 0.0, 1.0)):
		_fail("Ponto de retorno da residência não foi gravado corretamente.")
		return
	var actual_respawn_credits := int(respawn_data.get("credits", 0))
	if actual_respawn_credits != expected_respawn_credits:
		_fail("Penalidade de derrota divergente: antes=%d, esperado=%d, atual=%d, HP=%d." % [credits_before_respawn, expected_respawn_credits, actual_respawn_credits, int(respawn_data.get("hp", -1))])
		return
	# Reabrir o arquivo em outro SaveManager prova que o ponto de retorno sobrevive ao reinício.
	var manager_script: Script = load("res://scripts/save_manager.gd")
	var restored_manager: Node = manager_script.new()
	get_tree().root.add_child(restored_manager)
	await get_tree().process_frame
	if not restored_manager.get_player_position().is_equal_approx(Vector3(0.0, 0.0, 1.0)) || str(restored_manager.state.get("player", {}).get("scene_id", "")) != "lagoa_da_porta_home":
		_fail("Ponto de reaparecimento não sobreviveu ao recarregamento do arquivo.")
		return
	var restored_player: Dictionary = restored_manager.state.get("player", {})
	if int(restored_player.get("credits", 0)) != expected_respawn_credits or int(restored_player.get("hp", 0)) != int(restored_player.get("max_hp", 100)):
		_fail("Vida ou penalidade de 50 Créditos não persistiu após reiniciar o salvamento.")
		return
	restored_manager.queue_free()
	world.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tobias_city_save.bak"))
	print("WORLD_SCENE_OK: continuous five-region world, 11 search points, 10 containers, 5 facade modules, combat, credits and XP. Surfaces: %d" % total_surfaces)
	get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("WORLD_SCENE_VALIDATION_FAILED: " + message)
	get_tree().quit(1)
