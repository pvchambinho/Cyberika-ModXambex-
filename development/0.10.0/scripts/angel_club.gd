extends Node3D
## Boate do Anjo em Downtown: interior explorável, proprietário interativo e acesso ao ciclo semanal.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PORTAL_SCRIPT := preload("res://scripts/door_portal.gd")
var player: CharacterBody3D
var camera: Camera3D

func _ready() -> void:
	_build_room()
	_build_dance_floor()
	_build_bar_and_stage()
	_build_club_dressing()
	_spawn_player()
	_build_exit()
	_spawn_angel_owner()
	_build_camera()
	_add_game_layers()

func _process(delta: float) -> void:
	if is_instance_valid(camera) and is_instance_valid(player):
		var target := player.global_position + Vector3(10.0, 12.0, 10.0)
		camera.global_position = camera.global_position.lerp(target, minf(delta * 4.0, 1.0))
		camera.look_at(player.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)

func _material(color: Color, emission: Color = Color.BLACK, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.38
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.8
	return material

func _block(parent: Node3D, size: Vector3, position: Vector3, material: Material, solid: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = position
	visual.material_override = material
	parent.add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.position = position
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)

func _room_light(position: Vector3, color: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)

func _build_room() -> void:
	var floor_material := _material(Color(0.035, 0.045, 0.075), Color(0.015, 0.025, 0.07))
	var wall_material := _material(Color(0.075, 0.085, 0.13))
	var trim_material := _material(Color(0.025, 0.035, 0.065), Color(0.0, 0.18, 0.28), 0.5)
	_block(self, Vector3(28.0, 0.35, 22.0), Vector3(0.0, -0.18, 0.0), floor_material, true)
	_block(self, Vector3(28.0, 5.0, 0.35), Vector3(0.0, 2.5, -11.0), wall_material, true)
	_block(self, Vector3(28.0, 5.0, 0.35), Vector3(0.0, 2.5, 11.0), wall_material, true)
	_block(self, Vector3(0.35, 5.0, 22.0), Vector3(-14.0, 2.5, 0.0), wall_material, true)
	_block(self, Vector3(0.35, 5.0, 22.0), Vector3(14.0, 2.5, 0.0), wall_material, true)
	_block(self, Vector3(27.0, 0.22, 0.22), Vector3(0.0, 4.8, -10.65), trim_material)
	_block(self, Vector3(27.0, 0.22, 0.22), Vector3(0.0, 4.8, 10.65), trim_material)
	var sign := Label3D.new()
	sign.text = "DOWNTOWN  //  BOATE DO ANJO"
	sign.font_size = 42
	sign.pixel_size = 0.008
	sign.position = Vector3(0.0, 4.0, -10.72)
	sign.modulate = Color(0.18, 0.88, 1.0)
	sign.outline_size = 8
	add_child(sign)
	_room_light(Vector3(-7.0, 4.0, -5.0), Color(0.12, 0.55, 1.0), 1.8, 13.0)
	_room_light(Vector3(7.0, 4.0, -4.0), Color(0.85, 0.18, 0.65), 1.8, 13.0)
	_room_light(Vector3(0.0, 4.0, 6.0), Color(0.15, 0.8, 0.7), 1.4, 12.0)

func _build_dance_floor() -> void:
	var dark := _material(Color(0.025, 0.035, 0.065), Color(0.0, 0.05, 0.12), 0.4)
	_block(self, Vector3(11.0, 0.12, 8.0), Vector3(-1.0, 0.06, -0.5), dark)
	for x in range(-5, 5):
		for z in range(-3, 3):
			var hue := Color(0.02, 0.5, 0.85) if (x + z) % 2 == 0 else Color(0.55, 0.08, 0.48)
			_block(self, Vector3(0.95, 0.035, 0.95), Vector3(float(x) + 0.0, 0.14, float(z) + 0.0), _material(hue, hue * 0.6, 0.25))

func _build_bar_and_stage() -> void:
	var bar := _material(Color(0.16, 0.09, 0.12), Color(0.2, 0.025, 0.08), 0.45)
	var metal := _material(Color(0.12, 0.18, 0.24), Color(0.02, 0.25, 0.4), 0.72)
	var stage := _material(Color(0.055, 0.06, 0.1), Color(0.08, 0.02, 0.22), 0.4)
	_block(self, Vector3(8.0, 1.15, 2.0), Vector3(8.5, 0.58, -4.0), bar, true)
	_block(self, Vector3(8.2, 0.12, 2.2), Vector3(8.5, 1.18, -4.0), metal)
	_block(self, Vector3(10.0, 0.8, 4.0), Vector3(-5.0, 0.4, -8.0), stage, true)
	_block(self, Vector3(5.0, 1.0, 0.35), Vector3(-5.0, 1.25, -9.7), metal)
	for x in [-9.0, -5.0, -1.0]:
		_block(self, Vector3(1.1, 0.8, 1.1), Vector3(float(x), 0.4, 6.0), bar, true)
		_block(self, Vector3(1.5, 0.12, 1.5), Vector3(float(x), 0.84, 6.0), metal)

func _build_club_dressing() -> void:
	# Camada de ambientação da boate: estrutura de teto, painéis neon, áudio cenográfico
	# e áreas lounge. Os elementos são visuais e não alteram rotas ou colisões existentes.
	var dressing := Node3D.new()
	dressing.name = "AngelClubVisualDressing"
	dressing.add_to_group("angel_club_visual_dressing")
	add_child(dressing)
	var graphite := _material(Color(0.025, 0.035, 0.055), Color(0.0, 0.025, 0.045), 0.62)
	var cyan := _material(Color(0.035, 0.22, 0.29), Color(0.025, 0.72, 1.0), 0.35)
	var magenta := _material(Color(0.28, 0.035, 0.19), Color(0.95, 0.035, 0.42), 0.3)
	var warm := _material(Color(0.34, 0.16, 0.055), Color(1.0, 0.28, 0.055), 0.2)
	# Treliças e luminárias suspensas dão escala e identidade ao salão.
	_block(dressing, Vector3(22.0, 0.18, 0.22), Vector3(0.0, 4.35, 0.0), graphite)
	_block(dressing, Vector3(0.22, 0.18, 17.0), Vector3(-10.5, 4.35, 0.0), graphite)
	_block(dressing, Vector3(0.22, 0.18, 17.0), Vector3(10.5, 4.35, 0.0), graphite)
	for x in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		_block(dressing, Vector3(0.075, 0.045, 0.55), Vector3(float(x), 4.22, 0.0), cyan)
	# Painéis verticais de luz quebram a leitura de paredes lisas.
	for z in [-7.5, -3.0, 2.0, 7.0]:
		_block(dressing, Vector3(0.10, 2.8, 0.16), Vector3(-13.72, 2.25, float(z)), cyan if int(z) % 2 == 0 else magenta)
		_block(dressing, Vector3(0.10, 2.8, 0.16), Vector3(13.72, 2.25, float(z)), magenta if int(z) % 2 == 0 else cyan)
	# Torres de caixas acústicas cenográficas ao lado do palco.
	for side in [-1.0, 1.0]:
		var speaker_x := -10.8 if side < 0.0 else 3.0
		_block(dressing, Vector3(1.15, 2.3, 0.72), Vector3(speaker_x, 1.3, -7.9), graphite)
		for driver_y in [0.72, 1.42, 1.95]:
			_block(dressing, Vector3(0.58, 0.055, 0.035), Vector3(speaker_x, driver_y, -7.51), cyan)
	# Consola do DJ e letreiro dedicado ao proprietário.
	_block(dressing, Vector3(3.8, 0.16, 0.75), Vector3(-5.0, 1.82, -9.35), graphite)
	_block(dressing, Vector3(2.7, 0.035, 0.48), Vector3(-5.0, 1.92, -9.28), magenta)
	var owner_sign := Label3D.new()
	owner_sign.name = "AngelOwnerNeonSign"
	owner_sign.text = "O ANJO  //  NIGHTLIFE"
	owner_sign.font_size = 30
	owner_sign.pixel_size = 0.009
	owner_sign.position = Vector3(8.5, 3.0, -10.72)
	owner_sign.modulate = Color(1.0, 0.42, 0.72)
	owner_sign.outline_size = 7
	owner_sign.add_to_group("angel_club_visual_dressing")
	add_child(owner_sign)
	# Lounge lateral com assentos, mesas baixas e luz quente, fora do eixo de circulação.
	for lounge_x in [5.0, 10.5]:
		_block(dressing, Vector3(2.8, 0.48, 0.9), Vector3(lounge_x, 0.42, 6.8), graphite)
		_block(dressing, Vector3(2.8, 0.12, 0.18), Vector3(lounge_x, 0.72, 6.35), magenta)
		_block(dressing, Vector3(1.0, 0.48, 0.72), Vector3(lounge_x - 1.9, 0.24, 5.1), warm)
		_block(dressing, Vector3(1.0, 0.48, 0.72), Vector3(lounge_x + 1.9, 0.24, 5.1), warm)
	# Balizadores de piso e filetes no perímetro reforçam a orientação do espaço.
	_block(dressing, Vector3(0.12, 0.035, 15.0), Vector3(-12.8, 0.035, 0.0), cyan)
	_block(dressing, Vector3(0.12, 0.035, 15.0), Vector3(12.8, 0.035, 0.0), magenta)
	var dance_label := Label3D.new()
	dance_label.name = "DanceFloorLabel"
	dance_label.text = "DANCE  //  DOWNTOWN"
	dance_label.font_size = 22
	dance_label.pixel_size = 0.008
	dance_label.position = Vector3(-1.0, 0.24, 3.9)
	dance_label.modulate = Color(0.25, 0.82, 1.0)
	dance_label.add_to_group("angel_club_visual_dressing")
	add_child(dance_label)


func _spawn_player() -> void:
	var packed: PackedScene = load(PLAYER_SCENE)
	if packed == null:
		push_error("AngelClub: cena do protagonista não carregou.")
		return
	player = packed.instantiate() as CharacterBody3D
	player.set("scene_id", "downtown_angel_club")
	player.position = Vector3(0.0, 0.0, 7.0)
	add_child(player)

func _build_exit() -> void:
	var portal := Area3D.new()
	portal.name = "ClubExitPortal"
	portal.set_script(PORTAL_SCRIPT)
	portal.destination_scene = "res://scenes/visual_foundation.tscn"
	portal.destination_scene_id = "lagoa_da_porta_outside"
	portal.destination_spawn = Vector3(18.0, 0.0, 16.5)
	portal.position = Vector3(0.0, 0.0, 9.0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 2.5, 1.8)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)

func _spawn_angel_owner() -> void:
	var angel_contact := Area3D.new()
	angel_contact.name = "AngelClubOwner"
	angel_contact.set_script(load("res://scripts/street_contact.gd"))
	angel_contact.set("contact_id", "angel_owner")
	angel_contact.set("display_name", "O ANJO  //  PROPRIETÁRIO")
	angel_contact.set("dialogue_line", "Bem-vindo à minha boate. Aqui você acompanha o Jogo do Anjo, disputa o ciclo semanal e troca Fichas do Arcanjo.")
	angel_contact.set("outfit_color", Color(0.72, 0.48, 0.95))
	angel_contact.position = Vector3(0.0, 0.0, -4.0)
	add_child(angel_contact)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 22.0
	camera.position = Vector3(10.0, 12.0, 10.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)
	camera.current = true

func _add_game_layers() -> void:
	var controls: CanvasLayer = load("res://scripts/mobile_controls.gd").new()
	add_child(controls)
	var menu: CanvasLayer = load("res://scripts/modxambex_menu.gd").new()
	menu.name = "ModXambexMenu"
	add_child(menu)
	var hud: CanvasLayer = load("res://scripts/game_hud.gd").new()
	hud.name = "GameHUD"
	add_child(hud)
