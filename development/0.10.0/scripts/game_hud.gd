extends CanvasLayer
## HUD de campanha original: vida, nível, moedas e inventário persistente.

class WorldMiniMap extends Control:
	var tracked_player: Node3D
	var redraw_elapsed := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(156.0, 156.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 15

	func _process(delta: float) -> void:
		redraw_elapsed += delta
		if redraw_elapsed >= 0.12:
			redraw_elapsed = 0.0
			queue_redraw()

	func _map_point(world_x: float, world_z: float, bounds: Rect2) -> Vector2:
		return Vector2(
			bounds.position.x + ((world_x + 75.0) / 150.0) * bounds.size.x,
			bounds.position.y + ((world_z + 75.0) / 150.0) * bounds.size.y
		)

	func _draw() -> void:
		var frame := Rect2(Vector2.ZERO, size)
		draw_rect(frame, Color(0.012, 0.025, 0.045, 0.92), true)
		draw_rect(frame, Color(0.20, 0.72, 0.9, 0.92), false, 2.0)
		var map_bounds := Rect2(Vector2(8.0, 8.0), size - Vector2(16.0, 16.0))
		var zone_data := [
			{ "x": 0.0, "z": -50.0, "color": Color(0.16, 0.48, 0.68, 0.62), "label": "N" },
			{ "x": 50.0, "z": 0.0, "color": Color(0.66, 0.34, 0.18, 0.62), "label": "L" },
			{ "x": 0.0, "z": 50.0, "color": Color(0.42, 0.28, 0.68, 0.62), "label": "S" },
			{ "x": -50.0, "z": 0.0, "color": Color(0.12, 0.48, 0.4, 0.62), "label": "O" }
		]
		for zone in zone_data:
			var top_left := _map_point(float(zone["x"]) - 17.0, float(zone["z"]) - 17.0, map_bounds)
			var bottom_right := _map_point(float(zone["x"]) + 17.0, float(zone["z"]) + 17.0, map_bounds)
			draw_rect(Rect2(top_left, bottom_right - top_left), zone["color"], true)
		var center_a := _map_point(-14.0, -14.0, map_bounds)
		var center_b := _map_point(14.0, 14.0, map_bounds)
		draw_rect(Rect2(center_a, center_b - center_a), Color(0.28, 0.42, 0.52, 0.9), true)
		var road_left := _map_point(-4.5, -75.0, map_bounds)
		var road_right := _map_point(4.5, 75.0, map_bounds)
		draw_rect(Rect2(road_left, road_right - road_left), Color(0.045, 0.075, 0.1, 1.0), true)
		var cross_top := _map_point(-75.0, -4.5, map_bounds)
		var cross_bottom := _map_point(75.0, 4.5, map_bounds)
		draw_rect(Rect2(cross_top, cross_bottom - cross_top), Color(0.045, 0.075, 0.1, 1.0), true)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, _map_point(-5.0, 2.0, map_bounds), "CENTRO", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.96, 1.0))
			draw_string(font, _map_point(-2.0, -56.0, map_bounds), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.72, 0.9, 1.0))
			draw_string(font, _map_point(44.0, -2.0, map_bounds), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.78, 0.6))
			draw_string(font, _map_point(-2.0, 56.0, map_bounds), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.84, 0.74, 1.0))
			draw_string(font, _map_point(-56.0, -2.0, map_bounds), "O", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.66, 0.94, 0.84))
		if is_instance_valid(tracked_player):
			var player_position := tracked_player.global_position
			var marker := _map_point(player_position.x, player_position.z, map_bounds)
			marker.x = clampf(marker.x, map_bounds.position.x + 3.0, map_bounds.end.x - 3.0)
			marker.y = clampf(marker.y, map_bounds.position.y + 3.0, map_bounds.end.y - 3.0)
			draw_circle(marker, 5.0, Color(0.98, 0.94, 0.62, 1.0))
			draw_arc(marker, 7.0, 0.0, TAU, 24, Color(0.98, 0.94, 0.62, 0.95), 1.5, true)


var minimap: WorldMiniMap
var hp_bar: ProgressBar
var hp_label: Label
var progression_label: Label
var currency_label: Label
var zone_label: Label
var status_panel: PanelContainer
var inventory_button: Button
var inventory_panel: PanelContainer
var service_access_row: HBoxContainer
var mission_panel: PanelContainer
var inventory_list: VBoxContainer
var inventory_scroll: ScrollContainer
var economy_panel: PanelContainer
var economy_list: VBoxContainer
var economy_scroll: ScrollContainer
var economy_mode := ""
var catalog: Dictionary = {}
var refresh_elapsed := 0.0
var mission_refresh_elapsed := 0.0
var mission_title_label: Label
var mission_detail_label: Label
var mission_claim_button: Button
var mission_accept_button: Button
var mission_action_id := ""
var mission_action_status := ""
var backup_confirmation: ConfirmationDialog
var selected_backup_filename := ""
var death_panel: PanelContainer
var death_description: Label
var death_revive_button: Button
var death_player: Node3D
var damage_flash: ColorRect
var damage_flash_tween: Tween

func _ready() -> void:
	add_to_group("game_hud")
	_load_catalog()
	_build_hud()
	_build_minimap()
	_build_mission_tracker()
	_refresh_stats()
	_refresh_mission_tracker()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_layout_for_viewport(get_viewport().get_visible_rect().size)


func _on_viewport_size_changed() -> void:
	_layout_for_viewport(get_viewport().get_visible_rect().size)

func _layout_for_viewport(viewport_size: Vector2) -> void:
	if not is_instance_valid(status_panel) or not is_instance_valid(inventory_button) or not is_instance_valid(inventory_panel) or not is_instance_valid(service_access_row) or not is_instance_valid(economy_panel) or not is_instance_valid(mission_panel):
		return
	if viewport_size.x < 720.0:
		var safe_width := maxf(1.0, viewport_size.x - 32.0)
		status_panel.position = Vector2(16.0, 16.0)
		status_panel.custom_minimum_size = Vector2(safe_width, 122.0)
		inventory_button.position = Vector2(16.0, 146.0)
		inventory_button.custom_minimum_size = Vector2(safe_width, 40.0)
		inventory_panel.position = Vector2(16.0, 194.0)
		var mobile_inventory_height := maxf(120.0, minf(390.0, viewport_size.y - 210.0))
		inventory_panel.custom_minimum_size = Vector2(safe_width, mobile_inventory_height)
		inventory_scroll.custom_minimum_size = Vector2(0.0, maxf(72.0, mobile_inventory_height - 105.0))
		mission_panel.position = Vector2(16.0, 194.0)
		mission_panel.custom_minimum_size = Vector2(safe_width, 154.0)
		service_access_row.position = Vector2(16.0, 360.0)
		service_access_row.custom_minimum_size = Vector2(safe_width, 36.0)
		economy_panel.position = Vector2(16.0, 402.0)
		var mobile_economy_height := maxf(120.0, minf(360.0, viewport_size.y - 418.0))
		economy_panel.custom_minimum_size = Vector2(safe_width, mobile_economy_height)
		economy_scroll.custom_minimum_size = Vector2(0.0, maxf(72.0, mobile_economy_height - 32.0))
		death_panel.custom_minimum_size = Vector2(minf(320.0, safe_width), 250.0)
	else:
		status_panel.position = Vector2(22.0, 82.0)
		status_panel.custom_minimum_size = Vector2(300.0, 122.0)
		inventory_button.position = Vector2(22.0, 214.0)
		inventory_button.custom_minimum_size = Vector2(300.0, 40.0)
		inventory_panel.position = Vector2(22.0, 262.0)
		var desktop_inventory_height := maxf(180.0, minf(390.0, viewport_size.y - 278.0))
		inventory_panel.custom_minimum_size = Vector2(330.0, desktop_inventory_height)
		inventory_scroll.custom_minimum_size = Vector2(0.0, maxf(72.0, desktop_inventory_height - 105.0))
		mission_panel.position = Vector2(370.0, 82.0)
		mission_panel.custom_minimum_size = Vector2(330.0, 154.0)
		service_access_row.position = Vector2(370.0, 244.0)
		service_access_row.custom_minimum_size = Vector2(330.0, 36.0)
		economy_panel.position = Vector2(370.0, 286.0)
		var desktop_economy_height := maxf(160.0, minf(360.0, viewport_size.y - 302.0))
		economy_panel.custom_minimum_size = Vector2(330.0, desktop_economy_height)
		economy_scroll.custom_minimum_size = Vector2(0.0, maxf(72.0, desktop_economy_height - 32.0))
		death_panel.custom_minimum_size = Vector2(320.0, 250.0)
	if is_instance_valid(minimap):
		minimap.visible = viewport_size.x >= 720.0
		if minimap.visible:
			minimap.position = Vector2(viewport_size.x - 174.0, 18.0)
			minimap.size = Vector2(156.0, 156.0)
	var service_button_count := maxi(1, service_access_row.get_child_count())
	var service_button_width := service_access_row.custom_minimum_size.x / float(service_button_count)
	var service_font_size := int(clampf(service_button_width * 0.2, 8.0, 12.0))
	for child in service_access_row.get_children():
		if child is Button:
			child.add_theme_font_size_override("font_size", service_font_size)

func _process(delta: float) -> void:
	refresh_elapsed += delta
	if refresh_elapsed >= 0.2:
		refresh_elapsed = 0.0
		_refresh_stats()
	mission_refresh_elapsed += delta
	if mission_refresh_elapsed >= 0.5:
		mission_refresh_elapsed = 0.0
		_refresh_mission_tracker()

	
func _build_minimap() -> void:
	minimap = WorldMiniMap.new()
	minimap.name = "WorldMiniMap"
	minimap.tracked_player = get_tree().get_first_node_in_group("player_character") as Node3D
	add_child(minimap)
	minimap.visible = get_viewport().get_visible_rect().size.x >= 720.0

func _load_catalog() -> void:
	var file := FileAccess.open("res://data/items/item_catalog.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		catalog = parsed.get("items", {})

func _build_hud() -> void:
	damage_flash = ColorRect.new()
	damage_flash.name = "DamageFlash"
	damage_flash.color = Color(0.95, 0.04, 0.08, 0.0)
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_flash.z_index = 20
	add_child(damage_flash)
	status_panel = PanelContainer.new()
	var panel := status_panel
	panel.position = Vector2(22, 82)
	panel.custom_minimum_size = Vector2(300, 122)
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	margin.add_child(stack)
	hp_label = Label.new()
	hp_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	stack.add_child(hp_label)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0, 13)
	hp_bar.show_percentage = false
	stack.add_child(hp_bar)
	progression_label = Label.new()
	progression_label.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	stack.add_child(progression_label)
	currency_label = Label.new()
	currency_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.5))
	stack.add_child(currency_label)
	zone_label = Label.new()
	zone_label.name = "ZoneLabel"
	zone_label.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	stack.add_child(zone_label)

	inventory_button = Button.new()
	inventory_button.text = "INVENTÁRIO  //  EQUIPAMENTOS"
	inventory_button.position = Vector2(22, 214)
	inventory_button.custom_minimum_size = Vector2(300, 40)
	inventory_button.add_theme_font_size_override("font_size", 13)
	inventory_button.pressed.connect(_toggle_inventory)
	add_child(inventory_button)

	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.position = Vector2(22, 262)
	inventory_panel.custom_minimum_size = Vector2(330, 390)
	inventory_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(inventory_panel)
	var inv_margin := MarginContainer.new()
	inv_margin.name = "InventoryMargin"
	inv_margin.add_theme_constant_override("margin_left", 14)
	inv_margin.add_theme_constant_override("margin_right", 14)
	inv_margin.add_theme_constant_override("margin_top", 12)
	inv_margin.add_theme_constant_override("margin_bottom", 12)
	inventory_panel.add_child(inv_margin)
	var inv_stack := VBoxContainer.new()
	inv_stack.add_theme_constant_override("separation", 8)
	inv_margin.add_child(inv_stack)
	var title := Label.new()
	title.text = "INVENTÁRIO // EQUIPAMENTOS"
	title.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	title.add_theme_font_size_override("font_size", 17)
	inv_stack.add_child(title)
	inventory_scroll = ScrollContainer.new()
	inventory_scroll.name = "InventoryScroll"
	inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_stack.add_child(inventory_scroll)
	inventory_list = VBoxContainer.new()
	inventory_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_list)
	var close := Button.new()
	close.text = "FECHAR"
	close.pressed.connect(_toggle_inventory)
	inv_stack.add_child(close)
	inventory_panel.visible = false
	_build_service_access()
	_build_death_choices()

func _build_service_access() -> void:
	service_access_row = HBoxContainer.new()
	var row := service_access_row
	row.position = Vector2(370, 244)
	row.custom_minimum_size = Vector2(330, 36)
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_add_service_access_button(row, "MERCADO", "shop")
	_add_service_access_button(row, "OFICINA", "crafting")
	_add_service_access_button(row, "CLÍNICA", "clinic")
	_add_service_access_button(row, "ANJO", "angel")
	_add_service_access_button(row, "PASSE", "pass")
	_add_service_access_button(row, "BACKUP", "backups")
	economy_panel = PanelContainer.new()
	economy_panel.name = "EconomyServicesPanel"
	economy_panel.position = Vector2(370, 286)
	economy_panel.custom_minimum_size = Vector2(330, 360)
	economy_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(economy_panel)
	var margin := MarginContainer.new()
	margin.name = "EconomyMargin"
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	economy_panel.add_child(margin)
	economy_scroll = ScrollContainer.new()
	economy_scroll.name = "EconomyScroll"
	economy_scroll.custom_minimum_size = Vector2(300, 330)
	margin.add_child(economy_scroll)
	economy_list = VBoxContainer.new()
	economy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	economy_list.add_theme_constant_override("separation", 6)
	economy_scroll.add_child(economy_list)
	economy_panel.visible = false

func _add_service_access_button(parent: HBoxContainer, caption: String, mode: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_open_economy_panel.bind(mode))
	parent.add_child(button)

func _open_economy_panel(mode: String) -> void:
	economy_mode = mode
	inventory_panel.visible = false
	mission_panel.visible = false
	economy_panel.visible = true
	service_access_row.visible = false
	for child in economy_list.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	heading.add_theme_font_size_override("font_size", 17)
	economy_list.add_child(heading)
	match mode:
		"shop":
			heading.text = "MERCADO NEXO // SUPRIMENTOS E EQUIPAMENTOS"
			for item_id in catalog:
				var item: Dictionary = catalog[item_id]
				if str(item.get("shop_category", "")) == "cafe":
					continue
				_add_service_text("%s — %d créditos\\n%s" % [str(item.get("name", item_id)), int(item.get("price", 0)), str(item.get("description", ""))])
				_add_service_action("COMPRAR " + str(item.get("name", item_id)).to_upper(), _service_buy_item.bind(str(item_id)))
		"cafe":
			heading.text = "CAFÉ DA PRAÇA // CARDÁPIO"
			_add_service_text("CAFÉS, LANCHES E REFEIÇÕES • CONSUMO ADICIONADO AO INVENTÁRIO.")
			for item_id in catalog:
				var item: Dictionary = catalog[item_id]
				if str(item.get("shop_category", "")) != "cafe":
					continue
				_add_service_text("%s — %d créditos\\n%s" % [str(item.get("name", item_id)), int(item.get("price", 0)), str(item.get("description", ""))])
				_add_service_action("PEDIR " + str(item.get("name", item_id)).to_upper(), _service_buy_item.bind(str(item_id)))
		"crafting":
			heading.text = "OFICINA // FABRICAÇÃO"
			for recipe_id in EconomyManager.get_recipes():
				var recipe: Dictionary = EconomyManager.get_recipes()[recipe_id]
				_add_service_text("%s — %d créditos\\n%s" % [str(recipe.get("name", recipe_id)), int(recipe.get("credits", 0)), str(recipe.get("description", ""))])
				_add_service_action("FABRICAR " + str(recipe.get("name", recipe_id)).to_upper(), _service_craft_item.bind(str(recipe_id)))
		"clinic":
			heading.text = "CLÍNICA // DR. ÍCARO"
			_add_service_text("Tratamento completo por 20 créditos. Restaura toda a integridade.")
			_add_service_action("RESTAURAR VIDA — 20 CRÉDITOS", _service_clinic_treatment)
		"angel":
			heading.text = "JOGO DO ANJO // CICLO SEMANAL"
			var angel_snapshot: Dictionary = AngelGameManager.get_snapshot()
			var angel_state: Dictionary = SaveManager.state.get("angel_game", {})
			_add_service_text("Pontos: %d | Ranking local: %dº\\nMeta pessoal: 1.000 | Meta compartilhada simulada: 5.000\\nFichas do Arcanjo: %d\\nSemana: %s" % [int(angel_snapshot.get("points", 0)), int(angel_snapshot.get("rank", 0)), int(angel_snapshot.get("tokens", 0)), str(angel_snapshot.get("week_id", ""))])
			if int(angel_snapshot.get("points", 0)) >= 1000 and not bool(angel_state.get("personal_claimed", false)):
				_add_service_action("RESGATAR META PESSOAL", _claim_angel_reward.bind("personal"))
			if int(angel_snapshot.get("shared_points", 0)) >= 5000 and not bool(angel_state.get("shared_claimed", false)):
				_add_service_action("RESGATAR META COMPARTILHADA", _claim_angel_reward.bind("shared"))
			if int(angel_snapshot.get("points", 0)) >= 300 and not bool(angel_state.get("rank_reward_claimed", false)):
				_add_service_action("RESGATAR PRÊMIO DO RANKING", _claim_angel_reward.bind("ranking"))
			_add_service_action("LOJA EXCLUSIVA DO ANJO", _open_angel_shop)
			_add_service_text("Ranking e meta compartilhada são simulados localmente/offline. O Anjo recebe participantes na boate de Downtown; este painel é um acesso provisório da prévia.")
			var history: Array = angel_snapshot.get("week_history", [])
			for entry in history:
				if entry is Dictionary:
					_add_service_text("Semana %s — %d pontos | posição %d" % [str(entry.get("week", "")), int(entry.get("points", 0)), int(entry.get("rank", 0))])
		"pass":
			heading.text = "PASSE DE TEMPORADA // 50 NÍVEIS"
			var pass_snapshot: Dictionary = PremiumPassManager.get_snapshot()
			var current_level := int(pass_snapshot.get("level", 0))
			var pass_xp := int(pass_snapshot.get("xp", 0))
			var premium_open := bool(pass_snapshot.get("premium_unlocked", false))
			_add_service_text("Temporada %s | Nível %d/50\\nXP: %d/5000 | Próximo nível: %d XP\\nTrilha gratuita resgatada: %d | Premium: %d" % [str(pass_snapshot.get("season_id", "TOBIAS-01")), current_level, pass_xp, int(pass_snapshot.get("xp_to_next", 0)), int(pass_snapshot.get("claimed_free", 0)), int(pass_snapshot.get("claimed_premium", 0))])
			if not premium_open:
				_add_service_text("Desbloqueio Premium único: %d créditos. Sem anúncios, compras externas ou conexão." % int(pass_snapshot.get("premium_unlock_cost", 8000)))
				_add_service_action("DESBLOQUEAR PREMIUM", _unlock_premium_pass)
			else:
				_add_service_text("TRILHA PREMIUM ATIVA — recompensas extras disponíveis.")
			var free_rewards: Array = pass_snapshot.get("available_free", [])
			for reward_level in free_rewards.slice(0, 3):
				_add_service_action("RESGATAR GRATUITA — NÍVEL %d" % int(reward_level), _claim_pass_reward.bind("free", int(reward_level)))
			var premium_rewards: Array = pass_snapshot.get("available_premium", [])
			for reward_level in premium_rewards.slice(0, 3):
				_add_service_action("RESGATAR PREMIUM — NÍVEL %d" % int(reward_level), _claim_pass_reward.bind("premium", int(reward_level)))
			if current_level < 50:
				_add_service_text("Ganhe XP concluindo missões e atividades do Jogo do Anjo. O progresso e os resgates ficam salvos offline.")
			else:
				_add_service_text("NÍVEL MÁXIMO ALCANÇADO. Todas as 50 etapas foram concluídas.")
		"backups":
			heading.text = "BACKUPS LOCAIS // OFFLINE"
			_add_service_text("Cópias locais verificadas. Até 5 backups recentes são mantidos; a rotina automática tenta criar uma cópia a cada 15 minutos durante a sessão.")
			_add_service_action("CRIAR BACKUP AGORA", _create_manual_backup)
			var backup_entries: Array[Dictionary] = BackupManager.list_backups()
			if backup_entries.is_empty():
				_add_service_text("Nenhum backup permanente encontrado ainda.")
			for entry in backup_entries:
				var filename := str(entry.get("filename", ""))
				var stamp := Time.get_datetime_string_from_unix_time(int(entry.get("created_at_unix", 0)), true)
				var size_kb := float(entry.get("size_bytes", 0)) / 1024.0
				_add_service_text("%s | %s | %.1f KB" % [stamp, str(entry.get("reason", "backup")), size_kb])
				_add_service_action("RESTAURAR CÓPIA " + stamp, _request_backup_restore.bind(filename))
			if backup_confirmation == null:
				backup_confirmation = ConfirmationDialog.new()
				backup_confirmation.title = "Restaurar backup"
				backup_confirmation.dialog_text = "O progresso atual será preservado em um novo backup antes da restauração. Deseja continuar?"
				backup_confirmation.confirmed.connect(_confirm_backup_restore)
				add_child(backup_confirmation)
		"angel_shop":
			heading.text = "RECOMPENSAS EXCLUSIVAS // ANJO"
			var tokens := int(SaveManager.state.get("player", {}).get("angel_tokens", 0))
			_add_service_text("Fichas do Arcanjo disponíveis: %d" % tokens)
			_add_service_text("Injetor médico — 8 fichas. Recupera 45 pontos de vida.")
			_add_service_action("RESGATAR INJETOR — 8 FICHAS", _purchase_angel_reward.bind("medkit"))
			_add_service_text("Caixa de componentes — 15 fichas. Contém 100 créditos e 4 sucatas.")
			_add_service_action("RESGATAR CAIXA — 15 FICHAS", _purchase_angel_reward.bind("component_crate"))
			_add_service_action("VOLTAR AO JOGO DO ANJO", _open_economy_panel.bind("angel"))
		"missions":
			heading.text = "RAZOR // QUADRO DE CONTRATOS"
			for mission in MissionManager.get_mission_snapshot():
				var mission_id := str(mission.get("id", ""))
				var status := str(mission.get("status", "locked"))
				var objective_text := ""
				for objective_line in mission.get("objectives", []):
					objective_text += str(objective_line) + "\\n"
				_add_service_text("%s [%s]\\n%s\\n%s" % [str(mission.get("title", mission_id)), status.to_upper(), str(mission.get("description", "")), objective_text])
				if status == "available":
					_add_service_action("ACEITAR " + str(mission.get("title", mission_id)).to_upper(), _board_accept_mission.bind(mission_id))
				elif status == "ready":
					_add_service_action("RESGATAR " + str(mission.get("title", mission_id)).to_upper(), _board_claim_mission.bind(mission_id))
	_add_service_action("FECHAR", _close_economy_panel)

func _add_service_text(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
	economy_list.add_child(label)

func _add_service_action(caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(callback)
	economy_list.add_child(button)

func _close_economy_panel() -> void:
	economy_panel.visible = false
	service_access_row.visible = true
	mission_panel.visible = true

func _service_buy_item(item_id: String) -> void:
	var return_mode := economy_mode
	var success := EconomyManager.buy_item(item_id, 1)
	_refresh_stats()
	if inventory_panel.visible:
		_refresh_inventory()
	_open_economy_panel(return_mode)
	if not success:
		_add_service_text("Compra não realizada: saldo ou item inválido.")

func _service_craft_item(recipe_id: String) -> void:
	var success := EconomyManager.craft_item(recipe_id)
	_refresh_stats()
	if inventory_panel.visible:
		_refresh_inventory()
	_open_economy_panel("crafting")
	if not success:
		_add_service_text("Fabricação não realizada: confira créditos e materiais.")

func _service_clinic_treatment() -> void:
	var success := EconomyManager.clinic_treatment()
	_refresh_stats()
	_open_economy_panel("clinic")
	_add_service_text("Tratamento concluído." if success else "Tratamento indisponível: vida cheia ou créditos insuficientes.")

func _claim_angel_reward(goal: String) -> void:
	var success := AngelGameManager.claim_reward(goal)
	_refresh_stats()
	_open_economy_panel("angel")
	if not success:
		_add_service_text("Meta ainda não concluída ou recompensa já resgatada.")

func _unlock_premium_pass() -> void:
	var success := PremiumPassManager.unlock_premium()
	_refresh_stats()
	_open_economy_panel("pass")
	if not success:
		_add_service_text("Desbloqueio indisponível: são necessários 8.000 créditos e o Premium só pode ser ativado uma vez.")

func _claim_pass_reward(track: String, reward_level: int) -> void:
	var success := PremiumPassManager.claim_reward(track, reward_level)
	_refresh_stats()
	_open_economy_panel("pass")
	if not success:
		_add_service_text("Recompensa indisponível ou já resgatada.")

func _open_angel_shop() -> void:
	_open_economy_panel("angel_shop")

func _purchase_angel_reward(item_id: String) -> void:
	var success := AngelGameManager.purchase_exclusive_reward(item_id)
	_refresh_stats()
	_open_economy_panel("angel_shop")
	if not success:
		_add_service_text("Compra não realizada: fichas insuficientes ou oferta inválida.")

func open_contact(contact_id: String, dialogue_override: String = "") -> void:
	var mode := ""
	match contact_id:
		"maya":
			mode = "shop"
		"dr_icaro":
			mode = "clinic"
		"razor":
			mode = "missions"
		"angel_owner":
			mode = "angel"
		_:
			return
	_open_economy_panel(mode)
	var dialogue := dialogue_override.strip_edges()
	if dialogue.is_empty():
		match contact_id:
			"maya":
				dialogue = "MAYA: Tenho suprimentos e equipamentos. Nada é de graça nesta cidade."
			"dr_icaro":
				dialogue = "DR. ÍCARO: A cidade machuca. Eu conserto pessoas, mas não faço milagres."
			"razor":
				dialogue = "RAZOR: Quer trabalho? Limpe as ruas e prove seu valor."
			"angel_owner":
				dialogue = "O ANJO: Bem-vindo à minha boate. Mostre seu valor no Jogo do Anjo e troque suas fichas por recompensas."
	if not dialogue.is_empty():
		_add_service_text(dialogue)

func _board_accept_mission(mission_id: String) -> void:
	MissionManager.accept_mission(mission_id)
	_refresh_mission_tracker()
	_open_economy_panel("missions")

func _board_claim_mission(mission_id: String) -> void:
	MissionManager.claim_reward(mission_id)
	_refresh_stats()
	_refresh_mission_tracker()
	_open_economy_panel("missions")

func _build_mission_tracker() -> void:
	mission_panel = PanelContainer.new()
	var panel := mission_panel
	panel.name = "MissionTracker"
	panel.position = Vector2(370, 82)
	panel.custom_minimum_size = Vector2(330, 154)
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	margin.add_child(stack)
	mission_title_label = Label.new()
	mission_title_label.text = "CONTRATOS // CAMPANHA"
	mission_title_label.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	mission_title_label.add_theme_font_size_override("font_size", 15)
	stack.add_child(mission_title_label)
	mission_detail_label = Label.new()
	mission_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_detail_label.custom_minimum_size = Vector2(0, 62)
	mission_detail_label.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
	stack.add_child(mission_detail_label)
	mission_accept_button = Button.new()
	mission_accept_button.text = "ACEITAR CONTRATO"
	mission_accept_button.custom_minimum_size = Vector2(0, 32)
	mission_accept_button.pressed.connect(_accept_tracked_mission)
	stack.add_child(mission_accept_button)
	mission_claim_button = Button.new()
	mission_claim_button.text = "RESGATAR RECOMPENSA"
	mission_claim_button.custom_minimum_size = Vector2(0, 32)
	mission_claim_button.pressed.connect(_claim_tracked_mission)
	stack.add_child(mission_claim_button)

func _refresh_mission_tracker() -> void:
	if not is_instance_valid(mission_title_label) or not is_instance_valid(MissionManager):
		return
	var missions: Array[Dictionary] = MissionManager.get_mission_snapshot()
	var selected: Dictionary = {}
	for mission in missions:
		if str(mission.get("status", "")) in ["active", "ready"]:
			selected = mission
			break
	if selected.is_empty():
		for mission in missions:
			if str(mission.get("status", "")) == "available":
				selected = mission
				break
	if selected.is_empty():
		mission_action_id = ""
		mission_action_status = ""
		mission_title_label.text = "CONTRATOS // CAMPANHA"
		mission_detail_label.text = "Nenhum contrato disponível no momento."
		mission_accept_button.visible = false
		mission_claim_button.visible = false
		return
	mission_action_id = str(selected.get("id", ""))
	mission_action_status = str(selected.get("status", ""))
	mission_title_label.text = str(selected.get("title", "Contrato"))
	var details := str(selected.get("description", ""))
	for objective in selected.get("objectives", []):
		details += "\n" + str(objective)
	if mission_action_status == "ready":
		details += "\nOBJETIVO CONCLUÍDO — recompensa disponível."
	mission_detail_label.text = details
	mission_accept_button.visible = mission_action_status == "available"
	mission_claim_button.visible = mission_action_status == "ready"
	mission_claim_button.disabled = mission_action_status != "ready"

func _accept_tracked_mission() -> void:
	if mission_action_status == "available" and MissionManager.accept_mission(mission_action_id):
		_refresh_mission_tracker()

func _claim_tracked_mission() -> void:
	if mission_action_status == "ready" and MissionManager.claim_reward(mission_action_id):
		_refresh_stats()
		_refresh_mission_tracker()

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.035, 0.065, 0.94)
	style.border_color = Color(0.12, 0.62, 0.78, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	return style

func show_damage_feedback(amount: int) -> void:
	# Um pulso vermelho discreto confirma que o protagonista recebeu dano.
	if amount <= 0 or not is_instance_valid(damage_flash):
		return
	if is_instance_valid(damage_flash_tween) and damage_flash_tween.is_running():
		damage_flash_tween.kill()
	damage_flash.color = Color(0.95, 0.04, 0.08, minf(0.24, 0.08 + float(amount) * 0.006))
	damage_flash_tween = create_tween()
	damage_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _refresh_stats() -> void:
	var player: Dictionary = SaveManager.state.get("player", {})
	var hp := int(player.get("hp", 100))
	var max_hp := maxi(1, int(player.get("max_hp", 100)))
	hp_label.text = "INTEGRIDADE  %d / %d" % [hp, max_hp]
	hp_bar.max_value = max_hp
	hp_bar.value = clampi(hp, 0, max_hp)
	var level := int(player.get("level", 1))
	var xp := int(player.get("experience", 0))
	progression_label.text = "NÍVEL %d  •  XP %d / %d" % [level, xp, level * 100]
	currency_label.text = "¢ %d     H %d     FICHAS %d" % [int(player.get("credits", 0)), int(player.get("hypercoins", 0)), int(player.get("angel_tokens", 0))]
	var player_node := get_tree().get_first_node_in_group("player") as Node3D
	if is_instance_valid(player_node):
		zone_label.text = "LOCALIZAÇÃO  //  " + get_region_name(player_node.global_position)

func get_region_name(position: Vector3) -> String:
	if Vector2(position.x, position.z).length() < 18.0:
		return "CENTRO"
	if absf(position.z) > absf(position.x):
		return "ZONA NORTE" if position.z < 0.0 else "ZONA SUL"
	return "ZONA LESTE" if position.x > 0.0 else "ZONA OESTE"

func _toggle_inventory() -> void:
	inventory_panel.visible = not inventory_panel.visible
	if inventory_panel.visible:
		economy_panel.visible = false
		service_access_row.visible = false
		mission_panel.visible = false
		_refresh_inventory()
	else:
		service_access_row.visible = true
		mission_panel.visible = true

func _refresh_inventory() -> void:
	for child in inventory_list.get_children():
		child.queue_free()
	var player: Dictionary = SaveManager.state.get("player", {})
	var weapon := str(player.get("equipped_weapon", "pistol_mk1"))
	var damage := int(player.get("weapon_damage", 28))
	var armor := int(player.get("armor_level", 0))
	var armor_name := str(player.get("equipped_armor", "nenhuma"))
	_add_inventory_label("ARMA: %s  •  DANO %d" % [weapon, damage])
	_add_inventory_label("BLINDAGEM: %s  •  PROTEÇÃO %d" % [armor_name, armor])
	var inventory: Array = player.get("inventory", [])
	if inventory.is_empty():
		_add_inventory_label("Nenhum item no inventário.")
	for item in inventory:
		if not item is Dictionary:
			continue
		var item_id := str(item.get("id", ""))
		var quantity := int(item.get("quantity", 0))
		var item_data: Dictionary = catalog.get(item_id, {})
		var item_name := str(item_data.get("name", item_id))
		var category := str(item_data.get("category", ""))
		_add_inventory_label("%s  x%d" % [item_name, quantity])
		if category == "consumable" and int(item_data.get("heal_amount", 0)) > 0:
			_add_inventory_button("USAR " + item_name.to_upper(), _use_consumable.bind(item_id))
		elif category == "weapon" and int(item_data.get("weapon_damage", 0)) > 0:
			_add_inventory_button("EQUIPAR " + item_name.to_upper(), _equip_inventory_item.bind(item_id))
		elif category == "equipment" and int(item_data.get("armor_level", 0)) > 0:
			_add_inventory_button("INSTALAR " + item_name.to_upper(), _equip_inventory_item.bind(item_id))

func _add_inventory_label(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98))
	inventory_list.add_child(label)

func _add_inventory_button(value: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(callback)
	inventory_list.add_child(button)

func _use_consumable(item_id: String) -> void:
	if not EquipmentManager.use_consumable(item_id):
		_add_inventory_label("Não foi possível usar este item.")
		return
	_refresh_inventory()
	_refresh_stats()

func _equip_inventory_item(item_id: String) -> void:
	if not EquipmentManager.equip_item(item_id):
		_add_inventory_label("Não foi possível equipar este item.")
		return
	_refresh_inventory()
	_refresh_stats()

func _create_manual_backup() -> void:
	var success := BackupManager.create_backup("manual")
	_open_economy_panel("backups")
	_add_service_text("Backup criado e verificado." if success else "Falha ao criar backup: " + BackupManager.last_error)

func _request_backup_restore(filename: String) -> void:
	selected_backup_filename = filename
	if backup_confirmation != null:
		backup_confirmation.popup_centered()

func _confirm_backup_restore() -> void:
	var success := BackupManager.restore_backup(selected_backup_filename)
	selected_backup_filename = ""
	_refresh_stats()
	_open_economy_panel("backups")
	_add_service_text("Backup restaurado com sucesso." if success else "Restauração cancelada: " + BackupManager.last_error)


func _build_death_choices() -> void:
	var overlay := ColorRect.new()
	overlay.name = "DeathOverlay"
	overlay.color = Color(0.005, 0.008, 0.018, 0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	death_panel = PanelContainer.new()
	death_panel.custom_minimum_size = Vector2(320, 250)
	death_panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(death_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	death_panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)
	var title := Label.new()
	title.text = "SINAL VITAL PERDIDO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34))
	stack.add_child(title)
	death_description = Label.new()
	death_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(death_description)
	var home_button := Button.new()
	home_button.text = "VOLTAR PARA CASA — GRATUITO"
	home_button.custom_minimum_size = Vector2(0, 44)
	home_button.pressed.connect(_choose_return_home)
	stack.add_child(home_button)
	death_revive_button = Button.new()
	death_revive_button.text = "REVIVER AQUI — 2 HYPERCOINS"
	death_revive_button.custom_minimum_size = Vector2(0, 44)
	death_revive_button.pressed.connect(_choose_revive_here)
	stack.add_child(death_revive_button)
	death_panel.visible = false
	overlay.visible = false

func open_death_choices(player: Node3D) -> void:
	death_player = player
	var balance := int(SaveManager.state.get("player", {}).get("hypercoins", 0))
	death_description.text = "Você foi derrotado. Escolha onde continuar.\nHypercoins disponíveis: %d" % balance
	death_revive_button.disabled = balance < 2
	death_revive_button.tooltip_text = "São necessárias 2 Hypercoins." if balance < 2 else "Pague 2 Hypercoins para voltar ao local da derrota."
	death_panel.get_parent().get_parent().visible = true
	death_panel.visible = true

func _close_death_choices() -> void:
	death_panel.visible = false
	death_panel.get_parent().get_parent().visible = false

func _choose_return_home() -> void:
	if is_instance_valid(death_player) and death_player.has_method("return_home_after_death"):
		if death_player.call("return_home_after_death"):
			_close_death_choices()
		else:
			death_description.text = "Não foi possível salvar o retorno. Tente novamente."

func _choose_revive_here() -> void:
	if is_instance_valid(death_player) and death_player.has_method("revive_at_death"):
		if death_player.call("revive_at_death"):
			_close_death_choices()
			_refresh_stats()
		else:
			death_description.text = "Reviver indisponível: são necessárias 2 Hypercoins e um salvamento válido."
