extends Node3D
## Residência explorável da Lagoa da Porta com módulos arquitetônicos e mobiliário 3D original.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PORTAL_SCRIPT := preload("res://scripts/door_portal.gd")
var player: Node3D
var camera: Camera3D

func _ready() -> void:
	_build_shell()
	_build_architectural_details()
	_build_furniture()
	_build_room_labels()
	_spawn_player()
	_build_exit()
	_build_storage_point()
	_build_rest_station()
	_build_kitchen_station()
	_build_camera_and_hud()
	var touch_controls: CanvasLayer = load("res://scripts/mobile_controls.gd").new()
	add_child(touch_controls)
	var mod_menu: CanvasLayer = load("res://scripts/modxambex_menu.gd").new()
	mod_menu.name = "ModXambexMenu"
	add_child(mod_menu)
	var game_hud: CanvasLayer = load("res://scripts/game_hud.gd").new()
	game_hud.name = "GameHUD"
	add_child(game_hud)

func _process(delta: float) -> void:
	if is_instance_valid(camera) and is_instance_valid(player):
		var target := player.global_position + Vector3(11, 13, 11)
		camera.global_position = camera.global_position.lerp(target, minf(delta * 4.0, 1.0))
		camera.look_at(player.global_position + Vector3(0, 0.8, 0), Vector3.UP)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	return material

func _solid_block(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> void:
	_block(parent, size, position, color)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	parent.add_child(collision)

func _block(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance

func _build_shell() -> void:
	var floor := StaticBody3D.new()
	_block(floor, Vector3(18, 0.3, 14), Vector3(0, -0.15, 0), Color(0.19, 0.2, 0.22))
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(18, 0.3, 14)
	collision.shape = shape
	collision.position = Vector3(0, -0.15, 0)
	floor.add_child(collision)
	add_child(floor)
	var walls := StaticBody3D.new()
	add_child(walls)
	var wall_color := Color(0.27, 0.29, 0.32)
	_solid_block(walls, Vector3(7.2, 3.2, 0.25), Vector3(-5.4, 1.6, -7), wall_color)
	_solid_block(walls, Vector3(7.2, 3.2, 0.25), Vector3(5.4, 1.6, -7), wall_color)
	_solid_block(walls, Vector3(18, 3.2, 0.25), Vector3(0, 1.6, 7), wall_color)
	_solid_block(walls, Vector3(0.25, 3.2, 14), Vector3(-9, 1.6, 0), wall_color)
	_solid_block(walls, Vector3(0.25, 3.2, 14), Vector3(9, 1.6, 0), wall_color)
	# Divisórias baixas preservam leitura visual e circulação entre os quatro cômodos.
	_solid_block(walls, Vector3(0.18, 1.5, 5.2), Vector3(-2.0, 0.75, -4.3), Color(0.34, 0.28, 0.24))
	_solid_block(walls, Vector3(0.18, 1.5, 4.0), Vector3(-2.0, 0.75, 4.8), Color(0.34, 0.28, 0.24))
	_solid_block(walls, Vector3(5.0, 1.5, 0.18), Vector3(4.5, 0.75, 0.0), Color(0.34, 0.28, 0.24))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.8, 0)
	light.light_color = Color(0.88, 0.76, 0.58)
	light.light_energy = 0.55
	light.omni_range = 13
	add_child(light)
	_build_room_lighting()


func _build_room_lighting() -> void:
	# Luzes localizadas evitam que os quatro cômodos dependam de um único foco central.
	var fixtures := [
		{"name": "Living", "position": Vector3(-5.2, 2.85, -3.4), "color": Color(1.0, 0.78, 0.56)},
		{"name": "Bedroom", "position": Vector3(-5.2, 2.85, 3.4), "color": Color(1.0, 0.72, 0.52)},
		{"name": "Kitchen", "position": Vector3(5.1, 2.85, -3.4), "color": Color(0.68, 0.86, 1.0)},
		{"name": "Bathroom", "position": Vector3(5.1, 2.85, 3.4), "color": Color(0.72, 0.88, 1.0)}
	]
	for fixture_data in fixtures:
		var fixture_name: String = fixture_data["name"]
		var fixture_position: Vector3 = fixture_data["position"]
		var fixture_color: Color = fixture_data["color"]
		var lamp := OmniLight3D.new()
		lamp.name = fixture_name + "RoomLight"
		lamp.position = fixture_position
		lamp.light_color = fixture_color
		lamp.light_energy = 0.72
		lamp.omni_range = 6.2
		lamp.add_to_group("home_room_lights")
		add_child(lamp)
		var housing := MeshInstance3D.new()
		housing.name = fixture_name + "CeilingFixture"
		var panel := BoxMesh.new()
		panel.size = Vector3(1.0, 0.09, 0.42)
		housing.mesh = panel
		housing.position = fixture_position + Vector3(0, 0.12, 0)
		var material := StandardMaterial3D.new()
		material.albedo_color = fixture_color
		material.emission_enabled = true
		material.emission = fixture_color
		material.emission_energy_multiplier = 0.65
		housing.material_override = material
		add_child(housing)


func _build_architectural_details() -> void:
	# Camada arquitetônica decorativa: molduras, rodapés e detalhes de piso.
	# As peças são visuais, sem colisores extras, para preservar a navegação existente.
	var details := Node3D.new()
	details.name = "HomeArchitecturalDetails"
	details.add_to_group("home_architectural_details")
	add_child(details)
	var trim := Color(0.12, 0.15, 0.18)
	var warm_wood := Color(0.34, 0.22, 0.15)
	var stone := Color(0.29, 0.31, 0.33)
	var ceramic := Color(0.38, 0.42, 0.44)
	var amber := Color(0.72, 0.43, 0.20)
	# Rodapés contínuos nas paredes externas e nas divisórias internas.
	_block(details, Vector3(17.5, 0.18, 0.10), Vector3(0.0, 0.12, 6.82), trim)
	_block(details, Vector3(0.10, 0.18, 13.5), Vector3(-8.82, 0.12, 0.0), trim)
	_block(details, Vector3(0.10, 0.18, 13.5), Vector3(8.82, 0.12, 0.0), trim)
	_block(details, Vector3(6.8, 0.18, 0.10), Vector3(-5.4, 0.12, -6.82), trim)
	_block(details, Vector3(6.8, 0.18, 0.10), Vector3(5.4, 0.12, -6.82), trim)
	_block(details, Vector3(0.10, 0.16, 5.0), Vector3(-2.08, 0.10, -4.3), warm_wood)
	_block(details, Vector3(0.10, 0.16, 3.8), Vector3(-2.08, 0.10, 4.8), warm_wood)
	_block(details, Vector3(4.8, 0.16, 0.10), Vector3(4.5, 0.10, 0.10), warm_wood)
	# Portal de entrada recebe guarnição própria e acabamento de madeira.
	_block(details, Vector3(0.16, 2.65, 0.20), Vector3(-1.55, 1.32, -6.72), warm_wood)
	_block(details, Vector3(0.16, 2.65, 0.20), Vector3(1.55, 1.32, -6.72), warm_wood)
	_block(details, Vector3(3.25, 0.18, 0.20), Vector3(0.0, 2.68, -6.72), warm_wood)
	# Painéis de piso discretos ajudam a distinguir as quatro áreas sem bloquear circulação.
	for room_data in [
		{"position": Vector3(-5.2, 0.018, -3.5), "size": Vector3(4.8, 0.025, 0.10), "material": stone},
		{"position": Vector3(-5.2, 0.018, 3.5), "size": Vector3(4.8, 0.025, 0.10), "material": warm_wood},
		{"position": Vector3(5.2, 0.018, -3.5), "size": Vector3(4.8, 0.025, 0.10), "material": ceramic},
		{"position": Vector3(5.2, 0.018, 3.5), "size": Vector3(4.8, 0.025, 0.10), "material": amber}
	]:
		_block(details, room_data["size"], room_data["position"], room_data["material"])
	# Molduras decorativas de parede, sem simular aberturas ou alterar a planta.
	for panel_position in [
		Vector3(-5.2, 2.15, -6.82), Vector3(5.2, 2.15, -6.82),
		Vector3(-8.82, 2.05, -3.3), Vector3(-8.82, 2.05, 3.4),
		Vector3(8.82, 2.05, -3.3), Vector3(8.82, 2.05, 3.4)
	]:
		_block(details, Vector3(1.25, 0.78, 0.055), panel_position, trim)
	# Filetes superiores dão acabamento às divisórias e reforçam a leitura dos cômodos.
	_block(details, Vector3(7.0, 0.10, 0.12), Vector3(-5.4, 2.42, -6.82), amber)
	_block(details, Vector3(7.0, 0.10, 0.12), Vector3(5.4, 2.42, -6.82), amber)
	_block(details, Vector3(0.12, 0.10, 5.2), Vector3(-2.0, 1.58, -4.3), amber)
	_block(details, Vector3(0.12, 0.10, 4.0), Vector3(-2.0, 1.58, 4.8), amber)

	# Têxteis de piso e detalhes funcionais de parede individualizam cada cômodo.
	var living_rug := _block(details, Vector3(2.65, 0.035, 1.65), Vector3(-5.15, 0.035, -3.45), Color(0.22, 0.13, 0.16))
	living_rug.name = "LivingTextileRug"
	_block(details, Vector3(2.35, 0.018, 0.055), Vector3(-5.15, 0.062, -4.18), Color(0.72, 0.42, 0.24))
	_block(details, Vector3(2.35, 0.018, 0.055), Vector3(-5.15, 0.062, -2.72), Color(0.72, 0.42, 0.24))
	var bedroom_mat := _block(details, Vector3(2.45, 0.035, 1.25), Vector3(-5.25, 0.035, 1.05), Color(0.16, 0.22, 0.29))
	bedroom_mat.name = "BedroomWovenMat"
	for stripe_index in range(5):
		_block(details, Vector3(0.055, 0.018, 1.12), Vector3(-6.15 + float(stripe_index) * 0.45, 0.062, 1.05), Color(0.62, 0.43, 0.27))
	var kitchen_runner := _block(details, Vector3(1.0, 0.035, 2.5), Vector3(7.45, 0.035, -2.0), Color(0.18, 0.27, 0.29))
	kitchen_runner.name = "KitchenFloorRunner"
	for tile_index in range(4):
		_block(details, Vector3(0.82, 0.012, 0.035), Vector3(7.45, 0.06, -2.9 + float(tile_index) * 0.58), Color(0.74, 0.53, 0.31))
	var bathroom_mat := _block(details, Vector3(1.45, 0.035, 0.85), Vector3(6.0, 0.035, 5.8), Color(0.22, 0.34, 0.36))
	bathroom_mat.name = "BathroomBathMat"
	# Faixa de revestimento cerâmico na parede da cozinha.
	var backsplash := _block(details, Vector3(3.0, 0.72, 0.055), Vector3(6.45, 1.55, -6.82), Color(0.19, 0.31, 0.34))
	backsplash.name = "KitchenCeramicBacksplash"
	for tile_x in range(5):
		_block(details, Vector3(0.025, 0.68, 0.018), Vector3(5.25 + float(tile_x) * 0.6, 1.55, -6.78), Color(0.58, 0.66, 0.62))
	# Espelho e moldura no banheiro, sem interferir na área de interação da bancada.
	var mirror_frame := _block(details, Vector3(1.28, 1.05, 0.10), Vector3(4.55, 2.05, 6.82), Color(0.10, 0.16, 0.21))
	mirror_frame.name = "BathroomMirrorFrame"
	var mirror := _block(details, Vector3(1.08, 0.85, 0.035), Vector3(4.55, 2.05, 6.75), Color(0.26, 0.48, 0.56))
	mirror.name = "BathroomMirrorSurface"
	# Quadro original de paisagem urbana sobre a parede da sala.
	var city_art_frame := _block(details, Vector3(1.55, 0.95, 0.09), Vector3(-5.2, 2.15, -6.72), Color(0.09, 0.12, 0.18))
	city_art_frame.name = "LivingCityArtFrame"
	_block(details, Vector3(1.35, 0.75, 0.025), Vector3(-5.2, 2.15, -6.66), Color(0.08, 0.25, 0.34))
	_block(details, Vector3(0.42, 0.25, 0.018), Vector3(-5.48, 2.12, -6.64), Color(0.77, 0.39, 0.22))
	_block(details, Vector3(0.38, 0.36, 0.018), Vector3(-4.98, 2.22, -6.64), Color(0.34, 0.61, 0.65))


	# Complementos de ambientação: vegetação interna e toalheiro do banheiro.
	# Mantêm-se fora dos pontos de interação e não acrescentam colisões.
	var plant_pot := _block(details, Vector3(0.52, 0.48, 0.52), Vector3(-8.05, 0.24, -5.45), Color(0.30, 0.19, 0.14))
	plant_pot.name = "LivingPlantPot"
	var plant_stem := MeshInstance3D.new()
	plant_stem.name = "LivingPlantStem"
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.07
	stem_mesh.bottom_radius = 0.09
	stem_mesh.height = 0.82
	plant_stem.mesh = stem_mesh
	plant_stem.position = Vector3(-8.05, 0.86, -5.45)
	plant_stem.material_override = _material(Color(0.20, 0.34, 0.22))
	details.add_child(plant_stem)
	var plant_crown := MeshInstance3D.new()
	plant_crown.name = "LivingPlantFoliage"
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 0.48
	crown_mesh.height = 0.88
	plant_crown.mesh = crown_mesh
	plant_crown.position = Vector3(-8.05, 1.35, -5.45)
	plant_crown.material_override = _material(Color(0.18, 0.38, 0.25))
	details.add_child(plant_crown)
	var towel_rail := _block(details, Vector3(1.25, 0.07, 0.07), Vector3(7.75, 1.65, 6.78), Color(0.48, 0.55, 0.59))
	towel_rail.name = "BathroomTowelRail"
	var folded_towel := _block(details, Vector3(0.82, 0.10, 0.48), Vector3(7.75, 1.52, 6.70), Color(0.72, 0.78, 0.76))
	folded_towel.name = "BathroomFoldedTowel"

	# Janela cenográfica da sala: vidro luminoso e caixilho com leitura urbana cyberpunk.
	# Elementos puramente visuais, sem colisão, preservam a circulação e os pontos interativos.
	var window_frame := _block(details, Vector3(0.14, 1.82, 2.75), Vector3(-8.66, 2.05, -3.35), Color(0.07, 0.12, 0.18))
	window_frame.name = "LivingWindowFrame"
	var window_glass := _block(details, Vector3(0.045, 1.52, 2.43), Vector3(-8.57, 2.05, -3.35), Color(0.035, 0.12, 0.22))
	window_glass.name = "LivingWindowGlass"
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.035, 0.12, 0.22)
	glass_material.emission_enabled = true
	glass_material.emission = Color(0.035, 0.24, 0.42)
	glass_material.emission_energy_multiplier = 0.8
	glass_material.roughness = 0.22
	window_glass.material_override = glass_material
	var window_mullion := _block(details, Vector3(0.07, 1.55, 0.08), Vector3(-8.53, 2.05, -3.35), Color(0.18, 0.34, 0.42))
	window_mullion.name = "LivingWindowMullion"
	var window_sill := _block(details, Vector3(0.28, 0.12, 2.95), Vector3(-8.54, 1.16, -3.35), Color(0.28, 0.20, 0.17))
	window_sill.name = "LivingWindowSill"
	var window_neon := _block(details, Vector3(0.035, 0.055, 2.55), Vector3(-8.51, 2.91, -3.35), Color(0.12, 0.72, 0.92))
	window_neon.name = "LivingWindowNeon"
	var neon_material := StandardMaterial3D.new()
	neon_material.albedo_color = Color(0.12, 0.72, 0.92)
	neon_material.emission_enabled = true
	neon_material.emission = Color(0.12, 0.72, 0.92)
	neon_material.emission_energy_multiplier = 1.6
	window_neon.material_override = neon_material

func _build_furniture() -> void:
	# Conjunto original modelado em Blender; malhas visuais e colisões ficam desacopladas.
	var packed: PackedScene = load("res://art/environment/home/home_furniture.glb")
	if packed == null:
		push_error("Conjunto de mobiliário residencial não foi importado.")
		return
	var furniture: Node3D = packed.instantiate()
	furniture.name = "OriginalHomeFurniture"
	furniture.add_to_group("home_furniture")
	add_child(furniture)
	# Colisões simplificadas e estáveis para os móveis de maior volume.
	_add_furniture_collision("LivingSofa", Vector3(2.8, 1.25, 1.2), Vector3(-6.0, 0.62, -3.4))
	_add_furniture_collision("LivingCoffeeTable", Vector3(1.65, 0.72, 1.05), Vector3(-3.9, 0.36, -3.5))
	_add_furniture_collision("LivingMediaCabinet", Vector3(0.62, 1.85, 2.1), Vector3(-8.15, 0.92, -3.45))
	_add_furniture_collision("BedroomBed", Vector3(3.2, 1.25, 2.5), Vector3(-5.55, 0.62, 2.8))
	_add_furniture_collision("BedroomWardrobe", Vector3(1.4, 2.6, 2.6), Vector3(-8.0, 1.3, 5.45))
	_add_furniture_collision("KitchenCounter", Vector3(2.95, 1.2, 0.95), Vector3(6.9, 0.6, -4.65))
	_add_furniture_collision("KitchenFridge", Vector3(1.15, 2.5, 1.3), Vector3(4.45, 1.25, -5.0))
	_add_furniture_collision("KitchenDiningTable", Vector3(2.2, 1.7, 1.3), Vector3(4.3, 0.85, -1.65))
	_add_furniture_collision("KitchenChairWest", Vector3(0.8, 1.0, 0.8), Vector3(3.55, 0.5, -0.55))
	_add_furniture_collision("KitchenChairEast", Vector3(0.8, 1.0, 0.8), Vector3(5.05, 0.5, -0.55))
	_add_furniture_collision("BathroomShower", Vector3(2.1, 2.4, 2.35), Vector3(7.1, 1.2, 4.9))
	_add_furniture_collision("BathroomToilet", Vector3(0.9, 1.0, 0.9), Vector3(4.35, 0.55, 5.1))
	_add_furniture_collision("BathroomVanity", Vector3(1.6, 1.3, 0.85), Vector3(4.4, 0.65, 2.5))

func _add_furniture_collision(collider_name: String, dimensions: Vector3, origin: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = collider_name + "Collision"
	body.add_to_group("home_furniture_colliders")
	body.position = origin
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _build_room_labels() -> void:
	_add_label("SALA", Vector3(-5.3, 1.8, -3.0))
	_add_label("QUARTO", Vector3(-5.3, 1.8, 3.0))
	_add_label("COZINHA", Vector3(4.7, 1.8, -3.0))
	_add_label("BANHEIRO", Vector3(4.7, 1.8, 3.0))
	_add_label("ARMÁRIO • ARMAZENAMENTO", Vector3(0, 1.8, 5.7))

func _add_label(value: String, position: Vector3) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = position
	label.font_size = 30
	label.pixel_size = 0.012
	label.modulate = Color(0.62, 0.92, 1.0)
	label.outline_size = 7
	label.outline_modulate = Color(0.012, 0.02, 0.035, 0.98)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func _spawn_player() -> void:
	player = load(PLAYER_SCENE).instantiate()
	player.scene_id = "lagoa_da_porta_home"
	player.position = Vector3(0, 0, 1.0)
	add_child(player)

func _build_exit() -> void:
	var portal := Area3D.new()
	portal.set_script(PORTAL_SCRIPT)
	portal.destination_scene = "res://scenes/visual_foundation.tscn"
	portal.destination_scene_id = "lagoa_da_porta_outside"
	portal.destination_spawn = Vector3(0, 0, 3)
	portal.position = Vector3(0, 0, -6.1)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.8, 2.5, 1.8)
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)

func _build_camera_and_hud() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 22.0
	camera.position = Vector3(11, 13, 11)
	add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	var hint := Label.new()
	hint.text = "LAGOA DA PORTA  //  RESIDÊNCIA  •  WASD / SETAS • E NA PORTA PARA SAIR"
	hint.position = Vector2(26, 24)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.65, 0.91, 1.0))
	layer.add_child(hint)



func _build_rest_station() -> void:
	# Interação junto à cama: recuperação persistente com intervalo de quatro horas.
	var station := Area3D.new()
	station.name = "HomeRestStation"
	station.set_script(load("res://scripts/home_rest_station.gd"))
	station.position = Vector3(-5.45, 0.0, 1.15)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.55
	collision.shape = shape
	station.add_child(collision)
	add_child(station)


func _build_storage_point() -> void:
	# A interação fica diante do guarda-roupa real do quarto, sem caixa provisória no corredor.
	var storage := Area3D.new()
	storage.name = "HomeStorage"
	storage.set_script(load("res://scripts/home_storage_interaction.gd"))
	storage.position = Vector3(-6.85, 0.0, 5.45)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.45
	collision.shape = shape
	storage.add_child(collision)
	add_child(storage)


func _build_kitchen_station() -> void:
	# Bancada doméstica conectada ao mesmo sistema de receitas da Oficina.
	var station := Area3D.new()
	station.name = "HomeKitchenStation"
	station.set_script(load("res://scripts/home_kitchen_station.gd"))
	station.position = Vector3(7.0, 0.0, -3.45)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.05
	collision.shape = shape
	station.add_child(collision)
	add_child(station)
