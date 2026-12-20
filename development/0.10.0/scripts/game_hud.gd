extends CanvasLayer
## HUD de campanha original: vida, nível, moedas e inventário persistente.

var hp_bar: ProgressBar
var hp_label: Label
var progression_label: Label
var currency_label: Label
var inventory_panel: PanelContainer
var inventory_list: VBoxContainer
var catalog: Dictionary = {}
var refresh_elapsed := 0.0

func _ready() -> void:
	_load_catalog()
	_build_hud()
	_refresh_stats()

func _process(delta: float) -> void:
	refresh_elapsed += delta
	if refresh_elapsed >= 0.2:
		refresh_elapsed = 0.0
		_refresh_stats()

func _load_catalog() -> void:
	var file := FileAccess.open("res://data/items/item_catalog.json", FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		catalog = parsed.get("items", {})

func _build_hud() -> void:
	var panel := PanelContainer.new()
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

	var inventory_button := Button.new()
	inventory_button.text = "INVENTÁRIO  //  EQUIPAMENTOS"
	inventory_button.position = Vector2(22, 214)
	inventory_button.custom_minimum_size = Vector2(300, 40)
	inventory_button.add_theme_font_size_override("font_size", 13)
	inventory_button.pressed.connect(_toggle_inventory)
	add_child(inventory_button)

	inventory_panel = PanelContainer.new()
	inventory_panel.position = Vector2(22, 262)
	inventory_panel.custom_minimum_size = Vector2(330, 390)
	inventory_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(inventory_panel)
	var inv_margin := MarginContainer.new()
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
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_stack.add_child(scroll)
	inventory_list = VBoxContainer.new()
	inventory_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inventory_list)
	var close := Button.new()
	close.text = "FECHAR"
	close.pressed.connect(_toggle_inventory)
	inv_stack.add_child(close)
	inventory_panel.visible = false

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.035, 0.065, 0.94)
	style.border_color = Color(0.12, 0.62, 0.78, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	return style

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

func _toggle_inventory() -> void:
	inventory_panel.visible = not inventory_panel.visible
	if inventory_panel.visible:
		_refresh_inventory()

func _refresh_inventory() -> void:
	for child in inventory_list.get_children():
		child.queue_free()
	var player: Dictionary = SaveManager.state.get("player", {})
	var weapon := str(player.get("equipped_weapon", "pistol_mk1"))
	var damage := int(player.get("weapon_damage", 28))
	var armor := int(player.get("armor_level", 0))
	_add_inventory_label("ARMA: %s  •  DANO %d  •  PROTEÇÃO %d" % [weapon, damage, armor])
	var inventory: Array = player.get("inventory", [])
	if inventory.is_empty():
		_add_inventory_label("Nenhum item no inventário.")
	for item in inventory:
		if not item is Dictionary:
			continue
		var item_id := str(item.get("id", ""))
		var quantity := int(item.get("quantity", 0))
		var item_name := str(catalog.get(item_id, {}).get("name", item_id))
		_add_inventory_label("%s  x%d" % [item_name, quantity])
		if item_id == "medkit":
			_add_inventory_button("USAR INJETOR MÉDICO", _use_medkit)
		if item_id == "pistol_mk2":
			_add_inventory_button("EQUIPAR VÍBORA MK-II", _equip_mk2)
		if item_id == "armor_patch":
			_add_inventory_button("EQUIPAR PLACA BALÍSTICA", _equip_armor)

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

func _use_medkit() -> void:
	var player: Dictionary = SaveManager.state.get("player", {})
	var hp := int(player.get("hp", 100))
	var max_hp := int(player.get("max_hp", 100))
	if hp >= max_hp or not SaveManager.remove_inventory_item("medkit", 1):
		return
	player["hp"] = mini(max_hp, hp + 45)
	SaveManager.state["player"] = player
	SaveManager.save_game()
	_refresh_inventory()
	_refresh_stats()

func _equip_mk2() -> void:
	# Equipamento é consumido ao instalar; não pode ser duplicado pelo botão da HUD.
	if not SaveManager.remove_inventory_item("pistol_mk2", 1):
		return
	var player: Dictionary = SaveManager.state.get("player", {})
	player["equipped_weapon"] = "pistol_mk2"
	player["weapon_damage"] = 42
	SaveManager.state["player"] = player
	SaveManager.save_game()
	_refresh_inventory()

func _equip_armor() -> void:
	if not SaveManager.remove_inventory_item("armor_patch", 1):
		return
	var player: Dictionary = SaveManager.state.get("player", {})
	player["armor_level"] = 5
	SaveManager.state["player"] = player
	SaveManager.save_game()
	_refresh_inventory()
