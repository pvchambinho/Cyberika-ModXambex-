extends Node3D
## Planta explorável da residência. Geometria provisória para validar circulação;
## a etapa de arte substituirá estes volumes por assets originais detalhados.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PORTAL_SCRIPT := preload("res://scripts/door_portal.gd")
var player: Node3D
var camera: Camera3D

func _ready() -> void:
	_build_shell()
	_build_room_labels()
	_spawn_player()
	_build_exit()
	_build_storage_point()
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

func _block(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	parent.add_child(instance)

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
	light.light_energy = 1.2
	light.omni_range = 16
	add_child(light)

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
	label.modulate = Color(0.55, 0.88, 1.0)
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


func _build_storage_point() -> void:
	var cabinet := StaticBody3D.new()
	_block(cabinet, Vector3(1.4, 1.2, 0.65), Vector3(0, 0.6, 5.6), Color(0.12, 0.18, 0.22))
	var cabinet_collision := CollisionShape3D.new()
	var cabinet_shape := BoxShape3D.new()
	cabinet_shape.size = Vector3(1.4, 1.2, 0.65)
	cabinet_collision.shape = cabinet_shape
	cabinet_collision.position = Vector3(0, 0.6, 5.6)
	cabinet.add_child(cabinet_collision)
	add_child(cabinet)
	var storage := Area3D.new()
	storage.name = "HomeStorage"
	storage.set_script(load("res://scripts/home_storage_interaction.gd"))
	storage.position = Vector3(0, 0, 5.0)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.35
	collision.shape = shape
	storage.add_child(collision)
	add_child(storage)
