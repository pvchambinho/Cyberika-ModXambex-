extends Node3D
## Interior comercial explorável da Galeria Centro.
## As lojas reutilizam os serviços persistentes de economia já existentes.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PORTAL_SCRIPT := preload("res://scripts/door_portal.gd")
var player: Node3D
var camera: Camera3D
var nearby_shop: Area3D

func _ready() -> void:
	_build_shell()
	_build_storefronts()
	_spawn_player()
	_build_exit()
	_build_camera()
	var touch_controls: CanvasLayer = load("res://scripts/mobile_controls.gd").new()
	touch_controls.name = "MobileControls"
	add_child(touch_controls)
	var mod_menu: CanvasLayer = load("res://scripts/modxambex_menu.gd").new()
	mod_menu.name = "ModXambexMenu"
	add_child(mod_menu)
	var game_hud: CanvasLayer = load("res://scripts/game_hud.gd").new()
	game_hud.name = "GameHUD"
	add_child(game_hud)

func _process(delta: float) -> void:
	if is_instance_valid(camera) and is_instance_valid(player):
		camera.global_position = camera.global_position.lerp(player.global_position + Vector3(11, 13, 11), minf(delta * 4.0, 1.0))
		camera.look_at(player.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	if is_instance_valid(nearby_shop) and Input.is_action_just_pressed("interact"):
		_open_shop(nearby_shop)

func _material(color: Color, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.72
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.8
	return material

func _box(parent: Node3D, name: String, size: Vector3, position: Vector3, color: Color, solid: bool = false) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = name
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.position = position
	mesh.material_override = _material(color)
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.name = name + "Collision"
		body.position = position
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)

func _build_shell() -> void:
	var floor := StaticBody3D.new()
	floor.name = "GalleryFloor"
	floor.add_to_group("gallery_interior_colliders")
	_box(floor, "GalleryFloorVisual", Vector3(22, 0.3, 16), Vector3(0, -0.15, 0), Color(0.12, 0.16, 0.2))
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(22, 0.3, 16)
	var floor_collision := CollisionShape3D.new()
	floor_collision.shape = floor_shape
	floor_collision.position = Vector3(0, -0.15, 0)
	floor.add_child(floor_collision)
	add_child(floor)
	var walls := StaticBody3D.new()
	walls.name = "GalleryWalls"
	walls.add_to_group("gallery_interior_colliders")
	for item in [
		{"name":"NorthLeft","size":Vector3(8.8,4.2,0.3),"pos":Vector3(-6.6,2.1,-8.0)},
		{"name":"NorthRight","size":Vector3(8.8,4.2,0.3),"pos":Vector3(6.6,2.1,-8.0)},
		{"name":"SouthWall","size":Vector3(22,4.2,0.3),"pos":Vector3(0,2.1,8.0)},
		{"name":"WestWall","size":Vector3(0.3,4.2,16),"pos":Vector3(-11,2.1,0)},
		{"name":"EastWall","size":Vector3(0.3,4.2,16),"pos":Vector3(11,2.1,0)}
	]:
		var shape := BoxShape3D.new()
		shape.size = item["size"]
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = item["pos"]
		walls.add_child(collision)
		_box(walls, item["name"] + "Visual", item["size"], item["pos"], Color(0.055,0.09,0.14))
	add_child(walls)
	var ceiling := MeshInstance3D.new()
	ceiling.name = "GalleryCeiling"
	var ceiling_mesh := BoxMesh.new()
	ceiling_mesh.size = Vector3(22,0.18,16)
	ceiling.mesh = ceiling_mesh
	ceiling.position = Vector3(0,4.25,0)
	ceiling.material_override = _material(Color(0.035,0.055,0.085))
	add_child(ceiling)
	var ambient := OmniLight3D.new()
	ambient.position = Vector3(0,3.7,0)
	ambient.light_color = Color(0.42,0.66,0.9)
	ambient.light_energy = 0.85
	ambient.omni_range = 19
	add_child(ambient)
	for x in [-7.0,0.0,7.0]:
		var strip := MeshInstance3D.new()
		var strip_mesh := BoxMesh.new()
		strip_mesh.size = Vector3(3.8,0.06,0.24)
		strip.mesh = strip_mesh
		strip.position = Vector3(x,4.05,0)
		strip.material_override = _material(Color(0.08,0.7,0.9),Color(0.08,0.7,0.9))
		add_child(strip)

func _build_storefronts() -> void:
	_add_store("Mercado Nexo", "shop", Vector3(-7.0,0,1.0), Color(0.12,0.62,0.82), "SUPRIMENTOS  •  EQUIPAMENTOS")
	_add_store("Café da Praça", "consumables", Vector3(0,0,1.0), Color(0.86,0.48,0.22), "CONSUMÍVEIS  •  RECUPERAÇÃO")
	_add_store("Ateliê Digital", "crafting", Vector3(7.0,0,1.0), Color(0.58,0.38,0.9), "FABRICAÇÃO  •  MELHORIAS")
	var title := Label3D.new()
	title.text = "GALERIA CENTRO  //  COMÉRCIO E SERVIÇOS"
	title.font_size = 32
	title.pixel_size = 0.012
	title.position = Vector3(0,3.55,-7.65)
	title.modulate = Color(0.55,0.9,1.0)
	title.outline_size = 7
	add_child(title)

func _add_store(store_name: String, mode: String, origin: Vector3, tint: Color, subtitle: String) -> void:
	var store := Node3D.new()
	store.name = store_name.replace(" ","") + "Store"
	store.position = origin
	store.add_to_group("gallery_storefronts")
	store.set_meta("store_name",store_name)
	store.set_meta("shop_mode",mode)
	add_child(store)
	_box(store,"Counter",Vector3(5.4,1.0,1.0),Vector3(0,0.5,-1.8),Color(0.045,0.075,0.11),true)
	_box(store,"CounterTop",Vector3(5.55,0.12,1.1),Vector3(0,1.06,-1.8),tint)
	_box(store,"BackWall",Vector3(5.8,2.8,0.22),Vector3(0,1.4,-3.65),Color(0.08,0.12,0.17),true)
	for shelf_y in [1.1,1.9,2.55]:
		_box(store,"DisplayShelf",Vector3(4.8,0.08,0.52),Vector3(0,shelf_y,-3.42),Color(0.16,0.2,0.25))
	for product_x in [-1.65,-0.55,0.55,1.65]:
		_box(store,"DisplayProduct",Vector3(0.42,0.48,0.38),Vector3(product_x,1.38,-3.08),tint)
	var sign := Label3D.new()
	sign.text = store_name.to_upper()
	sign.font_size = 24
	sign.pixel_size = 0.01
	sign.position = Vector3(0,3.1,-3.45)
	sign.modulate = tint.lightened(0.25)
	sign.outline_size = 6
	store.add_child(sign)
	var service := Label3D.new()
	service.text = subtitle
	service.font_size = 12
	service.pixel_size = 0.009
	service.position = Vector3(0,1.55,-1.15)
	service.modulate = Color(0.82,0.88,0.94)
	store.add_child(service)
	var access := Area3D.new()
	access.name = "ServiceAccess"
	access.position = Vector3(0,0,0.0)
	access.add_to_group("gallery_shop_points")
	access.set_meta("store_name",store_name)
	access.set_meta("shop_mode",mode)
	var area_shape := SphereShape3D.new()
	area_shape.radius = 2.1
	var area_collision := CollisionShape3D.new()
	area_collision.shape = area_shape
	access.add_child(area_collision)
	access.body_entered.connect(_on_shop_body_entered.bind(access))
	access.body_exited.connect(_on_shop_body_exited.bind(access))
	store.add_child(access)
	var prompt := Label3D.new()
	prompt.name = "ShopPrompt"
	prompt.text = "E  •  ABRIR SERVIÇO"
	prompt.font_size = 18
	prompt.pixel_size = 0.009
	prompt.position = Vector3(0,2.05,0.55)
	prompt.modulate = tint.lightened(0.3)
	prompt.visible = false
	store.add_child(prompt)
	access.set_meta("prompt_path",store.get_path_to(prompt))

func _on_shop_body_entered(body: Node3D, access: Area3D) -> void:
	if body.is_in_group("player"):
		nearby_shop = access
		var prompt_path: NodePath = access.get_meta("prompt_path")
		var prompt := access.get_node_or_null(prompt_path) as Label3D
		if prompt != null:
			prompt.visible = true

func _on_shop_body_exited(body: Node3D, access: Area3D) -> void:
	if body.is_in_group("player") and nearby_shop == access:
		var prompt_path: NodePath = access.get_meta("prompt_path")
		var prompt := access.get_node_or_null(prompt_path) as Label3D
		if prompt != null:
			prompt.visible = false
		nearby_shop = null

func _open_shop(access: Area3D) -> void:
	if not is_instance_valid(access):
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud == null or not hud.has_method("_open_economy_panel"):
		return
	var mode := str(access.get_meta("shop_mode","shop"))
	if mode == "consumables":
		mode = "shop"
	hud.call("_open_economy_panel",mode)
	var store_name := str(access.get_meta("store_name","LOJA"))
	if hud.has_method("_add_service_text"):
		hud.call("_add_service_text",store_name.to_upper() + " // atendimento local da Galeria Centro.")

func _spawn_player() -> void:
	player = load(PLAYER_SCENE).instantiate()
	player.scene_id = "centro_gallery_interior"
	player.position = Vector3(0,0,-5.0)
	add_child(player)

func _build_exit() -> void:
	var portal := Area3D.new()
	portal.name = "GalleryExitPortal"
	portal.set_script(PORTAL_SCRIPT)
	portal.destination_scene = "res://scenes/visual_foundation.tscn"
	portal.destination_scene_id = "lagoa_da_porta_outside"
	portal.destination_spawn = Vector3(7,0,7.5)
	portal.position = Vector3(0,0,-6.55)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0,2.5,1.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 22.0
	camera.position = Vector3(11,13,11)
	add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	var hint := Label.new()
	hint.text = "GALERIA CENTRO  •  APROXIME-SE DO BALCÃO E PRESSIONE E PARA ACESSAR"
	hint.position = Vector2(24,22)
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_color_override("font_color",Color(0.62,0.91,1.0))
	layer.add_child(hint)
