extends Node2D

# Cyberika: Tobias City — núcleo RPG 0.9.3 — Jogo do Anjo e Mod Menu
const TILE_W := 96.0
const TILE_H := 48.0
const MAP_W := 22
const MAP_H := 22
const PLAYER_SPEED := 5.2
const ATTACK_RANGE := 1.75
const SAVE_PATH := "user://tobias_city_save.json"

var player_grid := Vector2(11.0, 11.0)
var district_id := "centro"
var interior_id := ""
var outdoor_return_position := Vector2(11.0, 11.0)
var interior_rewards := {"nexus":false, "market":false, "clinic":false, "club":false, "plant":false, "scrapyard":false, "foundry":false, "depot":false, "warehouse":false, "docks":false, "shipyard":false, "blackmarket":false}
var district_kills := {"centro":0, "industrial":0, "porto":0}
var district_contract_claimed := {"centro":false, "industrial":false, "porto":false}
var district_names := {"centro":"CENTRO NEON", "industrial":"ZONA INDUSTRIAL", "porto":"PORTO DAS SOMBRAS"}
var player_facing := Vector2.DOWN
var joystick_vector := Vector2.ZERO
var hp := 100
var max_hp := 100
var credits := 250
var hypercoins := 0
var archangel_tokens := 0
var angel_points := 0
var angel_shared_points := 0
var angel_personal_claimed := false
var angel_shared_claimed := false
var angel_week_id := ""
var angel_week_history: Array[Dictionary] = []
var angel_rank_reward_claimed := false
var searched_spots: Array[String] = []
var mod_assist_enabled := true
var mod_menu_open := false
var xp := 0
var player_level := 1
var kills := 0
var razor_reward_claimed := false
var attack_cooldown := 0.0
var attack_flash := 0.0
var hit_flash := 0.0
var enemies: Array[Dictionary] = []
var loot: Array[Dictionary] = []
var message := "Bem-vindo a Tobias City"
var message_timer := 4.0
var mission_complete := false
var hud: CanvasLayer
var top_label: Label
var mission_label: Label
var message_label: Label
var joystick: Control
var attack_button: Button
var save_button: Button
var load_button: Button
var interact_button: Button
var mod_button: Button
var elapsed := 0.0
var autosave_timer := 60.0
var inventory: Array[Dictionary] = [
	{"id":"medkit","name":"Injetor médico","qty":2,"description":"Recupera 45 pontos de vida."},
	{"id":"scrap","name":"Sucata eletrônica","qty":3,"description":"Material para fabricação futura."}
]
var equipped_weapon := "pistol_mk1"
var weapon_damage := 28
var armor_level := 0
var panel: PanelContainer
var panel_list: VBoxContainer
var item_catalog := {
	"medkit":{"name":"Injetor médico","price":65,"description":"Recupera 45 pontos de vida."},
	"ammo_cell":{"name":"Célula de energia","price":40,"description":"Componente tecnológico."},
	"armor_patch":{"name":"Placa balística","price":180,"description":"Proteção corporal básica."},
	"scrap":{"name":"Sucata eletrônica","price":25,"description":"Peças para fabricação."},
	"pistol_mk2":{"name":"Pistola Víbora MK-II","price":520,"description":"Arma melhorada. Dano: 42."}
}
var npc_data := [
	{"name":"MAYA // MERCADO","line":"Tenho suprimentos e equipamentos. Nada é de graça nesta cidade.","pos":Vector2(17.2, 6.0),"color":Color("f2bd65")},
	{"name":"DR. ÍCARO // CLÍNICA","line":"A cidade machuca. Eu conserto pessoas, mas não faço milagres.","pos":Vector2(7.2, 16.0),"color":Color("75e6c1")},
	{"name":"RAZOR // CLUBE VÉRTICE","line":"Quer trabalho? Limpe as ruas e prove seu valor.","pos":Vector2(17.2, 16.0),"color":Color("d68cff")}
]

func _ready() -> void:
	_spawn_initial_enemies()
	_load_game(false)
	_reset_angel_week_if_needed()
	_save_game(false)
	_build_hud()
	_set_message("Contrato: elimine 3 saqueadores no Centro Neon. O Mod Menu fica disponível no botão flutuante.", 5.0)
	queue_redraw()

func _notification(what: int) -> void:
	# Garante um salvamento extra ao encerrar em plataformas que enviam este evento.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game(false)

func _process(delta: float) -> void:
	elapsed += delta
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move := keyboard if keyboard.length() > 0.05 else joystick_vector
	if is_instance_valid(panel):
		move = Vector2.ZERO
	if move.length() > 1.0:
		move = move.normalized()
	if move.length() > 0.05:
		player_facing = move.normalized()
		var movement := Vector2(move.x + move.y, move.y - move.x) * PLAYER_SPEED * delta
		var candidate_x := player_grid + Vector2(movement.x, 0.0)
		var candidate_y := player_grid + Vector2(0.0, movement.y)
		if _can_move_to(candidate_x):
			player_grid.x = clampf(candidate_x.x, 1.0, MAP_W - 2.0)
		if _can_move_to(candidate_y):
			player_grid.y = clampf(candidate_y.y, 1.0, MAP_H - 2.0)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_flash = maxf(0.0, attack_flash - delta * 2.8)
	hit_flash = maxf(0.0, hit_flash - delta * 2.0)
	message_timer = maxf(0.0, message_timer - delta)
	if interior_id == "":
		_update_enemies(delta)
		_collect_loot()
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		_save_game(false)
		autosave_timer = 60.0
	if Input.is_action_just_pressed("attack"):
		_attack()
	_update_hud()
	queue_redraw()

func _spawn_initial_enemies() -> void:
	enemies.clear()
	var roster := [
		{"pos":Vector2(8,8),"name":"SAQUEADOR","hp":55,"speed":1.15,"attack":8},
		{"pos":Vector2(14,9),"name":"CORREDOR","hp":38,"speed":1.75,"attack":6},
		{"pos":Vector2(8,14),"name":"BRUTAMONTES","hp":105,"speed":0.72,"attack":15},
		{"pos":Vector2(14,14),"name":"SAQUEADOR","hp":55,"speed":1.25,"attack":8},
		{"pos":Vector2(18,11),"name":"CORREDOR","hp":38,"speed":1.65,"attack":6},
		{"pos":Vector2(11,5),"name":"SAQUEADOR","hp":55,"speed":1.10,"attack":8}
	]
	if district_id == "industrial":
		roster = [
		{"pos":Vector2(5,7),"name":"CATADOR","hp":65,"speed":0.95,"attack":10},
		{"pos":Vector2(15,6),"name":"DRONE HOSTIL","hp":45,"speed":1.45,"attack":7},
		{"pos":Vector2(8,15),"name":"CAPATAZ","hp":125,"speed":0.68,"attack":17},
		{"pos":Vector2(17,15),"name":"CATADOR","hp":65,"speed":1.0,"attack":10}
		]
	elif district_id == "porto":
		roster = [
		{"pos":Vector2(5,6),"name":"PIRATA URBANO","hp":72,"speed":1.05,"attack":11},
		{"pos":Vector2(15,7),"name":"BATEDOR","hp":42,"speed":1.8,"attack":7},
		{"pos":Vector2(8,15),"name":"BRUTAMONTES DO CAIS","hp":118,"speed":0.75,"attack":16},
		{"pos":Vector2(17,15),"name":"PIRATA URBANO","hp":72,"speed":1.1,"attack":11}
		]
	for i in range(roster.size()):
		var data: Dictionary = roster[i]
		enemies.append({"pos":data.pos,"hp":data.hp,"max_hp":data.hp,"speed":data.speed,"attack":data.attack,"cooldown":0.4+i*0.2,"alive":true,"name":data.name})

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if not bool(e.alive):
			continue
		var to_player: Vector2 = player_grid - e.pos
		var distance := to_player.length()
		e.cooldown = maxf(0.0, float(e.cooldown) - delta)
		if distance > 1.05 and distance < 10.0:
			var direction := to_player.normalized()
			var candidate: Vector2 = e.pos + direction * float(e.speed) * delta
			candidate.x = clampf(candidate.x, 1.0, MAP_W - 2.0)
			candidate.y = clampf(candidate.y, 1.0, MAP_H - 2.0)
			if _can_move_to(candidate) and candidate.distance_to(player_grid) > 0.72:
				e.pos = candidate
		elif distance <= 1.05 and float(e.cooldown) <= 0.0:
			hp = maxi(0, hp - maxi(1, int(e.attack) - armor_level))
			e.cooldown = 1.25
			hit_flash = 0.8
			_set_message("Você recebeu dano! Afaste-se dos inimigos.", 1.8)
			if hp <= 0:
				_player_defeated()
		enemies[i] = e

func _attack() -> void:
	if attack_cooldown > 0.0:
		return
	attack_cooldown = 0.48
	attack_flash = 1.0
	var target_index := -1
	var best_distance := ATTACK_RANGE
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if not bool(e.alive):
			continue
		var offset: Vector2 = e.pos - player_grid
		var distance := offset.length()
		if distance < best_distance and (distance < 0.7 or player_facing.dot(offset.normalized()) > 0.15):
			best_distance = distance
			target_index = i
	if target_index == -1:
		_set_message("Nenhum inimigo ao alcance. Aproxime-se.", 1.2)
		return
	var enemy: Dictionary = enemies[target_index]
	enemy.hp = int(enemy.hp) - weapon_damage
	if int(enemy.hp) <= 0:
		enemy.alive = false
		district_kills[district_id] = int(district_kills.get(district_id, 0)) + 1
		if district_id == "centro" and str(enemy.name) == "SAQUEADOR":
			kills += 1
		_add_angel_points(25, "eliminação: " + str(enemy.name))
		xp += 35
		credits += 45
		loot.append({"pos": enemy.pos, "credits": 20, "scrap": 1, "life": 18.0})
		_set_message("Inimigo derrotado: +35 XP, +45 créditos.", 2.2)
		if district_id == "centro" and kills >= 3 and not mission_complete:
			mission_complete = true
			credits += 300
			xp += 100
			_set_message("CONTRATO CONCLUÍDO! Recompensa: 300 créditos e 100 XP.", 5.0)
	else:
		_set_message("Acerto! O inimigo ainda está de pé.", 1.0)
	while xp >= player_level * 100 and player_level < 999:
		xp -= player_level * 100
		player_level += 1
		max_hp += 10
		hp = max_hp
		_set_message("NÍVEL %d! Vida máxima aumentada." % player_level, 3.0)
	enemies[target_index] = enemy
	# Persiste imediatamente abates, XP e recompensas para evitar perda ao fechar o app.
	if not bool(enemy.alive):
		_save_game(false)

func _collect_loot() -> void:
	for i in range(loot.size() - 1, -1, -1):
		var item: Dictionary = loot[i]
		item.life = float(item.life) - get_process_delta_time()
		if player_grid.distance_to(item.pos) < 0.8:
			credits += int(item.get("credits", 0))
			var scrap_found := int(item.get("scrap", 0))
			if scrap_found > 0:
				_add_item("scrap", scrap_found)
			_set_message("Coletou +%d créditos e +%d sucata." % [int(item.get("credits", 0)), scrap_found], 1.8)
			loot.remove_at(i)
			_save_game(false)
		elif float(item.life) <= 0.0:
			loot.remove_at(i)
		else:
			loot[i] = item

func _player_defeated() -> void:
	hp = max_hp
	player_grid = Vector2(11, 11)
	credits = maxi(0, credits - 50)
	_set_message("Você foi derrubado. Recuperado na clínica: -50 créditos.", 4.0)

func _set_message(value: String, duration: float = 2.5) -> void:
	message = value
	message_timer = duration

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	top_label = Label.new()
	top_label.position = Vector2(22, 14)
	top_label.add_theme_font_size_override("font_size", 19)
	top_label.add_theme_color_override("font_color", Color("9cf7ff"))
	hud.add_child(top_label)
	mission_label = Label.new()
	mission_label.position = Vector2(22, 83)
	mission_label.add_theme_font_size_override("font_size", 15)
	mission_label.add_theme_color_override("font_color", Color("ffe29a"))
	hud.add_child(mission_label)
	message_label = Label.new()
	message_label.position = Vector2(22, 125)
	message_label.size = Vector2(700, 54)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", Color("ffffff"))
	hud.add_child(message_label)
	joystick = Control.new()
	joystick.set_script(load("res://scripts/touch_joystick.gd"))
	joystick.position = Vector2(30, get_viewport_rect().size.y - 210)
	joystick.size = Vector2(180, 180)
	hud.add_child(joystick)
	attack_button = Button.new()
	attack_button.text = "ATACAR"
	attack_button.position = Vector2(get_viewport_rect().size.x - 155, get_viewport_rect().size.y - 115)
	attack_button.size = Vector2(125, 70)
	attack_button.pressed.connect(_attack)
	hud.add_child(attack_button)
	interact_button = Button.new()
	interact_button.text = "INTERAGIR"
	interact_button.position = Vector2(get_viewport_rect().size.x - 155, get_viewport_rect().size.y - 190)
	interact_button.size = Vector2(125, 58)
	interact_button.pressed.connect(_interact_nearby)
	hud.add_child(interact_button)
	mod_button = Button.new()
	mod_button.text = "MOD"
	mod_button.position = Vector2(get_viewport_rect().size.x - 112, 72)
	mod_button.size = Vector2(90, 48)
	mod_button.z_index = 20
	mod_button.add_theme_color_override("font_color", Color("ff9bd2"))
	mod_button.pressed.connect(_toggle_mod_menu)
	hud.add_child(mod_button)
	save_button = Button.new()
	save_button.text = "SALVAR"
	save_button.position = Vector2(get_viewport_rect().size.x - 112, 18)
	save_button.size = Vector2(90, 42)
	save_button.pressed.connect(_save_game)
	hud.add_child(save_button)
	load_button = Button.new()
	load_button.text = "CARREGAR"
	load_button.position = Vector2(get_viewport_rect().size.x - 215, 18)
	load_button.size = Vector2(90, 42)
	load_button.pressed.connect(_load_game)
	hud.add_child(load_button)
	var district_button := Button.new()
	district_button.text = "DISTRITOS"
	district_button.position = Vector2(642, 190)
	district_button.size = Vector2(112, 44)
	district_button.pressed.connect(_open_districts)
	hud.add_child(district_button)
	var inv_button := Button.new()
	inv_button.text = "MOCHILA"
	inv_button.position = Vector2(22, 190)
	inv_button.size = Vector2(112, 44)
	inv_button.pressed.connect(_open_inventory)
	hud.add_child(inv_button)
	var shop_button := Button.new()
	shop_button.text = "MERCADO"
	shop_button.position = Vector2(142, 190)
	shop_button.size = Vector2(112, 44)
	shop_button.pressed.connect(_open_shop)
	hud.add_child(shop_button)
	var contact_button := Button.new()
	contact_button.text = "CONTATOS"
	contact_button.position = Vector2(262, 190)
	contact_button.size = Vector2(112, 44)
	contact_button.pressed.connect(_open_contacts)
	hud.add_child(contact_button)
	var quest_button := Button.new()
	quest_button.text = "MISSÕES"
	quest_button.position = Vector2(382, 190)
	quest_button.size = Vector2(112, 44)
	quest_button.pressed.connect(_open_missions)
	hud.add_child(quest_button)
	var craft_button := Button.new()
	craft_button.text = "FABRICAÇÃO"
	craft_button.position = Vector2(502, 190)
	craft_button.size = Vector2(132, 44)
	craft_button.pressed.connect(_open_crafting)
	hud.add_child(craft_button)
	_update_hud()

func _update_hud() -> void:
	if not is_instance_valid(top_label):
		return
	top_label.text = "TOBIAS CITY  //  %s%s\nVIDA %d/%d   ¢ %d   HYPER %d   FICHAS %d   NV %d XP %d" % [str(district_names.get(district_id, "DISTRITO")), " // " + _interior_title() if interior_id != "" else "", hp, max_hp, credits, hypercoins, archangel_tokens, player_level, xp]
	mission_label.text = "CONTRATO: %s   |   ABATES %d/3" % ["CONCLUÍDO" if mission_complete else "LIMPEZA DOS SAQUEADORES", mini(kills, 3)]
	message_label.text = message if message_timer > 0.0 else ""

func _can_move_to(candidate: Vector2) -> bool:
	var bounded := Vector2(clampf(candidate.x, 1.0, MAP_W - 2.0), clampf(candidate.y, 1.0, MAP_H - 2.0))
	if interior_id != "":
		return bounded.x >= 5.0 and bounded.x <= MAP_W - 5.0 and bounded.y >= 5.0 and bounded.y <= MAP_H - 5.0
	var building_centers: Array[Vector2] = _building_centers_for_district()
	for center_pos in building_centers:
		if bounded.distance_to(center_pos) < 1.15:
			return false
	if district_id == "centro":
		for npc in npc_data:
			if bounded.distance_to(npc.pos) < 0.48:
				return false
	return true

func _interact_nearby() -> void:
	if interior_id != "":
		_interact_interior()
		return
	if _try_search_nearby():
		return
	var building := _nearest_building_entry()
	if not building.is_empty():
		_enter_interior(str(building.id))
		return
	if district_id != "centro":
		_set_message("Não há contatos conhecidos neste distrito ainda. Procure contentores e lixeiras para pontuar no Jogo do Anjo.", 2.5)
		return
	var nearest_index := -1
	var nearest_distance := 2.0
	for i in range(npc_data.size()):
		var npc: Dictionary = npc_data[i]
		var distance: float = player_grid.distance_to(npc.pos)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = i
	if nearest_index < 0:
		_set_message("Nenhum contato por perto. Aproxime-se de um personagem.", 2.5)
		return
	var npc_name := str(npc_data[nearest_index].name)
	_talk_npc(npc_name)
	_make_panel("CONTATO // " + npc_name)
	_panel_text(str(npc_data[nearest_index].line), Color("eaf7ff"))
	if npc_name.begins_with("MAYA"):
		_panel_button("ABRIR MERCADO", _open_shop)
	elif npc_name.begins_with("DR. ÍCARO"):
		_panel_text("Tratamento completo disponível por 30 créditos.", Color("75e6c1"))
		_panel_button("RESTAURAR VIDA — 30 CRÉDITOS", _heal_at_clinic)
	elif npc_name.begins_with("RAZOR"):
		_panel_text("Contratos e recompensas para quem sobrevive às ruas.", Color("d68cff"))
		_panel_button("VER CONTRATOS", _open_missions)

func set_joystick(value: Vector2) -> void:
	joystick_vector = value

func _save_game(show_message: bool = true) -> void:
	var data := {"hp": hp, "max_hp": max_hp, "credits": credits, "hypercoins": hypercoins, "archangel_tokens": archangel_tokens, "angel_points": angel_points, "angel_shared_points": angel_shared_points, "angel_personal_claimed": angel_personal_claimed, "angel_shared_claimed": angel_shared_claimed, "angel_week_id": angel_week_id, "angel_week_history": angel_week_history, "save_schema_version": 2, "angel_rank_reward_claimed": angel_rank_reward_claimed, "searched_spots": searched_spots, "mod_assist_enabled": mod_assist_enabled, "xp": xp, "level": player_level, "kills": kills, "mission_complete": mission_complete, "razor_reward_claimed": razor_reward_claimed, "player_x": player_grid.x, "player_y": player_grid.y, "district_id": district_id, "interior_id": interior_id, "outdoor_x": outdoor_return_position.x, "outdoor_y": outdoor_return_position.y, "interior_rewards": interior_rewards, "district_kills": district_kills, "district_contract_claimed": district_contract_claimed, "inventory": inventory, "equipped_weapon": equipped_weapon, "armor_level": armor_level}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_set_message("Falha ao salvar o progresso.", 2.0)
		return
	file.store_string(JSON.stringify(data))
	file.close()
	if show_message:
		_set_message("Progresso salvo neste dispositivo.", 2.0)

func _load_game(show_message: bool = true) -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	max_hp = clampi(int(parsed.get("max_hp", max_hp)), 1, 9999)
	hp = clampi(int(parsed.get("hp", hp)), 0, max_hp)
	credits = maxi(0, int(parsed.get("credits", credits)))
	hypercoins = maxi(0, int(parsed.get("hypercoins", hypercoins)))
	archangel_tokens = maxi(0, int(parsed.get("archangel_tokens", archangel_tokens)))
	angel_points = int(parsed.get("angel_points", angel_points))
	angel_shared_points = int(parsed.get("angel_shared_points", angel_shared_points))
	angel_personal_claimed = bool(parsed.get("angel_personal_claimed", angel_personal_claimed))
	angel_shared_claimed = bool(parsed.get("angel_shared_claimed", angel_shared_claimed))
	angel_week_id = str(parsed.get("angel_week_id", angel_week_id))
	var saved_week_history = parsed.get("angel_week_history", [])
	if typeof(saved_week_history) == TYPE_ARRAY:
		angel_week_history.clear()
		for week_entry in saved_week_history:
			if typeof(week_entry) == TYPE_DICTIONARY: angel_week_history.append(week_entry)
	angel_rank_reward_claimed = bool(parsed.get("angel_rank_reward_claimed", angel_rank_reward_claimed))
	var saved_spots = parsed.get("searched_spots", [])
	if typeof(saved_spots) == TYPE_ARRAY:
		searched_spots.clear()
		for spot in saved_spots: searched_spots.append(str(spot))
	mod_assist_enabled = bool(parsed.get("mod_assist_enabled", mod_assist_enabled))
	xp = clampi(int(parsed.get("xp", xp)), 0, 999999)
	player_level = clampi(int(parsed.get("level", player_level)), 1, 999)
	kills = clampi(int(parsed.get("kills", kills)), 0, 1000000)
	mission_complete = bool(parsed.get("mission_complete", mission_complete))
	razor_reward_claimed = bool(parsed.get("razor_reward_claimed", razor_reward_claimed))
	district_id = str(parsed.get("district_id", district_id))
	interior_id = str(parsed.get("interior_id", interior_id))
	if typeof(parsed.get("interior_rewards", null)) == TYPE_DICTIONARY:
		interior_rewards = parsed.get("interior_rewards")
	if typeof(parsed.get("district_kills", null)) == TYPE_DICTIONARY:
		district_kills = parsed.get("district_kills")
	if typeof(parsed.get("district_contract_claimed", null)) == TYPE_DICTIONARY:
		district_contract_claimed = parsed.get("district_contract_claimed")
	outdoor_return_position = Vector2(
		clampf(float(parsed.get("outdoor_x", 11.0)), 1.0, MAP_W - 2.0),
		clampf(float(parsed.get("outdoor_y", 11.0)), 1.0, MAP_H - 2.0)
	)
	if not district_names.has(district_id):
		district_id = "centro"
	player_grid = Vector2(
		clampf(float(parsed.get("player_x", player_grid.x)), 1.0, MAP_W - 2.0),
		clampf(float(parsed.get("player_y", player_grid.y)), 1.0, MAP_H - 2.0)
	)
	if interior_id != "" and not interior_rewards.has(interior_id):
		interior_id = ""
	_spawn_initial_enemies()
	var saved_inventory = parsed.get("inventory", null)
	if typeof(saved_inventory) == TYPE_ARRAY:
		inventory.clear()
		for entry in saved_inventory:
			if typeof(entry) == TYPE_DICTIONARY:
				inventory.append(entry)
	equipped_weapon = str(parsed.get("equipped_weapon", equipped_weapon))
	weapon_damage = 42 if equipped_weapon == "pistol_mk2" else 28
	armor_level = clampi(int(parsed.get("armor_level", armor_level)), 0, 90)
	if show_message:
		_set_message("Progresso carregado.", 2.0)


func _building_centers_for_district() -> Array[Vector2]:
	match district_id:
		"industrial":
			return [Vector2(5,5), Vector2(16,5), Vector2(6,16), Vector2(16,16)]
		"porto":
			return [Vector2(5,5), Vector2(16,6), Vector2(6,16), Vector2(16,16)]
		_:
			return [Vector2(5,5), Vector2(16,6), Vector2(6,16), Vector2(16,16)]

func _open_districts() -> void:
	_make_panel("MAPA // DISTRITOS CONECTADOS")
	_panel_text("Escolha uma região para viajar. O progresso é salvo ao trocar de distrito.")
	_panel_button("CENTRO NEON — Comércio e contratos", _travel_to_district.bind("centro"))
	_panel_button("ZONA INDUSTRIAL — Fábricas e sucateiros", _travel_to_district.bind("industrial"))
	_panel_button("PORTO DAS SOMBRAS — Cais e contrabandistas", _travel_to_district.bind("porto"))

func _travel_to_district(target: String) -> void:
	if not district_names.has(target):
		return
	district_id = target
	interior_id = ""
	player_grid = Vector2(11, 11)
	joystick_vector = Vector2.ZERO
	_spawn_initial_enemies()
	_close_panel()
	_set_message("Você chegou a %s." % str(district_names[target]), 3.0)
	_save_game(false)
	_update_hud()
	queue_redraw()


func _building_entries() -> Array[Dictionary]:
	match district_id:
		"industrial":
			return [
				{"id":"plant","name":"USINA 09","pos":Vector2(5,5)}, {"id":"scrapyard","name":"FERRO-VELHO","pos":Vector2(16,5)},
				{"id":"foundry","name":"FUNDIÇÃO","pos":Vector2(6,16)}, {"id":"depot","name":"DEPÓSITO","pos":Vector2(16,16)}]
		"porto":
			return [
				{"id":"warehouse","name":"ARMAZÉM 12","pos":Vector2(5,5)}, {"id":"docks","name":"DOCAS","pos":Vector2(16,6)},
				{"id":"shipyard","name":"ESTALEIRO","pos":Vector2(6,16)}, {"id":"blackmarket","name":"MERCADO NEGRO","pos":Vector2(16,16)}]
		_:
			return [
				{"id":"nexus","name":"TORRE NEXUS","pos":Vector2(5,5)}, {"id":"market","name":"MERCADO","pos":Vector2(16,6)},
				{"id":"clinic","name":"CLÍNICA","pos":Vector2(6,16)}, {"id":"club","name":"BOATE DO ANJO","pos":Vector2(16,16)}]

func _nearest_building_entry() -> Dictionary:
	var nearest: Dictionary = {}
	var best := 1.75
	for building in _building_entries():
		var door: Vector2 = building.pos + Vector2(0, 1.8)
		var distance := player_grid.distance_to(door)
		if distance < best:
			best = distance
			nearest = building
	return nearest

func _enter_interior(building_id: String) -> void:
	outdoor_return_position = player_grid
	interior_id = building_id
	player_grid = Vector2(11, 11)
	joystick_vector = Vector2.ZERO
	_set_message("Você entrou em: %s. Use INTERAGIR para examinar o terminal ou sair." % _interior_title(), 4.0)
	_save_game(false)
	_update_hud()
	queue_redraw()

func _exit_interior() -> void:
	interior_id = ""
	player_grid = outdoor_return_position
	joystick_vector = Vector2.ZERO
	_set_message("Você voltou às ruas de %s." % str(district_names[district_id]), 2.5)
	_save_game(false)
	_update_hud()
	queue_redraw()

func _interior_title() -> String:
	for building in _building_entries():
		if str(building.id) == interior_id:
			return str(building.name)
	return "INTERIOR DESCONHECIDO"

func _interact_interior() -> void:
	if interior_id == "club":
		_make_panel("BOATE DO ANJO // DOWNTOWN")
		_panel_text("O Anjo é o proprietário da boate. Ele recebe os participantes do desafio semanal.")
		_panel_button("FALAR COM O ANJO — JOGO DO ANJO", _open_angel_game)
		_panel_button("SAIR PARA A RUA", _exit_interior)
		return
	if player_grid.distance_to(Vector2(13, 11)) <= 2.2:
		_make_panel("TERMINAL // " + _interior_title())
		_panel_text("Terminal local. Há um pacote de suprimentos deixado para trabalhadores e moradores.")
		if not bool(interior_rewards.get(interior_id, false)):
			_panel_button("RESGATAR PACOTE DE SUPRIMENTOS", _claim_interior_reward)
		else:
			_panel_text("Este pacote já foi resgatado neste dispositivo.", Color("ffe29a"))
		_panel_button("SAIR PARA A RUA", _exit_interior)
	else:
		_make_panel("INTERIOR // " + _interior_title())
		_panel_text("Explore a sala. O terminal de suprimentos fica próximo ao centro, à direita.")
		_panel_button("SAIR PARA A RUA", _exit_interior)

func _claim_interior_reward() -> void:
	if bool(interior_rewards.get(interior_id, false)):
		return
	interior_rewards[interior_id] = true
	credits += 35
	_add_item("scrap", 2)
	if interior_id in ["clinic", "market", "warehouse"]:
		_add_item("medkit", 1)
	_set_message("Pacote resgatado: +35 créditos, +2 sucatas e suprimento extra quando disponível.", 3.5)
	_save_game(false)
	_interact_interior()
	_update_hud()

func _draw_interior() -> void:
	var center := get_viewport_rect().size * 0.5
	var origin := center - iso(player_grid)
	var floor_color := Color("263746")
	if interior_id in ["plant", "foundry", "depot"]: floor_color = Color("443b30")
	elif interior_id in ["warehouse", "docks", "shipyard", "blackmarket"]: floor_color = Color("25434a")
	for y in range(4, 19):
		for x in range(4, 19):
			var point := origin + iso(Vector2(x,y))
			var tile_color := floor_color.lightened(0.06) if (x+y)%2==0 else floor_color.darkened(0.04)
			draw_colored_polygon(PackedVector2Array([point+Vector2(0,-TILE_H/2),point+Vector2(TILE_W/2,0),point+Vector2(0,TILE_H/2),point+Vector2(-TILE_W/2,0)]),tile_color)
	for x in range(4, 19):
		for y in [4,18]:
			var wall := origin + iso(Vector2(x,y))
			draw_rect(Rect2(wall+Vector2(-20,-22),Vector2(40,28)),Color("101b2a"))
	for y in range(5, 18):
		for x in [4,18]:
			var wall := origin + iso(Vector2(x,y))
			draw_rect(Rect2(wall+Vector2(-20,-22),Vector2(40,28)),Color("101b2a"))
	var terminal := center + iso(Vector2(13,11)-player_grid)
	if interior_id == "club":
		var angel_pos := center + iso(Vector2(9,10)-player_grid)
		draw_circle(angel_pos + Vector2(0, 8), 15, Color(0,0,0,0.4))
		draw_colored_polygon(PackedVector2Array([angel_pos+Vector2(0,-27),angel_pos+Vector2(18,-5),angel_pos+Vector2(12,20),angel_pos+Vector2(-12,20),angel_pos+Vector2(-18,-5)]), Color("b76cff"))
		draw_circle(angel_pos + Vector2(0,-15), 8, Color("f0c9a6"))
		draw_string(ThemeDB.fallback_font, angel_pos + Vector2(-42,-35), "O ANJO", HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color("ffe29a"))
	draw_rect(Rect2(terminal+Vector2(-18,-24),Vector2(36,38)),Color("167d88"))
	draw_rect(Rect2(terminal+Vector2(-12,-18),Vector2(24,12)),Color("8ff7ff"))
	draw_string(ThemeDB.fallback_font,center+Vector2(-180,-220),_interior_title(),HORIZONTAL_ALIGNMENT_LEFT,360,22,Color("8ff7ff"))
	draw_string(ThemeDB.fallback_font,terminal+Vector2(-42,32),"TERMINAL",HORIZONTAL_ALIGNMENT_LEFT,90,11,Color("ffe29a"))
	_draw_player(center)

func _draw_player(pp: Vector2) -> void:
	draw_circle(pp + Vector2(0, 10), 15, Color(0,0,0,0.35))
	draw_colored_polygon(PackedVector2Array([pp+Vector2(0,-25),pp+Vector2(17,-5),pp+Vector2(10,20),pp+Vector2(-10,20),pp+Vector2(-17,-5)]), Color("ff7777") if hit_flash > 0.0 else Color("37d9e8"))
	draw_circle(pp + Vector2(0,-13), 8, Color("f2c9a5"))

func _make_panel(title_text: String) -> void:
	if is_instance_valid(panel): panel.queue_free()
	panel = PanelContainer.new()
	panel.position = Vector2(270, 105)
	panel.size = Vector2(740, 500)
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	hud.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 9)
	panel.add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("8ff7ff"))
	header.add_child(title)
	var close := Button.new()
	close.text = "FECHAR"
	close.pressed.connect(_close_panel)
	header.add_child(close)
	outer.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	panel_list = VBoxContainer.new()
	panel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel_list)

func _make_panel_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.025,0.06,0.10,0.98)
	st.border_color = Color("38dce8")
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	return st

func _close_panel() -> void:
	if is_instance_valid(panel): panel.queue_free()
	panel = null
	mod_menu_open = false

func _panel_text(value: String, color: Color = Color("eaf7ff")) -> void:
	var l := Label.new()
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	panel_list.add_child(l)

func _panel_button(value: String, action: Callable) -> void:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 40
	b.pressed.connect(action)
	panel_list.add_child(b)

func _item_index(item_id: String) -> int:
	for i in range(inventory.size()):
		if str(inventory[i].get("id", "")) == item_id: return i
	return -1

func _add_item(item_id: String, amount: int = 1) -> void:
	if not item_catalog.has(item_id): return
	var idx := _item_index(item_id)
	if idx >= 0:
		inventory[idx].qty = int(inventory[idx].get("qty",1)) + amount
	else:
		var d: Dictionary = item_catalog[item_id].duplicate(true)
		d["id"] = item_id
		d["qty"] = amount
		inventory.append(d)

func _open_inventory() -> void:
	_make_panel("INVENTÁRIO // EQUIPAMENTOS")
	_panel_text("Arma: %s | Dano: %d | Proteção: %d" % ["Pistola Víbora MK-II" if equipped_weapon == "pistol_mk2" else "Pistola MK-I", weapon_damage, armor_level], Color("ffe29a"))
	for item in inventory:
		var iid := str(item.get("id",""))
		_panel_text("%s x%d\n%s" % [str(item.get("name",iid)),int(item.get("qty",1)),str(item.get("description",""))])
		if iid == "medkit": _panel_button("USAR INJETOR MÉDICO", _use_medkit)
		if iid == "pistol_mk2": _panel_button("EQUIPAR VÍBORA MK-II", _equip_mk2)
	if _item_index("armor_patch") >= 0: _panel_button("EQUIPAR PLACA BALÍSTICA", _equip_armor)
	_panel_button("ABRIR FABRICAÇÃO", _open_crafting)
	_panel_button("SALVAR PROGRESSO", _save_game)

func _use_medkit() -> void:
	var idx := _item_index("medkit")
	if idx < 0 or hp >= max_hp:
		_set_message("Não é possível usar o injetor agora.")
		return
	hp = mini(max_hp,hp+45)
	inventory[idx].qty = int(inventory[idx].qty)-1
	if int(inventory[idx].qty) <= 0: inventory.remove_at(idx)
	_set_message("Injetor utilizado. Vida recuperada.")
	_open_inventory()

func _equip_mk2() -> void:
	if _item_index("pistol_mk2") < 0: return
	equipped_weapon = "pistol_mk2"
	weapon_damage = 42
	_set_message("Pistola Víbora MK-II equipada!")
	_open_inventory()

func _equip_armor() -> void:
	if _item_index("armor_patch") < 0: return
	armor_level = 5
	_set_message("Placa balística equipada. Dano recebido reduzido em 5.")
	_open_inventory()

func _open_crafting() -> void:
	_make_panel("OFICINA // FABRICAÇÃO")
	var scrap_count := 0
	var scrap_index := _item_index("scrap")
	if scrap_index >= 0:
		scrap_count = int(inventory[scrap_index].get("qty", 0))
	_panel_text("Sucata disponível: %d | Créditos: %d" % [scrap_count, credits], Color("ffe29a"))
	_panel_text("Use materiais coletados nas ruas para produzir suprimentos.")
	_panel_text("INJETOR MÉDICO — 2 sucatas + 35 créditos. Recupera 45 de vida.")
	_panel_button("FABRICAR INJETOR MÉDICO", _craft_item.bind("medkit", 2, 35))
	_panel_text("PLACA BALÍSTICA — 4 sucatas + 80 créditos. Reduz dano recebido.")
	_panel_button("FABRICAR PLACA BALÍSTICA", _craft_item.bind("armor_patch", 4, 80))
	_panel_text("CÉLULA DE ENERGIA — 1 sucata + 15 créditos. Componente tecnológico.")
	_panel_button("FABRICAR CÉLULA DE ENERGIA", _craft_item.bind("ammo_cell", 1, 15))

func _craft_item(item_id: String, scrap_cost: int, credit_cost: int) -> void:
	var scrap_index := _item_index("scrap")
	if scrap_index < 0 or int(inventory[scrap_index].get("qty", 0)) < scrap_cost:
		_set_message("Sucata insuficiente para fabricar este item.")
		return
	if credits < credit_cost:
		_set_message("Créditos insuficientes para a fabricação.")
		return
	credits -= credit_cost
	inventory[scrap_index].qty = int(inventory[scrap_index].qty) - scrap_cost
	if int(inventory[scrap_index].qty) <= 0:
		inventory.remove_at(scrap_index)
	_add_item(item_id)
	_set_message("Fabricação concluída: %s." % str(item_catalog[item_id].name), 2.5)
	_save_game(false)
	_open_crafting()
	_update_hud()

func _open_shop() -> void:
	_make_panel("MERCADO // MAYA")
	_panel_text("Créditos disponíveis: %d" % credits, Color("ffe29a"))
	for iid in ["medkit","ammo_cell","armor_patch","scrap","pistol_mk2"]:
		var item: Dictionary = item_catalog[iid]
		_panel_text("%s — %d créditos\n%s" % [item.name,int(item.price),item.description])
		_panel_button("COMPRAR " + str(item.name).to_upper(), _buy_item.bind(iid))

func _buy_item(item_id: String) -> void:
	if not item_catalog.has(item_id): return
	var item: Dictionary = item_catalog[item_id]
	if credits < int(item.price):
		_set_message("Créditos insuficientes.")
		return
	if item_id == "pistol_mk2" and _item_index(item_id) >= 0:
		_set_message("Você já possui esta arma.")
		return
	credits -= int(item.price)
	_add_item(item_id)
	_set_message(str(item.name) + " comprado.")
	_open_shop()
	_update_hud()

func _open_contacts() -> void:
	_make_panel("CONTATOS // CENTRO NEON")
	for npc in npc_data:
		_panel_text(str(npc.name) + "\n" + str(npc.line))
		_panel_button("CONVERSAR: " + str(npc.name), _talk_npc.bind(str(npc.name)))

func _heal_at_clinic() -> void:
	if hp >= max_hp:
		_set_message("Sua vida já está completa.", 2.0)
	elif credits < 30:
		_set_message("Você precisa de 30 créditos para o tratamento.", 2.5)
	else:
		credits -= 30
		hp = max_hp
		_set_message("Tratamento concluído: vida totalmente restaurada.", 3.0)
		_save_game(false)
		_update_hud()
	if is_instance_valid(panel):
		_make_panel("CLÍNICA // DR. ÍCARO")
		_panel_text("Vida: %d/%d | Créditos: %d" % [hp, max_hp, credits], Color("75e6c1"))
		_panel_button("RESTAURAR VIDA — 30 CRÉDITOS", _heal_at_clinic)

func _talk_npc(npc_name: String) -> void:
	for npc in npc_data:
		if str(npc.name) == npc_name:
			_set_message(str(npc.line),3.5)
			if npc_name.begins_with("RAZOR") and mission_complete and not razor_reward_claimed:
				_add_item("scrap",2)
				razor_reward_claimed = true
				_set_message("Recompensa de Razor recebida: 2 sucatas.",3.0)
			elif npc_name.begins_with("RAZOR") and razor_reward_claimed:
				_set_message("Você já recebeu a recompensa deste contrato.",3.0)
			break
	_update_hud()

func _open_missions() -> void:
	_make_panel("QUADRO DE CONTRATOS")
	_panel_text("CONTRATO 01 // LIMPEZA DOS SAQUEADORES",Color("ffe29a"))
	_panel_text("Elimine 3 saqueadores no Centro Neon. Progresso: %d/3" % mini(kills,3))
	_panel_text("Recompensa: 300 créditos + 100 XP. Status: %s" % ("CONCLUÍDO" if mission_complete else "EM ANDAMENTO"))
	_panel_text("CONTRATO 02 // SUPORTE MÉDICO",Color("ffe29a"))
	_panel_text("Fale com Dr. Ícaro na clínica. O tratamento custa 30 créditos e restaura toda a vida.")
	_panel_text("RECOMPENSA DE RAZOR: %s" % ("RESGATADA" if razor_reward_claimed else ("DISPONÍVEL" if mission_complete else "BLOQUEADA")))
	_panel_text("CONTRATO LOCAL // %s" % str(district_names.get(district_id, "DISTRITO")), Color("8ff7ff"))
	_panel_text("Elimine 2 inimigos neste distrito. Abates: %d/2. Recompensa: 180 créditos + 2 sucatas." % mini(int(district_kills.get(district_id, 0)), 2))
	if bool(district_contract_claimed.get(district_id, false)):
		_panel_text("Contrato local já resgatado.", Color("ffe29a"))
	elif int(district_kills.get(district_id, 0)) >= 2:
		_panel_button("RESGATAR RECOMPENSA DO DISTRITO", _claim_district_contract)
	else:
		_panel_text("Contrato local em andamento.")
	_panel_button("ABRIR CONTATOS",_open_contacts)

func _claim_district_contract() -> void:
	if bool(district_contract_claimed.get(district_id, false)) or int(district_kills.get(district_id, 0)) < 2:
		return
	district_contract_claimed[district_id] = true
	credits += 180
	_add_item("scrap", 2)
	_set_message("Contrato local concluído: +180 créditos e +2 sucatas.", 3.0)
	_save_game(false)
	_open_missions()
	_update_hud()

func _angel_search_spots() -> Array[Dictionary]:
	var base: Array[Dictionary] = [
		{"id":district_id+"_container_a", "kind":"container", "pos":Vector2(3,11)},
		{"id":district_id+"_bin_a", "kind":"bin", "pos":Vector2(18,4)},
		{"id":district_id+"_container_b", "kind":"container", "pos":Vector2(11,19)},
		{"id":district_id+"_bin_b", "kind":"bin", "pos":Vector2(19,12)}
	]
	return base

func _try_search_nearby() -> bool:
	if interior_id != "":
		return false
	var nearest: Dictionary = {}
	var best := 1.55
	for spot in _angel_search_spots():
		var key := str(spot.id)
		if searched_spots.has(key):
			continue
		var distance: float = player_grid.distance_to(spot.pos)
		if distance < best:
			best = distance
			nearest = spot
	if nearest.is_empty():
		return false
	var spot_id := str(nearest.id)
	searched_spots.append(spot_id)
	var points := 40 if str(nearest.kind) == "container" else 20
	_add_angel_points(points, "busca em " + ("contentor" if points == 40 else "lixeira"))
	var found_credits := randi_range(8, 24)
	credits += found_credits
	if randf() < 0.55:
		_add_item("scrap", 1)
	_set_message("Busca concluída: +%d pontos do Anjo e +%d créditos." % [points, found_credits], 2.8)
	_save_game(false)
	return true

func _add_angel_points(points: int, activity: String) -> void:
	angel_points += points
	angel_shared_points += points
	_set_message("JOGO DO ANJO: +%d pontos — %s." % [points, activity], 2.0)
	if angel_points >= 1000 and not angel_personal_claimed:
		_set_message("Meta pessoal do Anjo concluída! Visite a boate para resgatar as fichas.", 3.5)
	_save_game(false)

func _reset_angel_week_if_needed() -> void:
	# Godot representa domingo como 0 e segunda-feira como 1.
	# O ciclo do Anjo começa sempre na segunda-feira local.
	var now_unix := int(Time.get_unix_time_from_system())
	var timezone_bias := int(Time.get_time_zone_from_system().get("bias", 0))
	# Converte o instante para o relógio local antes de calcular a segunda-feira.
	var local_clock_unix := now_unix + timezone_bias * 60
	var local_now: Dictionary = Time.get_datetime_dict_from_unix_time(local_clock_unix)
	var weekday := int(local_now.get("weekday", 1))
	var days_since_monday := (weekday + 6) % 7
	var seconds_today := int(local_now.hour) * 3600 + int(local_now.minute) * 60 + int(local_now.second)
	var monday_unix := local_clock_unix - seconds_today - days_since_monday * 86400
	var monday_date: Dictionary = Time.get_datetime_dict_from_unix_time(monday_unix)
	var week_key := "WEEK-%04d-%02d-%02d" % [int(monday_date.year), int(monday_date.month), int(monday_date.day)]
	if angel_week_id == "":
		angel_week_id = week_key
	elif angel_week_id != week_key:
		angel_week_history.append({"week":angel_week_id, "points":angel_points, "shared":angel_shared_points, "rank":_angel_player_rank()})
		if angel_week_history.size() > 8:
			angel_week_history.pop_front()
		angel_week_id = week_key
		angel_points = 0
		angel_shared_points = 0
		angel_personal_claimed = false
		angel_shared_claimed = false
		angel_rank_reward_claimed = false
		searched_spots.clear()

func _open_angel_game() -> void:
	_make_panel("BOATE // O JOGO DO ANJO")
	_panel_text("O Anjo, proprietário da boate em Downtown, coordena os desafios semanais. Pontue explorando contentores e lixeiras e eliminando inimigos.")
	_panel_text("SEUS PONTOS: %d | META PESSOAL: 1.000" % angel_points, Color("ffe29a"))
	_panel_text("META COLETIVA SIMULADA OFFLINE: %d / 5.000" % angel_shared_points, Color("8ff7ff"))
	_panel_text("RANKING LOCAL OFFLINE — SUA POSIÇÃO: %dº | %d pontos" % [_angel_player_rank(), angel_points])
	_panel_text("CICLO SEMANAL: %s | progresso salvo neste dispositivo" % angel_week_id)
	_panel_button("CONSULTAR SEMANA ANTERIOR", _open_angel_previous_week)
	_panel_button("VISUALIZAR PRÓXIMA SEMANA", _open_angel_next_week)
	_panel_text("Atividades: contentor +40, lixeira +20, inimigos +25. As pontuações são locais; rivais são simulados.")
	if angel_points >= 1000 and not angel_personal_claimed:
		_panel_button("RESGATAR META PESSOAL — 12 FICHAS", _claim_angel_personal)
	elif angel_personal_claimed:
		_panel_text("Meta pessoal já resgatada neste ciclo.", Color("ffe29a"))
	if angel_shared_points >= 5000 and not angel_shared_claimed:
		_panel_button("RESGATAR META COMPARTILHADA — 20 FICHAS", _claim_angel_shared)
	elif angel_shared_claimed:
		_panel_text("Meta compartilhada já resgatada neste ciclo.", Color("ffe29a"))
	if angel_points >= 300 and not angel_rank_reward_claimed:
		_panel_button("RESGATAR PRÊMIO DO RANKING — %d FICHAS" % _angel_rank_prize(), _claim_angel_rank)
	_panel_text("SALDO DE FICHAS DO ARCANJO: %d" % archangel_tokens, Color("ffe29a"))
	_panel_button("LOJA EXCLUSIVA DO ANJO", _open_angel_shop)

func _angel_player_rank() -> int:
	var rivals := [860, 640, 410]
	var rank := 1
	for rival_score in rivals:
		if int(rival_score) > angel_points:
			rank += 1
	return rank

func _open_angel_previous_week() -> void:
	_make_panel("JOGO DO ANJO // SEMANA ANTERIOR")
	if angel_week_history.is_empty():
		_panel_text("Ainda não existe um ciclo anterior concluído neste dispositivo.")
	else:
		var previous: Dictionary = angel_week_history[angel_week_history.size() - 1]
		_panel_text("Ciclo: %s" % str(previous.get("week", "—")))
		_panel_text("Sua pontuação: %d | Pontuação compartilhada: %d | Posição final: %dº" % [int(previous.get("points", 0)), int(previous.get("shared", 0)), int(previous.get("rank", 4))])
	_panel_button("VOLTAR AO CICLO ATUAL", _open_angel_game)

func _open_angel_next_week() -> void:
	_make_panel("JOGO DO ANJO // PRÓXIMA SEMANA")
	_panel_text("O próximo ciclo começa automaticamente na próxima virada semanal. A pontuação atual não será apagada antes da conclusão do ciclo.")
	_panel_text("Prévia de atividades: contentores, lixeiras, eliminações e desafios especiais da boate.")
	_panel_button("VOLTAR AO CICLO ATUAL", _open_angel_game)

func _claim_angel_personal() -> void:
	if angel_personal_claimed or angel_points < 1000: return
	angel_personal_claimed = true
	archangel_tokens += 12
	_save_game(false)
	_open_angel_game()

func _claim_angel_shared() -> void:
	if angel_shared_claimed or angel_shared_points < 5000: return
	angel_shared_claimed = true
	archangel_tokens += 20
	_save_game(false)
	_open_angel_game()
func _angel_rank_prize() -> int:
	var rank := _angel_player_rank()
	if rank == 1: return 20
	if rank == 2: return 12
	if rank == 3: return 8
	return 3

func _claim_angel_rank() -> void:
	if angel_rank_reward_claimed or angel_points < 300: return
	angel_rank_reward_claimed = true
	archangel_tokens += _angel_rank_prize()
	_save_game(false)
	_open_angel_game()

func _open_angel_shop() -> void:
	_make_panel("RECOMPENSAS EXCLUSIVAS // ANJO")
	_panel_text("Fichas do Arcanjo: %d" % archangel_tokens, Color("ffe29a"))
	_panel_text("Injetor premium — 8 fichas. Recupera 45 pontos de vida.")
	_panel_button("RESGATAR INJETOR — 8 FICHAS", _buy_angel_medkit)
	_panel_text("Caixa de componentes — 15 fichas. Contém sucata e créditos.")
	_panel_button("RESGATAR CAIXA — 15 FICHAS", _buy_angel_crate)
	_panel_button("VOLTAR AO JOGO DO ANJO", _open_angel_game)

func _buy_angel_medkit() -> void:
	if archangel_tokens < 8: _set_message("Fichas do Arcanjo insuficientes."); return
	archangel_tokens -= 8
	_add_item("medkit", 1)
	_save_game(false)
	_open_angel_shop()

func _buy_angel_crate() -> void:
	if archangel_tokens < 15: _set_message("Fichas do Arcanjo insuficientes."); return
	archangel_tokens -= 15
	credits += 100
	_add_item("scrap", 4)
	_save_game(false)
	_open_angel_shop()

func _toggle_mod_menu() -> void:
	if mod_menu_open:
		_close_panel()
		mod_menu_open = false
		return
	mod_menu_open = true
	_open_mod_menu()

func _open_mod_menu() -> void:
	_make_panel("MOD MENU // ASSISTÊNCIA LOCAL")
	_panel_text("Painel flutuante de assistência single-player. Não é necessário para progredir.")
	_panel_text("Estado: %s" % ("ATIVADO" if mod_assist_enabled else "DESATIVADO"), Color("ffe29a"))
	_panel_button("ATIVAR / DESATIVAR ASSISTÊNCIA", _toggle_mod_assist)
	if mod_assist_enabled:
		_panel_button("SUPRIMENTO DE EMERGÊNCIA — +1 INJETOR", _mod_emergency_medkit)
		_panel_button("AUXÍLIO DE CRÉDITOS — +100", _mod_emergency_credits)
		_panel_button("RESTAURAR VIDA", _mod_heal)
	_panel_button("FECHAR PAINEL", _toggle_mod_menu)

func _toggle_mod_assist() -> void:
	mod_assist_enabled = not mod_assist_enabled
	_save_game(false)
	_open_mod_menu()

func _mod_emergency_medkit() -> void:
	if not mod_assist_enabled: return
	_add_item("medkit", 1)
	_set_message("Assistência: 1 injetor adicionado.", 2.0)
	_save_game(false)
	_open_mod_menu()

func _mod_emergency_credits() -> void:
	if not mod_assist_enabled: return
	credits += 100
	_set_message("Assistência: +100 créditos.", 2.0)
	_save_game(false)
	_open_mod_menu()

func _mod_heal() -> void:
	if not mod_assist_enabled: return
	hp = max_hp
	_set_message("Assistência: integridade restaurada.", 2.0)
	_save_game(false)
	_open_mod_menu()

func iso(g: Vector2) -> Vector2:
	return Vector2((g.x - g.y) * TILE_W * 0.5, (g.x + g.y) * TILE_H * 0.5)

func _draw() -> void:
	if interior_id != "":
		_draw_interior()
		return
	var center := get_viewport_rect().size * 0.5
	var origin := center - iso(player_grid)
	for y in range(MAP_H):
		for x in range(MAP_W):
			var p := origin + iso(Vector2(x, y))
			var color := Color("17283b") if (x + y) % 2 == 0 else Color("1b3045")
			if district_id == "industrial":
				color = Color("30302b") if (x + y) % 2 == 0 else Color("39372f")
			elif district_id == "porto":
				color = Color("18343a") if (x + y) % 2 == 0 else Color("204149")
			if x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1:
				color = Color("101b2a")
			draw_colored_polygon(PackedVector2Array([p + Vector2(0,-TILE_H/2), p + Vector2(TILE_W/2,0), p + Vector2(0,TILE_H/2), p + Vector2(-TILE_W/2,0)]), color)
	if district_id == "centro":
		_draw_building(origin, Vector2(5, 5), Color("263d59"), "TORRE NEXUS")
		_draw_building(origin, Vector2(16, 6), Color("3b294e"), "MERCADO")
		_draw_building(origin, Vector2(6, 16), Color("263b48"), "CLÍNICA")
		_draw_building(origin, Vector2(16, 16), Color("4a2450"), "BOATE DO ANJO")
	elif district_id == "industrial":
		_draw_building(origin, Vector2(5, 5), Color("514333"), "USINA 09")
		_draw_building(origin, Vector2(16, 5), Color("4b4938"), "FERRO-VELHO")
		_draw_building(origin, Vector2(6, 16), Color("393b40"), "FUNDIÇÃO")
		_draw_building(origin, Vector2(16, 16), Color("55402e"), "DEPÓSITO")
	else:
		_draw_building(origin, Vector2(5, 5), Color("24454b"), "ARMAZÉM 12")
		_draw_building(origin, Vector2(16, 6), Color("31515a"), "DOCAS")
		_draw_building(origin, Vector2(6, 16), Color("29434a"), "ESTALEIRO")
		_draw_building(origin, Vector2(16, 16), Color("3b4850"), "MERCADO NEGRO")
	for building in _building_entries():
		var door_point := center + iso((building.pos + Vector2(0,1.8)) - player_grid)
		draw_circle(door_point, 7, Color("ffe29a"))
		draw_circle(door_point, 12, Color("ffe29a", 0.22))
	if district_id == "centro":
		for npc in npc_data:
			var np := center + iso(npc.pos - player_grid)
			draw_circle(np + Vector2(0, 8), 11, Color(0,0,0,0.35))
			draw_colored_polygon(PackedVector2Array([np+Vector2(0,-17),np+Vector2(12,-3),np+Vector2(8,14),np+Vector2(-8,14),np+Vector2(-12,-3)]), npc.color)
			draw_circle(np + Vector2(0,-9), 6, Color("f0c9a6"))
			draw_string(ThemeDB.fallback_font, np + Vector2(-42,-27), str(npc.name).split(" // ")[0], HORIZONTAL_ALIGNMENT_LEFT, 90, 10, Color("fff1c9"))
	for spot in _angel_search_spots():
		var sp: Vector2 = spot.pos
		var screen_spot := center + iso(sp - player_grid)
		var spot_key := str(spot.id)
		var used := searched_spots.has(spot_key)
		draw_rect(Rect2(screen_spot + Vector2(-13,-12), Vector2(26,22)), Color("394b55") if not used else Color("202b32"))
		draw_rect(Rect2(screen_spot + Vector2(-13,-12), Vector2(26,22)), Color("8ff7ff") if not used else Color("52616a"), false, 2.0)
		draw_string(ThemeDB.fallback_font, screen_spot + Vector2(-25,-18), "LIXO" if str(spot.kind) == "bin" else "CAIXA", HORIZONTAL_ALIGNMENT_LEFT, 60, 9, Color("ffe29a"))
	for item in loot:
		var lp := center + iso(item.pos - player_grid)
		draw_circle(lp, 8, Color("ffd66e"))
		draw_circle(lp, 13, Color("ffd66e", 0.25))
	for e in enemies:
		if not bool(e.alive):
			continue
		var ep := center + iso(e.pos - player_grid)
		draw_circle(ep + Vector2(0, 9), 13, Color(0,0,0,0.35))
		var enemy_color := Color("ed5b68")
		if str(e.name) in ["CORREDOR", "BATEDOR"]: enemy_color = Color("e6a84f")
		elif str(e.name) in ["BRUTAMONTES", "CAPATAZ", "BRUTAMONTES DO CAIS"]: enemy_color = Color("a66be0")
		elif str(e.name) in ["DRONE HOSTIL"]: enemy_color = Color("65d6a4")
		draw_colored_polygon(PackedVector2Array([ep+Vector2(0,-19),ep+Vector2(14,-3),ep+Vector2(9,17),ep+Vector2(-9,17),ep+Vector2(-14,-3)]), enemy_color)
		draw_circle(ep + Vector2(0,-10), 6, Color("e6b49c"))
		draw_string(ThemeDB.fallback_font, ep + Vector2(-30,-36), str(e.name), HORIZONTAL_ALIGNMENT_LEFT, 90, 9, Color("f5e7ff"))
		draw_rect(Rect2(ep + Vector2(-16,-30), Vector2(32,4)), Color("381d2b"))
		draw_rect(Rect2(ep + Vector2(-16,-30), Vector2(32.0 * float(e.hp) / float(e.max_hp),4)), Color("ff6478"))
	var pp := center
	_draw_player(pp)
	if attack_flash > 0.0:
		draw_arc(pp + player_facing * 48, 42, -1.2, 1.2, 24, Color("ffca62", attack_flash), 5.0)

func _draw_building(origin: Vector2, grid: Vector2, color: Color, label: String) -> void:
	var p := origin + iso(grid)
	var w := 82.0
	var h := 72.0
	draw_colored_polygon(PackedVector2Array([p+Vector2(-w/2,-TILE_H/2),p+Vector2(0,-TILE_H/2-h),p+Vector2(w/2,-TILE_H/2),p+Vector2(0,h/2-TILE_H/2)]), color.lightened(0.12))
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-TILE_H/2-h),p+Vector2(w/2,-TILE_H/2),p+Vector2(w/2,h-TILE_H/2),p+Vector2(0,h/2-TILE_H/2)]), color.darkened(0.25))
	draw_string(ThemeDB.fallback_font, p+Vector2(-42,-TILE_H/2-h-8), label, HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color("8ff7ff"))
