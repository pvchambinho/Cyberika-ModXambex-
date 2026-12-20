extends Node3D
## 0.10.0 — prova técnica inicial da câmera isométrica e kit urbano 3D.
## Este cenário é um laboratório de escala/iluminação, não a arte final.

const WALK_SPEED := 4.2
const CAMERA_OFFSET := Vector3(11.0, 13.0, 11.0)
var player: Node3D
var camera: Camera3D
var elapsed := 0.0
var player_material: StandardMaterial3D

func _ready() -> void:
	_build_environment()
	_build_street()
	_build_player()
	_build_camera()
	_build_hud()

func _process(delta: float) -> void:
	elapsed += delta
	_move_player(delta)
	if is_instance_valid(camera) and is_instance_valid(player):
		var target := player.global_position + CAMERA_OFFSET
		camera.global_position = camera.global_position.lerp(target, minf(delta * 4.0, 1.0))
		camera.look_at(player.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.018, 0.035, 0.085)
	sky_mat.sky_horizon_color = Color(0.12, 0.075, 0.13)
	sky_mat.ground_bottom_color = Color(0.018, 0.02, 0.035)
	sky_mat.ground_horizon_color = Color(0.09, 0.055, 0.09)
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.48, 0.68)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	key.light_energy = 1.25
	key.shadow_enabled = true
	add_child(key)

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.8, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.4
	return material

func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material, bevel: float = 0.0) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance

func _cylinder(parent: Node3D, radius: float, height: float, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance

func _build_street() -> void:
	var asphalt := _mat(Color(0.045, 0.055, 0.075), 0.12, 0.92)
	var concrete := _mat(Color(0.24, 0.25, 0.29), 0.0, 0.95)
	var dark_concrete := _mat(Color(0.095, 0.11, 0.15), 0.08, 0.82)
	var lane := _mat(Color(0.7, 0.72, 0.66), 0.0, 0.8)
	_box(self, Vector3(34.0, 0.22, 18.0), Vector3(0, -0.16, 0), asphalt)
	_box(self, Vector3(34.0, 0.32, 4.0), Vector3(0, -0.08, -11.0), concrete)
	_box(self, Vector3(34.0, 0.32, 4.0), Vector3(0, -0.08, 11.0), concrete)
	_box(self, Vector3(34.0, 0.12, 0.16), Vector3(0, 0.01, -8.85), dark_concrete)
	_box(self, Vector3(34.0, 0.12, 0.16), Vector3(0, 0.01, 8.85), dark_concrete)
	for x in range(-15, 17, 5):
		_box(self, Vector3(2.4, 0.025, 0.12), Vector3(float(x), -0.035, 0), lane)

	_build_facade(Vector3(-10.0, 0.0, -14.0), Vector3(10.0, 10.0, 6.0), Color(0.15, 0.18, 0.25), "OFICINA // 07", Color(0.1, 0.78, 0.92))
	_build_facade(Vector3(2.0, 0.0, -14.0), Vector3(11.0, 14.0, 6.0), Color(0.19, 0.15, 0.23), "MERCADO LAGUS", Color(0.95, 0.35, 0.66))
	_build_facade(Vector3(13.0, 0.0, -14.0), Vector3(9.0, 8.0, 6.0), Color(0.12, 0.2, 0.2), "TECNOLOGIA", Color(0.35, 0.88, 0.62))
	_build_facade(Vector3(-8.0, 0.0, 14.0), Vector3(12.0, 9.0, 6.0), Color(0.22, 0.17, 0.14), "RESIDENCIAL", Color(0.92, 0.65, 0.32))
	_build_facade(Vector3(7.0, 0.0, 14.0), Vector3(13.0, 12.0, 6.0), Color(0.13, 0.16, 0.24), "CENTRO DE SERVIÇOS", Color(0.18, 0.68, 0.96))

	for x in [-14.0, -4.0, 6.0, 15.0]:
		_build_streetlight(Vector3(x, 0.0, -7.0 if int(x) % 2 == 0 else 7.0))

func _build_facade(origin: Vector3, dimensions: Vector3, wall_color: Color, sign_text: String, neon_color: Color) -> void:
	var building := Node3D.new()
	building.position = origin
	add_child(building)
	var wall := _mat(wall_color, 0.22, 0.72)
	var trim := _mat(Color(0.035, 0.045, 0.07), 0.55, 0.42)
	var glass := _mat(Color(0.035, 0.13, 0.19), 0.42, 0.18, neon_color * 0.18)
	var neon := _mat(neon_color, 0.25, 0.3, neon_color)
	_box(building, dimensions, Vector3(0, dimensions.y * 0.5, 0), wall)
	_box(building, Vector3(dimensions.x + 0.3, 0.34, dimensions.z + 0.3), Vector3(0, dimensions.y + 0.17, 0), trim)
	_box(building, Vector3(dimensions.x * 0.62, 2.6, 0.12), Vector3(0, 1.65, dimensions.z * 0.5 + 0.075), trim)
	_box(building, Vector3(dimensions.x * 0.54, 2.1, 0.06), Vector3(0, 1.72, dimensions.z * 0.5 + 0.15), glass)
	_box(building, Vector3(dimensions.x * 0.7, 0.12, 0.2), Vector3(0, 3.25, dimensions.z * 0.5 + 0.18), neon)
	_box(building, Vector3(0.16, dimensions.y * 0.7, 0.12), Vector3(-dimensions.x * 0.34, dimensions.y * 0.58, dimensions.z * 0.5 + 0.08), neon)
	_box(building, Vector3(0.16, dimensions.y * 0.7, 0.12), Vector3(dimensions.x * 0.34, dimensions.y * 0.58, dimensions.z * 0.5 + 0.08), neon)
	var label := Label3D.new()
	label.text = sign_text
	label.font_size = 42
	label.pixel_size = 0.006
	label.position = Vector3(0, 4.1, dimensions.z * 0.5 + 0.22)
	label.modulate = neon_color
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	building.add_child(label)
	for window_y in range(5, int(dimensions.y) - 1, 3):
		for window_x in [-1.0, 1.0]:
			_box(building, Vector3(1.1, 1.35, 0.08), Vector3(window_x * dimensions.x * 0.25, float(window_y), dimensions.z * 0.5 + 0.08), glass)

func _build_streetlight(position: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = position
	add_child(lamp)
	var metal := _mat(Color(0.08, 0.1, 0.15), 0.72, 0.35)
	var glow := _mat(Color(0.18, 0.78, 0.94), 0.1, 0.28, Color(0.12, 0.68, 0.95))
	_cylinder(lamp, 0.09, 5.8, Vector3(0, 2.9, 0), metal)
	_box(lamp, Vector3(1.0, 0.12, 0.18), Vector3(0.42, 5.7, 0), metal)
	_box(lamp, Vector3(0.5, 0.1, 0.32), Vector3(0.72, 5.62, 0), glow)
	var light := OmniLight3D.new()
	light.position = Vector3(0.72, 5.45, 0)
	light.light_color = Color(0.14, 0.62, 0.95)
	light.light_energy = 0.8
	light.omni_range = 7.0
	lamp.add_child(light)

func _build_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0.0, 0.05, 3.0)
	add_child(player)
	var jacket := _mat(Color(0.11, 0.18, 0.27), 0.18, 0.72)
	var pants := _mat(Color(0.045, 0.055, 0.08), 0.05, 0.9)
	var skin := _mat(Color(0.57, 0.36, 0.25), 0.0, 0.8)
	var accent := _mat(Color(0.08, 0.82, 0.94), 0.25, 0.3, Color(0.05, 0.55, 0.72))
	_make_capsule(player, 0.34, 0.9, Vector3(0, 1.25, 0), jacket)
	_make_sphere(player, 0.24, Vector3(0, 1.94, 0), skin)
	_make_capsule(player, 0.13, 0.72, Vector3(-0.18, 0.48, 0), pants)
	_make_capsule(player, 0.13, 0.72, Vector3(0.18, 0.48, 0), pants)
	_make_capsule(player, 0.12, 0.66, Vector3(-0.43, 1.28, 0), jacket)
	_make_capsule(player, 0.12, 0.66, Vector3(0.43, 1.28, 0), jacket)
	_box(player, Vector3(0.7, 0.1, 0.38), Vector3(0, 1.55, -0.22), accent)
	var visor := _mat(Color(0.03, 0.12, 0.18), 0.6, 0.16, Color(0.0, 0.48, 0.72))
	_box(player, Vector3(0.32, 0.09, 0.08), Vector3(0, 1.98, -0.205), visor)

func _make_capsule(parent: Node3D, radius: float, height: float, position: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	part.mesh = mesh
	part.position = position
	part.material_override = material
	parent.add_child(part)

func _make_sphere(parent: Node3D, radius: float, position: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	part.mesh = mesh
	part.position = position
	part.material_override = material
	parent.add_child(part)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 25.0
	camera.position = CAMERA_OFFSET
	add_child(camera)
	camera.look_at(Vector3(0, 0.8, 0), Vector3.UP)
	camera.current = true

func _move_player(delta: float) -> void:
	var input_vector := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vector.length() > 0.05:
		player.position.x += input_vector.x * WALK_SPEED * delta
		player.position.z += input_vector.y * WALK_SPEED * delta
		player.position.x = clampf(player.position.x, -15.0, 15.0)
		player.position.z = clampf(player.position.z, -5.5, 5.5)
		player.rotation.y = atan2(input_vector.x, input_vector.y)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = "TOBIAS CITY  //  LAGOA DA PORTA — FUNDAÇÃO VISUAL 0.10.0"
	title.position = Vector2(28, 22)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.58, 0.91, 1.0))
	layer.add_child(title)
	var hint := Label.new()
	hint.text = "LABORATÓRIO 3D • WASD / SETAS PARA MOVIMENTAR • ARTE TEMPORÁRIA DE ESCALA"
	hint.position = Vector2(28, 54)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.82, 0.84, 0.91))
	layer.add_child(hint)
