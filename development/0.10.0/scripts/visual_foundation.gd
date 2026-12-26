extends Node3D
## 0.10.0 — prova técnica inicial da câmera isométrica e kit urbano 3D.
## Fatia 3D com protagonistas humanoides, fachadas GLB detalhadas e vias em graybox otimizado.

const CAMERA_OFFSET := Vector3(11.0, 13.0, 11.0)
const CROSSING_SIGNAL_CYCLE := 10.0
const CROSSING_WALK_DURATION := 4.0
var player: Node3D
var camera: Camera3D
var crossing_signal_clock := 0.0

func _ready() -> void:
	var router_script: Script = load("res://scripts/scene_router.gd")
	var router: RefCounted = router_script.new()
	var saved_scene_id := str(SaveManager.state.get("player", {}).get("scene_id", "lagoa_da_porta_outside"))
	var start_scene_path := str(router.call("get_scene_path", saved_scene_id))
	if start_scene_path != "res://scenes/visual_foundation.tscn":
		get_tree().call_deferred("change_scene_to_file", start_scene_path)
		return
	_build_environment()
	_build_street()
	_build_continuous_world()
	_build_player()
	_spawn_raider()
	_spawn_zone_gangs()
	_build_contacts()
	_build_home_entry_portal()
	_build_centro_gallery_entry()
	_build_angel_club_entry()
	_build_camera()
	_build_hud()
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
		var target := player.global_position + CAMERA_OFFSET
		camera.global_position = camera.global_position.lerp(target, minf(delta * 4.0, 1.0))
		camera.look_at(player.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)
	# Ciclo sincronizado: seis segundos de espera e quatro segundos de travessia.
	crossing_signal_clock = fposmod(crossing_signal_clock + delta, CROSSING_SIGNAL_CYCLE)
	var walk_active := crossing_signal_clock >= CROSSING_SIGNAL_CYCLE - CROSSING_WALK_DURATION
	for signal_node in get_tree().get_nodes_in_group("pedestrian_crossing_signals"):
		if bool(signal_node.get_meta("walk_active", false)) != walk_active:
			_set_crossing_signal_phase(signal_node as Node3D, walk_active)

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

func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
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
	_box(self, Vector3(150.0, 0.22, 150.0), Vector3(0, -0.16, 0), asphalt)
	var ground_body := StaticBody3D.new()
	ground_body.position = Vector3(0.0, -0.16, 0.0)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(150.0, 0.22, 150.0)
	ground_collision.shape = ground_shape
	ground_body.add_child(ground_collision)
	add_child(ground_body)
	# Passeios precisam de colisão própria: a superfície visual fica acima do asfalto.
	for sidewalk_z in [-11.0, 11.0]:
		_box(self, Vector3(34.0, 0.32, 4.0), Vector3(0, -0.08, sidewalk_z), concrete)
		var sidewalk_body := StaticBody3D.new()
		sidewalk_body.name = "Sidewalk_%s_Collision" % str(sidewalk_z).replace("-", "N")
		sidewalk_body.position = Vector3(0.0, -0.08, sidewalk_z)
		sidewalk_body.add_to_group("street_walkway_colliders")
		var sidewalk_shape := BoxShape3D.new()
		sidewalk_shape.size = Vector3(34.0, 0.32, 4.0)
		var sidewalk_collision := CollisionShape3D.new()
		sidewalk_collision.shape = sidewalk_shape
		sidewalk_body.add_child(sidewalk_collision)
		add_child(sidewalk_body)
	# Limites invisíveis mantêm o personagem dentro da fatia jogável até a expansão das ruas.
	_add_world_boundary("WestBoundary", Vector3(-75.2, 1.25, 0.0), Vector3(0.4, 2.5, 150.4))
	_add_world_boundary("EastBoundary", Vector3(75.2, 1.25, 0.0), Vector3(0.4, 2.5, 150.4))
	_add_world_boundary("NorthBoundary", Vector3(0.0, 1.25, -75.2), Vector3(150.4, 2.5, 0.4))
	_add_world_boundary("SouthBoundary", Vector3(0.0, 1.25, 75.2), Vector3(150.4, 2.5, 0.4))
	_box(self, Vector3(34.0, 0.12, 0.16), Vector3(0, 0.01, -8.85), dark_concrete)
	_box(self, Vector3(34.0, 0.12, 0.16), Vector3(0, 0.01, 8.85), dark_concrete)
	for x in range(-15, 17, 5):
		_box(self, Vector3(2.4, 0.025, 0.12), Vector3(float(x), -0.035, 0), lane)
	_build_pedestrian_crossings(lane)
	_build_crossing_signals()
	_build_sidewalk_tactile_pavings()

	_build_building_asset("res://art/environment/street/centro_civic_hub.glb", Vector3(-10.0, 0.0, -14.0), Vector3(0.95, 1.0, 0.95), 0.0, Vector3(10.5, 9.2, 6.4))
	_build_building_asset("res://art/environment/street/centro_commercial.glb", Vector3(2.0, 0.0, -14.0), Vector3(1.0, 1.0, 1.0), 0.0, Vector3(10.0, 8.5, 6.2))
	_build_building_asset("res://art/environment/street/lagoa_residential.glb", Vector3(13.0, 0.0, -14.0), Vector3(0.9, 1.0, 0.9), 0.0, Vector3(9.0, 10.5, 6.0))
	_build_building_asset("res://art/environment/street/richelieu_atelier.glb", Vector3(-8.0, 0.0, 14.0), Vector3(1.0, 1.0, 1.0), PI, Vector3(9.5, 8.2, 6.2))
	_build_building_asset("res://art/environment/street/centro_residential_gallery.glb", Vector3(7.0, 0.0, 14.0), Vector3(1.0, 1.0, 1.0), PI, Vector3(10.5, 9.2, 6.4))
	# Anexo comercial ocupa o vão entre o ateliê e a galeria, sem sobrepor envelopes físicos.
	_build_building_asset("res://art/environment/street/centro_gallery_annex.glb", Vector3(-0.75, 0.0, 14.0), Vector3(1.0, 1.0, 1.0), PI, Vector3(4.5, 9.2, 6.4))

	for x in [-14.0, -4.0, 6.0, 15.0]:
		_build_streetlight(Vector3(x, 0.0, -7.0 if int(x) % 2 == 0 else 7.0))
	_build_street_props()
	_build_market_stall()
	_build_transit_shelter()
	_build_sidewalk_planters()
	_build_search_containers()




func _build_sidewalk_tactile_pavings() -> void:
	# Piso tátil visual marca o alinhamento das duas travessias nos dois passeios.
	# Relevo baixo e contraste âmbar/escuro preservam leitura na câmera isométrica.
	var base_material := _mat(Color(0.16, 0.19, 0.21), 0.12, 0.88)
	var stud_material := _mat(Color(0.88, 0.58, 0.19), 0.08, 0.72, Color(0.24, 0.11, 0.025))
	var panel_index := 0
	for crossing_x in [-6.0, 6.0]:
		for sidewalk_side in [-1.0, 1.0]:
			panel_index += 1
			var panel := Node3D.new()
			panel.name = "SidewalkTactilePaving_%02d" % panel_index
			panel.position = Vector3(crossing_x, 0.0, sidewalk_side * 9.55)
			panel.add_to_group("sidewalk_tactile_pavings")
			add_child(panel)
			var surface := _box(panel, Vector3(1.65, 0.035, 0.72), Vector3(0.0, 0.105, 0.0), base_material)
			surface.name = "TactilePavingSurface"
			for row in range(3):
				for column in range(5):
					var stud := _box(
						panel,
						Vector3(0.105, 0.035, 0.105),
						Vector3(-0.60 + float(column) * 0.30, 0.14, -0.22 + float(row) * 0.22),
						stud_material
					)
					stud.name = "TactileStud_%02d_%02d" % [row + 1, column + 1]


func _build_textile_craft_stall(parent: Node3D) -> void:
	# Banca de artesanato têxtil: referência cotidiana à tradição de bordado local.
	# Implantação lateral mantém o eixo da praça e o quiosque de serviços livres.
	var stall := Node3D.new()
	stall.name = "TextileCraftStall_Centro"
	stall.position = Vector3(-5.35, 0.0, -1.35)
	stall.add_to_group("textile_craft_stalls")
	parent.add_child(stall)
	var timber := _mat(Color(0.24, 0.14, 0.09), 0.08, 0.78)
	var cream := _mat(Color(0.88, 0.78, 0.61), 0.0, 0.86)
	var terracotta := _mat(Color(0.66, 0.25, 0.16), 0.0, 0.82)
	var indigo := _mat(Color(0.12, 0.19, 0.34), 0.04, 0.76)
	var glass := _mat(Color(0.12, 0.28, 0.32), 0.48, 0.28, Color(0.025, 0.11, 0.14))
	var warm := _mat(Color(0.95, 0.62, 0.28), 0.08, 0.48, Color(0.5, 0.2, 0.045))
	# Estrutura leve de madeira, com cobertura de lona em faixas.
	for x in [-1.55, 1.55]:
		for z in [-1.05, 1.05]:
			_box(stall, Vector3(0.13, 2.55, 0.13), Vector3(x, 1.275, z), timber)
	_box(stall, Vector3(3.45, 0.16, 2.45), Vector3(0.0, 2.55, 0.0), timber)
	for stripe in range(7):
		var awning := _box(stall, Vector3(0.48, 0.12, 2.3), Vector3(-1.44 + float(stripe) * 0.48, 2.68, 0.0), terracotta if stripe % 2 == 0 else cream)
		awning.name = "TextileAwningStripe_%02d" % (stripe + 1)
	# Painel de exposição com amostras de bordado em cores tradicionais.
	_box(stall, Vector3(2.65, 1.18, 0.10), Vector3(0.0, 1.62, -1.08), timber)
	for sample in range(3):
		var fabric := _box(stall, Vector3(0.68, 0.78, 0.045), Vector3(-0.78 + float(sample) * 0.78, 1.66, -1.005), [cream, indigo, terracotta][sample])
		fabric.name = "EmbroiderySample_%02d" % (sample + 1)
		_box(stall, Vector3(0.48, 0.035, 0.055), Vector3(-0.78 + float(sample) * 0.78, 1.66, -0.965), warm)
	# Balcão frontal e peças têxteis dobradas para leitura em câmera isométrica.
	_box(stall, Vector3(3.05, 0.82, 0.62), Vector3(0.0, 0.62, 0.55), timber)
	for stack in range(3):
		_box(stall, Vector3(0.62, 0.12, 0.42), Vector3(-0.78 + float(stack) * 0.78, 1.09, 0.48), [cream, indigo, terracotta][stack])
	var sign := Label3D.new()
	sign.name = "TextileCraftSign"
	sign.text = "RENDA & RICHELIEU\nFEIRA LOCAL"
	sign.font_size = 18
	sign.pixel_size = 0.009
	sign.position = Vector3(0.0, 2.12, 1.19)
	sign.modulate = Color(1.0, 0.84, 0.62)
	stall.add_child(sign)
	_box(stall, Vector3(2.75, 0.08, 0.08), Vector3(0.0, 2.34, 1.15), terracotta)
	var display_light := OmniLight3D.new()
	display_light.name = "TextileCraftLight"
	display_light.position = Vector3(0.0, 2.25, 0.0)
	display_light.light_color = Color(1.0, 0.62, 0.34)
	display_light.light_energy = 0.48
	display_light.omni_range = 4.5
	stall.add_child(display_light)
	var body := StaticBody3D.new()
	body.name = "TextileCraftStallCollision"
	body.position = Vector3(0.0, 1.05, -1.16)
	body.add_to_group("textile_stall_colliders")
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(3.35, 2.1, 0.24)
	shape.shape = bounds
	body.add_child(shape)
	stall.add_child(body)

	# Módulo complementar da feira: moldura frontal, testeira e iluminação de balcão.
	var stall_facade := Node3D.new()
	stall_facade.name = "TextileFacadeModule_Centro"
	stall_facade.add_to_group("center_facade_modules")
	stall_facade.set_meta("facade_type", "textile_market")
	stall.add_child(stall_facade)
	_box(stall_facade, Vector3(3.34, 0.16, 0.18), Vector3(0.0, 2.84, 1.12), timber).name = "TextileFacadeHeader"
	_box(stall_facade, Vector3(3.12, 0.06, 0.08), Vector3(0.0, 2.94, 1.22), warm).name = "TextileFacadeLight"
	for x in [-1.62, 1.62]:
		_box(stall_facade, Vector3(0.12, 2.55, 0.12), Vector3(x, 1.28, 1.10), timber)
	for sample_index in range(4):
		var sample_frame := _box(stall_facade, Vector3(0.56, 0.68, 0.055), Vector3(-1.05 + float(sample_index) * 0.70, 1.62, 1.16), cream)
		sample_frame.name = "TextileFacadeSampleFrame_%02d" % (sample_index + 1)
		_box(stall_facade, Vector3(0.42, 0.52, 0.025), Vector3(-1.05 + float(sample_index) * 0.70, 1.62, 1.205), [indigo, terracotta, cream, glass][sample_index])
	stall_facade.set_meta("visual_only", true)

func _build_pedestrian_crossings(stripe_material: Material) -> void:
	# Duas faixas de pedestres conectam os passeios ao eixo comercial central.
	# As listras são malhas visíveis e ficam ligeiramente acima do asfalto.
	for crossing_index in range(2):
		var crossing := Node3D.new()
		crossing.name = "PedestrianCrossing_%02d" % (crossing_index + 1)
		crossing.add_to_group("pedestrian_crossings")
		crossing.position = Vector3(-6.0 if crossing_index == 0 else 6.0, 0.0, 0.0)
		add_child(crossing)
		for stripe_index in range(7):
			var stripe := _box(
				crossing,
				Vector3(0.34, 0.035, 18.4),
				Vector3(float(stripe_index - 3) * 0.82, 0.025, 0.0),
				stripe_material
			)
			stripe.name = "CrosswalkStripe_%02d" % (stripe_index + 1)
			stripe.add_to_group("pedestrian_crossing_stripes")



func _build_crossing_signals() -> void:
	# Quatro sinalizadores sincronizados: vermelho/WAIT e verde/WALK alternam em ciclo.
	var post_material := _mat(Color(0.035, 0.045, 0.065), 0.68, 0.38)
	var housing_material := _mat(Color(0.06, 0.075, 0.1), 0.55, 0.42)
	var stop_active := _mat(Color(0.72, 0.08, 0.1), 0.12, 0.32, Color(1.0, 0.035, 0.045))
	var stop_inactive := _mat(Color(0.12, 0.025, 0.035), 0.12, 0.42)
	var walk_active := _mat(Color(0.08, 0.72, 0.48), 0.15, 0.28, Color(0.05, 0.9, 0.48))
	var walk_inactive := _mat(Color(0.015, 0.12, 0.075), 0.12, 0.42)
	for crossing_index in range(2):
		var crossing_x := -6.0 if crossing_index == 0 else 6.0
		for side in [-1.0, 1.0]:
			var signal_node := Node3D.new()
			signal_node.name = "PedestrianSignal_%02d_%s" % [crossing_index + 1, "North" if side < 0.0 else "South"]
			signal_node.position = Vector3(crossing_x + 3.2, 0.0, side * 10.8)
			signal_node.add_to_group("pedestrian_crossing_signals")
			var signal_asset_scene: PackedScene = load("res://art/environment/street/pedestrian_signal.glb")
			if signal_asset_scene == null:
				push_error("Módulo GLB de sinalização de pedestres não foi importado.")
			else:
				var signal_asset: Node3D = signal_asset_scene.instantiate()
				signal_asset.name = "PedestrianSignalAsset"
				signal_asset.scale = Vector3.ONE * 0.82
				signal_asset.rotation.y = PI if side < 0.0 else 0.0
				signal_node.add_child(signal_asset)
			signal_node.set_meta("stop_active_material", stop_active)
			signal_node.set_meta("stop_inactive_material", stop_inactive)
			signal_node.set_meta("walk_active_material", walk_active)
			signal_node.set_meta("walk_inactive_material", walk_inactive)
			add_child(signal_node)
			_cylinder(signal_node, 0.065, 2.25, Vector3(0.0, 1.125, 0.0), post_material)
			_box(signal_node, Vector3(0.48, 0.72, 0.22), Vector3(0.0, 2.48, -side * 0.12), housing_material)
			var stop_lamp := _box(signal_node, Vector3(0.25, 0.25, 0.08), Vector3(0.0, 2.62, -side * 0.245), stop_inactive)
			stop_lamp.name = "StopLamp"
			var walk_lamp := _box(signal_node, Vector3(0.25, 0.25, 0.08), Vector3(0.0, 2.32, -side * 0.245), walk_inactive)
			walk_lamp.name = "WalkLamp"
			var label := Label3D.new()
			label.name = "PhaseLabel"
			label.text = "WAIT"
			label.font_size = 14
			label.pixel_size = 0.008
			label.position = Vector3(0.0, 1.98, -side * 0.25)
			label.modulate = Color(1.0, 0.35, 0.38)
			signal_node.add_child(label)
			_set_crossing_signal_phase(signal_node, false)

func _set_crossing_signal_phase(signal_node: Node3D, walk_active: bool) -> void:
	var stop_lamp := signal_node.get_node_or_null("StopLamp") as MeshInstance3D
	var walk_lamp := signal_node.get_node_or_null("WalkLamp") as MeshInstance3D
	var label := signal_node.get_node_or_null("PhaseLabel") as Label3D
	if stop_lamp == null or walk_lamp == null or label == null:
		return
	stop_lamp.material_override = signal_node.get_meta("stop_inactive_material") if walk_active else signal_node.get_meta("stop_active_material")
	walk_lamp.material_override = signal_node.get_meta("walk_active_material") if walk_active else signal_node.get_meta("walk_inactive_material")
	label.text = "WALK" if walk_active else "WAIT"
	label.modulate = Color(0.35, 1.0, 0.72) if walk_active else Color(1.0, 0.35, 0.38)
	signal_node.set_meta("walk_active", walk_active)

func _build_continuous_world() -> void:
	# Mapa graybox contínuo: Centro no núcleo e quatro zonas cardeais conectadas
	# por avenidas abertas. A divisão é ficcional/abstrata; bairros reais seguem
	# sem atribuição até validação cartográfica independente.
	var road_material := _mat(Color(0.035, 0.045, 0.062), 0.12, 0.94)
	var center_material := _mat(Color(0.12, 0.15, 0.19), 0.12, 0.88)
	var zone_materials := [
		_mat(Color(0.13, 0.17, 0.22), 0.08, 0.92),
		_mat(Color(0.20, 0.14, 0.10), 0.08, 0.92),
		_mat(Color(0.13, 0.11, 0.20), 0.08, 0.92),
		_mat(Color(0.08, 0.17, 0.17), 0.08, 0.92)
	]
	# Avenidas contínuas norte-sul e leste-oeste; não há teleporte entre zonas.
	var north_south := _box(self, Vector3(9.0, 0.08, 150.0), Vector3(0.0, 0.015, 0.0), road_material)
	north_south.add_to_group("world_roads")
	var east_west := _box(self, Vector3(150.0, 0.08, 9.0), Vector3(0.0, 0.016, 0.0), road_material)
	east_west.add_to_group("world_roads")
	# Núcleo comercial central.
	var center := Node3D.new()
	center.name = "Region_Centro"
	center.position = Vector3.ZERO
	center.add_to_group("world_regions")
	center.add_to_group("world_region_center")
	add_child(center)
	_box(center, Vector3(28.0, 0.06, 28.0), Vector3(0.0, 0.02, 0.0), center_material)
	_build_center_paving_modules(center)
	_add_region_label(center, "CENTRO", "NÚCLEO COMERCIAL // HUB CENTRAL", Color(0.55, 0.88, 1.0))
	_build_civic_plaza(center)
	_build_textile_craft_stall(center)
	_build_clinic_front(center)
	_build_civic_streetscape(center)
	_build_civic_shade_trees(center)
	_build_civic_textile_art(center)
	# Zonas e facções ficam em posições cardeais e ligadas ao mesmo piso.
	var zones := [
		{"id":"zone_a","name":"ZONA NORTE","faction":"CONSÓRCIO VÉRTICE","gangs":"CÃES DE VIDRO  •  LINHA DE CHOQUE","position":Vector3(0,0,-50),"color":Color(0.28,0.72,0.95),"material":zone_materials[0]},
		{"id":"zone_b","name":"ZONA LESTE","faction":"LIGA DA FERRUGEM","gangs":"FORJA BAIXA  •  MARTELO CINZA","position":Vector3(50,0,0),"color":Color(0.94,0.52,0.28),"material":zone_materials[1]},
		{"id":"zone_c","name":"ZONA SUL","faction":"COLETIVO NÉBULA","gangs":"SINAL FANTASMA  •  MÁSCARAS DE DADOS","position":Vector3(0,0,50),"color":Color(0.68,0.48,0.96),"material":zone_materials[2]},
		{"id":"zone_d","name":"ZONA OESTE","faction":"CLÃ DA MARÉ","gangs":"CAIS SECO  •  DENTES DO RIO","position":Vector3(-50,0,0),"color":Color(0.30,0.82,0.68),"material":zone_materials[3]}
	]
	for zone in zones:
		var region := Node3D.new()
		region.name = "Region_" + str(zone["id"])
		region.position = zone["position"]
		region.add_to_group("world_regions")
		region.add_to_group("world_faction_zones")
		region.set_meta("zone_id", str(zone["id"]))
		region.set_meta("faction_name", str(zone["faction"]))
		add_child(region)
		_box(region, Vector3(34.0, 0.06, 34.0), Vector3.ZERO, zone["material"])
		_add_region_label(region, str(zone["name"]), str(zone["faction"]) + "\n" + str(zone["gangs"]), zone["color"])
		_build_zone_gate(region, str(zone["faction"]), zone["color"])
		_build_zone_landmark(region, str(zone["id"]), str(zone["name"]), zone["color"])
		_build_zone_block_buildings(region, str(zone["id"]), zone["color"])
		_build_zone_faction_banners(region, str(zone["id"]), str(zone["faction"]), zone["color"])
		_build_zone_streetscape(region, str(zone["id"]), zone["color"])
		_build_zone_street_lighting(region, str(zone["id"]), zone["color"])
		_build_zone_public_furniture(region, str(zone["id"]), zone["color"])
		_build_zone_storm_drains(region, str(zone["id"]), zone["color"])
		_build_zone_wayfinding(region, str(zone["id"]), str(zone["name"]), str(zone["faction"]), zone["color"])
		_build_zone_identity_totem(region, str(zone["id"]), str(zone["faction"]), zone["color"])
		_build_zone_signature_installation(region, str(zone["id"]), zone["color"])
		_build_zone_entry_markings(region, str(zone["id"]), zone["color"])
	# A malha de solo e seus limites são identificáveis para testes e futuras expansões.
	for ground in get_children():
		if ground is MeshInstance3D:
			var ground_mesh := (ground as MeshInstance3D).mesh as BoxMesh
			if ground_mesh != null and ground_mesh.size.is_equal_approx(Vector3(150.0, 0.22, 150.0)):
				ground.add_to_group("continuous_world_ground")
	for body in get_children():
		if body is StaticBody3D and body.position == Vector3(0.0, -0.16, 0.0):
			body.name = "ContinuousWorldGroundCollision"
			body.add_to_group("continuous_world_ground_collision")


func _spawn_zone_gangs() -> void:
	var roster_file := FileAccess.open("res://data/world/faction_roster_draft.json", FileAccess.READ)
	if roster_file == null:
		push_error("Roster de facções indisponível; patrulhas territoriais não foram criadas.")
		return
	var roster = JSON.parse_string(roster_file.get_as_text())
	roster_file.close()
	if not roster is Dictionary:
		push_error("Roster de facções inválido; patrulhas territoriais não foram criadas.")
		return
	var factions_by_id: Dictionary = {}
	var palette := {
		"faction_a": Color(0.28, 0.72, 0.95),
		"faction_b": Color(0.94, 0.52, 0.28),
		"faction_c": Color(0.68, 0.48, 0.96),
		"faction_d": Color(0.30, 0.82, 0.68)
	}
	for faction in roster.get("factions", []):
		if faction is Dictionary:
			factions_by_id[str(faction.get("id", ""))] = str(faction.get("name", "Facção"))
	var zone_origins := {
		"zone_a": Vector3(0.0, 0.0, -50.0),
		"zone_b": Vector3(50.0, 0.0, 0.0),
		"zone_c": Vector3(0.0, 0.0, 50.0),
		"zone_d": Vector3(-50.0, 0.0, 0.0)
	}
	var archetype_stats := {
		"scout": {"health":65,"speed":3.2,"damage":6},
		"armored_guard": {"health":130,"speed":1.8,"damage":10},
		"technician": {"health":80,"speed":2.0,"damage":8},
		"bruiser": {"health":150,"speed":1.7,"damage":12},
		"disruptor": {"health":70,"speed":2.8,"damage":7},
		"infiltrator": {"health":75,"speed":3.1,"damage":9},
		"roadblocker": {"health":120,"speed":1.6,"damage":10},
		"raider": {"health":90,"speed":2.5,"damage":8}
	}
	var zone_slots: Dictionary = {}
	var packed: PackedScene = load("res://scenes/raider.tscn")
	if packed == null:
		push_error("Cena-base de patrulha não foi carregada.")
		return
	for gang in roster.get("gangs", []):
		if not gang is Dictionary:
			continue
		var gang_id := str(gang.get("id", ""))
		var zone_id := str(gang.get("zone_id", ""))
		var faction_id := str(gang.get("faction_id", ""))
		if gang_id.is_empty() or not zone_origins.has(zone_id):
			continue
		var slot := int(zone_slots.get(zone_id, 0))
		zone_slots[zone_id] = slot + 1
		var patrol := packed.instantiate() as CharacterBody3D
		patrol.name = "GangPatrol_" + gang_id
		patrol.set("gang_id", gang_id)
		patrol.set("gang_name", str(gang.get("name", "Patrulha")))
		patrol.set("faction_name", str(factions_by_id.get(faction_id, "Facção")))
		patrol.set("gang_color", palette.get(faction_id, Color(0.8, 0.8, 0.8)))
		var archetype := str(gang.get("combat_archetype", "raider"))
		patrol.set("combat_archetype", archetype)
		var stats: Dictionary = archetype_stats.get(archetype, archetype_stats["raider"])
		patrol.set("max_health", int(stats.get("health", 90)))
		patrol.set("move_speed", float(stats.get("speed", 2.25)))
		patrol.set("attack_damage", int(stats.get("damage", 8)))
		var side := -8.0 if slot == 0 else 8.0
		patrol.position = zone_origins[zone_id] + Vector3(side, 0.0, 7.0)
		patrol.add_to_group("faction_gang_members")
		patrol.set_meta("zone_id", zone_id)
		patrol.set_meta("faction_id", faction_id)
		add_child(patrol)


func _build_zone_block_buildings(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Pequenas quadras habitadas ampliam a densidade arquitetônica para além dos
	# dois marcos centrais de cada território, preservando o corredor de entrada.
	var shell := _mat(Color(0.075, 0.09, 0.12), 0.12, 0.88)
	var trim := _mat(Color(0.19, 0.23, 0.27), 0.68, 0.38)
	var glass := _mat(Color(0.018, 0.11, 0.15), 0.58, 0.2, tint * 0.16)
	var glow := _mat(tint.lightened(0.12), 0.24, 0.28, tint * 0.78)
	var warm := _mat(Color(0.82, 0.48, 0.22), 0.12, 0.42, Color(0.42, 0.16, 0.035))
	var vent_dark := _mat(Color(0.025, 0.035, 0.055), 0.52, 0.48)
	var positions := [
		Vector3(-12.0, 0.0, -13.0),
		Vector3(12.0, 0.0, -13.0),
		Vector3(-12.0, 0.0, 13.0),
		Vector3(12.0, 0.0, 13.0)
	]
	for index in range(positions.size()):
		var building := Node3D.new()
		building.name = "ZoneBlockBuilding_%s_%02d" % [zone_id, index + 1]
		building.position = positions[index]
		building.add_to_group("zone_block_buildings")
		building.set_meta("zone_id", zone_id)
		building.set_meta("block_index", index + 1)
		parent.add_child(building)
		var width := 4.6 + float(index % 2) * 0.5
		var depth := 3.6
		var height := 4.8 + float((index + (1 if zone_id == "zone_c" else 0)) % 3) * 0.85
		_box(building, Vector3(width, height, depth), Vector3(0.0, height * 0.5, 0.0), shell)
		_box(building, Vector3(width + 0.22, 0.16, depth + 0.22), Vector3(0.0, height + 0.08, 0.0), trim)
		_box(building, Vector3(width * 0.82, 0.10, 0.12), Vector3(0.0, height * 0.48, depth * 0.5 + 0.075), glow)
		for window_index in range(2):
			var window_x := -width * 0.27 if window_index == 0 else width * 0.27
			_box(building, Vector3(0.92, 1.05, 0.08), Vector3(window_x, height * 0.68, depth * 0.5 + 0.055), glass)
			_box(building, Vector3(1.02, 0.075, 0.12), Vector3(window_x, height * 0.68 - 0.56, depth * 0.5 + 0.10), trim)

		# Caixilharia, soleiras e marquise dão profundidade à fachada na câmera isométrica.
		for window_index in range(2):
			var window_x := -width * 0.27 if window_index == 0 else width * 0.27
			_box(building, Vector3(0.075, 1.12, 0.10), Vector3(window_x, height * 0.68, depth * 0.5 + 0.115), trim)
			_box(building, Vector3(0.98, 0.065, 0.12), Vector3(window_x, height * 0.68 + 0.54, depth * 0.5 + 0.115), trim)
			_box(building, Vector3(1.02, 0.10, 0.16), Vector3(window_x, height * 0.68 - 0.60, depth * 0.5 + 0.13), warm)
		var storefront_canopy := _box(building, Vector3(width * 0.66, 0.12, 0.72), Vector3(0.0, 2.08, depth * 0.5 + 0.42), glow)
		storefront_canopy.name = "BlockStorefrontCanopy"
		for canopy_stripe in range(5):
			_box(building, Vector3(0.055, 0.035, 0.58), Vector3(-width * 0.27 + float(canopy_stripe) * width * 0.135, 2.16, depth * 0.5 + 0.43), warm if canopy_stripe % 2 == 0 else trim)
		_box(building, Vector3(0.10, 0.72, 0.12), Vector3(-width * 0.43, 1.92, depth * 0.5 + 0.16), trim)
		_box(building, Vector3(0.10, 0.72, 0.12), Vector3(width * 0.43, 1.92, depth * 0.5 + 0.16), trim)
		var address_plate := _box(building, Vector3(0.52, 0.28, 0.075), Vector3(width * 0.36, 2.42, depth * 0.5 + 0.17), trim)
		address_plate.name = "BlockAddressPlate"
		var address_label := Label3D.new()
		address_label.name = "BlockAddressNumber"
		address_label.text = "%02d" % (index + 1)
		address_label.font_size = 15
		address_label.pixel_size = 0.006
		address_label.position = Vector3(width * 0.36, 2.39, depth * 0.5 + 0.215)
		address_label.modulate = tint.lightened(0.42)
		address_label.outline_size = 3
		building.add_child(address_label)
		var entrance := _box(building, Vector3(0.82, 1.72, 0.09), Vector3(0.0, 0.88, depth * 0.5 + 0.06), trim)
		entrance.name = "BlockEntranceFrame"
		_box(building, Vector3(0.62, 1.48, 0.055), Vector3(0.0, 0.84, depth * 0.5 + 0.12), glass)
		# Marquise, montantes e unidades de climatização dão escala de rua às quadras.
		var canopy := _box(building, Vector3(width * 0.48, 0.14, 0.78), Vector3(0.0, 1.92, depth * 0.5 + 0.38), glow)
		canopy.name = "BlockEntranceCanopy"
		for support_x in [-width * 0.21, width * 0.21]:
			_box(building, Vector3(0.075, 0.58, 0.075), Vector3(support_x, 1.62, depth * 0.5 + 0.64), trim)
		for ac_index in range(2):
			var ac_window_x := -width * 0.27 if ac_index == 0 else width * 0.27
			var ac_unit := _box(building, Vector3(0.54, 0.30, 0.34), Vector3(ac_window_x, height * 0.49, depth * 0.5 + 0.19), trim)
			ac_unit.name = "BlockACUnit_%02d" % (ac_index + 1)
			for vent_index in range(3):
				_box(building, Vector3(0.38, 0.025, 0.035), Vector3(ac_window_x, height * 0.49 - 0.075 + float(vent_index) * 0.075, depth * 0.5 + 0.37), vent_dark)
		_box(building, Vector3(width * 0.72, 0.08, 0.24), Vector3(0.0, height + 0.25, 0.0), glow)
		var sign := Label3D.new()
		sign.name = "BlockFacadeSign"
		sign.text = ["MÓDULO 01", "SERVIÇOS", "MORADIA", "OFICINA"][index]
		sign.font_size = 11
		sign.pixel_size = 0.006
		sign.position = Vector3(0.0, height - 0.45, depth * 0.5 + 0.14)
		sign.modulate = tint.lightened(0.28)
		sign.outline_size = 4
		building.add_child(sign)
		# Caixas técnicas e dutos curtos variam a silhueta dos telhados.
		_box(building, Vector3(0.82, 0.52, 0.72), Vector3(width * 0.28, height + 0.40, -0.55), trim)
		_box(building, Vector3(0.12, 0.68, 0.12), Vector3(-width * 0.30, height + 0.40, -0.55), warm)
		var collision_body := StaticBody3D.new()
		collision_body.name = building.name + "_Collision"
		collision_body.position = Vector3(0.0, height * 0.5, 0.0)
		collision_body.add_to_group("zone_block_building_colliders")
		var collision_shape := BoxShape3D.new()
		collision_shape.size = Vector3(width, height, depth)
		var collision := CollisionShape3D.new()
		collision.shape = collision_shape
		collision_body.add_child(collision)
		building.add_child(collision_body)



func _build_zone_public_furniture(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Bancos e lixeiras modulares completam a escala de rua de cada território.
	# Os dois elementos ficam na borda sul da quadra, fora do corredor de entrada.
	var placements := [
		{"asset": "res://art/environment/street/street_bench.glb", "name": "ZoneBench", "position": Vector3(-5.0, 0.0, 15.0), "scale": Vector3(1.15, 1.0, 1.0), "collision": Vector3(2.0, 1.15, 0.85)},
		{"asset": "res://art/environment/street/street_bin.glb", "name": "ZoneBin", "position": Vector3(5.0, 0.0, 15.0), "scale": Vector3(0.9, 1.0, 0.9), "collision": Vector3(0.85, 1.35, 0.85)}
	]
	for placement in placements:
		var packed: PackedScene = load(str(placement["asset"]))
		if packed == null:
			push_error("Mobiliário territorial não foi importado: " + str(placement["asset"]))
			continue
		var prop := packed.instantiate() as Node3D
		prop.name = "%s_%s" % [str(placement["name"]), zone_id]
		prop.position = placement["position"]
		prop.scale = placement["scale"]
		prop.add_to_group("zone_public_furniture")
		prop.set_meta("zone_id", zone_id)
		parent.add_child(prop)
		var body := StaticBody3D.new()
		body.name = prop.name + "_Collision"
		body.position = prop.position + Vector3(0.0, float(placement["collision"].y) * 0.5, 0.0)
		body.add_to_group("zone_public_furniture_colliders")
		body.set_meta("zone_id", zone_id)
		var shape := BoxShape3D.new()
		shape.size = placement["collision"]
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)


	# Terminal público de orientação e serviços, separado dos assentos e lixeiras.
	# A tela e o volume físico acompanham a identidade de cada território.
	var terminal_scene: PackedScene = load("res://art/environment/street/public_terminal.glb")
	if terminal_scene == null:
		push_error("Terminal público territorial não foi importado.")
	else:
		var terminal := terminal_scene.instantiate() as Node3D
		terminal.name = "ZonePublicTerminal_" + zone_id
		terminal.position = Vector3(0.0, 0.0, 15.0)
		terminal.scale = Vector3(0.72, 0.82, 0.72)
		terminal.add_to_group("zone_public_information_terminals")
		terminal.set_meta("zone_id", zone_id)
		parent.add_child(terminal)
		var screen_glow := _mat(tint.lightened(0.18), 0.2, 0.28, tint * 0.75)
		var terminal_label := Label3D.new()
		terminal_label.name = "ZoneTerminalLabel"
		var zone_display_names := {"zone_a": "NORTE", "zone_b": "LESTE", "zone_c": "SUL", "zone_d": "OESTE"}
		terminal_label.text = "REDE PUBLICA\n" + str(zone_display_names.get(zone_id, zone_id.to_upper()))
		terminal_label.font_size = 12
		terminal_label.pixel_size = 0.006
		terminal_label.position = Vector3(0.0, 2.05, 0.43)
		terminal_label.modulate = tint.lightened(0.25)
		terminal_label.outline_size = 4
		terminal.add_child(terminal_label)
		var status_bar := _box(terminal, Vector3(0.42, 0.045, 0.035), Vector3(0.0, 1.72, 0.46), screen_glow)
		status_bar.name = "ZoneTerminalStatusLight"
		var terminal_body := StaticBody3D.new()
		terminal_body.name = terminal.name + "_Collision"
		terminal_body.position = terminal.position + Vector3(0.0, 0.82, 0.0)
		terminal_body.add_to_group("zone_public_information_terminal_colliders")
		terminal_body.set_meta("zone_id", zone_id)
		var terminal_shape := BoxShape3D.new()
		terminal_shape.size = Vector3(0.72, 1.64, 0.68)
		var terminal_collision := CollisionShape3D.new()
		terminal_collision.name = "TerminalCollisionShape"
		terminal_collision.shape = terminal_shape
		terminal_body.add_child(terminal_collision)
		if terminal_collision.shape == null:
			push_error("Forma física do terminal público não foi configurada: " + zone_id)
		parent.add_child(terminal_body)

func _build_zone_street_lighting(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Dois postes urbanos originais iluminam as bordas laterais de cada território.
	# A distribuição evita os corredores centrais e mantém colisões independentes.
	var lamp_scene: PackedScene = load("res://art/environment/street/street_lamp.glb")
	if lamp_scene == null:
		push_error("Poste urbano modular não foi importado: " + zone_id)
		return
	var lighting := Node3D.new()
	lighting.name = "StreetLighting_" + zone_id
	lighting.add_to_group("zone_street_lighting")
	lighting.set_meta("zone_id", zone_id)
	parent.add_child(lighting)
	var anchors := [Vector3(-15.0, 0.0, 0.0), Vector3(15.0, 0.0, 0.0)]
	for index in range(anchors.size()):
		var lamp := lamp_scene.instantiate() as Node3D
		lamp.name = "StreetLamp_%s_%02d" % [zone_id, index + 1]
		lamp.position = anchors[index]
		lamp.scale = Vector3(0.82, 0.82, 0.82)
		lamp.add_to_group("zone_street_lamps")
		lamp.set_meta("zone_id", zone_id)
		lighting.add_child(lamp)
		var fixture_light := OmniLight3D.new()
		fixture_light.name = "StreetLampLight"
		fixture_light.position = Vector3(0.0, 4.15, 0.0)
		fixture_light.light_color = tint.lightened(0.22)
		fixture_light.light_energy = 0.72
		fixture_light.omni_range = 9.0
		fixture_light.omni_attenuation = 1.35
		lamp.add_child(fixture_light)
		var lamp_body := StaticBody3D.new()
		lamp_body.name = "StreetLampCollision"
		lamp_body.position = Vector3(0.0, 1.9, 0.0)
		lamp_body.add_to_group("zone_street_lamp_colliders")
		lamp_body.set_meta("zone_id", zone_id)
		var lamp_shape := BoxShape3D.new()
		lamp_shape.size = Vector3(0.58, 3.8, 0.58)
		var lamp_collision := CollisionShape3D.new()
		lamp_collision.name = "LampCollisionShape"
		lamp_collision.shape = lamp_shape
		lamp_body.add_child(lamp_collision)
		lamp.add_child(lamp_body)


func _build_zone_wayfinding(parent: Node3D, zone_id: String, zone_name: String, faction_name: String, tint: Color) -> void:
	# Sinalização de orientação no acesso territorial, sem interferir nas rotas.
	var wayfinding := Node3D.new()
	wayfinding.name = "Wayfinding_" + zone_id
	wayfinding.add_to_group("zone_wayfinding_details")
	wayfinding.set_meta("zone_id", zone_id)
	wayfinding.set_meta("faction_name", faction_name)
	parent.add_child(wayfinding)
	var frame := _mat(Color(0.025, 0.035, 0.055), 0.72, 0.34)
	var panel := _mat(Color(0.045, 0.065, 0.09), 0.48, 0.42)
	var glow := _mat(tint.lightened(0.12), 0.22, 0.28, tint * 0.82)
	_box(wayfinding, Vector3(3.8, 0.16, 0.24), Vector3(0.0, 0.14, 13.0), frame)
	_box(wayfinding, Vector3(3.35, 0.075, 0.12), Vector3(0.0, 0.245, 13.0), glow)
	_box(wayfinding, Vector3(2.9, 0.92, 0.16), Vector3(0.0, 1.0, 13.0), panel)
	_box(wayfinding, Vector3(2.55, 0.055, 0.055), Vector3(0.0, 1.42, 12.89), glow)
	var district_label := Label3D.new()
	district_label.name = "DistrictWayfindingLabel"
	district_label.text = zone_name
	district_label.font_size = 19
	district_label.pixel_size = 0.008
	district_label.position = Vector3(0.0, 1.08, 12.88)
	district_label.modulate = tint.lightened(0.2)
	district_label.outline_size = 5
	district_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	wayfinding.add_child(district_label)
	var faction_label := Label3D.new()
	faction_label.name = "FactionWayfindingLabel"
	faction_label.text = faction_name
	faction_label.font_size = 10
	faction_label.pixel_size = 0.006
	faction_label.position = Vector3(0.0, 0.67, 12.88)
	faction_label.modulate = Color(0.72, 0.82, 0.92)
	faction_label.outline_size = 3
	faction_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	wayfinding.add_child(faction_label)


func _build_zone_identity_totem(parent: Node3D, zone_id: String, faction_name: String, tint: Color) -> void:
	# Totem vertical legível à distância: reforça a silhueta e a identidade de cada facção.
	# É puramente visual, sem corpo físico, colisão ou área de interação.
	var totem := Node3D.new()
	totem.name = "IdentityTotem_" + zone_id
	totem.add_to_group("zone_identity_totems")
	totem.set_meta("zone_id", zone_id)
	totem.set_meta("faction_name", faction_name)
	parent.add_child(totem)
	var dark := _mat(Color(0.018, 0.028, 0.045), 0.78, 0.32)
	var glow := _mat(tint.lightened(0.16), 0.24, 0.24, tint * 0.95)
	var support := _cylinder(totem, 0.16, 3.8, Vector3(0.0, 1.9, -11.5), dark)
	support.name = "TotemSupport"
	_box(totem, Vector3(0.82, 1.25, 0.2), Vector3(0.0, 3.05, -11.5), dark)
	_box(totem, Vector3(0.66, 0.075, 0.08), Vector3(0.0, 3.62, -11.38), glow)
	_box(totem, Vector3(0.66, 0.075, 0.08), Vector3(0.0, 2.48, -11.38), glow)
	var crest := Label3D.new()
	crest.name = "FactionCrest"
	crest.text = {"zone_a":"V","zone_b":"F","zone_c":"N","zone_d":"M"}.get(zone_id, "?")
	crest.font_size = 46
	crest.pixel_size = 0.012
	crest.position = Vector3(0.0, 3.02, -11.36)
	crest.modulate = tint.lightened(0.22)
	crest.outline_size = 7
	crest.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	totem.add_child(crest)
	var faction_tag := Label3D.new()
	faction_tag.name = "FactionTotemLabel"
	faction_tag.text = faction_name
	faction_tag.font_size = 9
	faction_tag.pixel_size = 0.006
	faction_tag.position = Vector3(0.0, 2.55, -11.35)
	faction_tag.modulate = Color(0.78, 0.86, 0.96)
	faction_tag.outline_size = 3
	faction_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	totem.add_child(faction_tag)


func _build_zone_entry_markings(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Faixas luminosas no piso indicam a entrada do território sem criar colisões.
	var markings := Node3D.new()
	markings.name = "ZoneEntryMarkings_" + zone_id
	markings.add_to_group("zone_entry_markings")
	markings.set_meta("zone_id", zone_id)
	parent.add_child(markings)
	var base := _mat(Color(0.018, 0.026, 0.042), 0.58, 0.48)
	var glow := _mat(tint.lightened(0.12), 0.18, 0.3, tint * 0.78)
	var floor_panel := _box(markings, Vector3(4.8, 0.035, 2.5), Vector3(0.0, 0.075, -8.8), base)
	floor_panel.name = "EntryMarkingBase"
	var stripe_widths := [3.8, 3.1, 2.4, 1.7]
	for index in range(stripe_widths.size()):
		var stripe := _box(
			markings,
			Vector3(float(stripe_widths[index]), 0.045, 0.075),
			Vector3(0.0, 0.105, -9.55 + float(index) * 0.48),
			glow
		)
		stripe.name = "EntryGuidanceStripe_%02d" % (index + 1)
	var left_edge := _box(markings, Vector3(0.07, 0.045, 1.9), Vector3(-2.15, 0.105, -8.8), glow)
	left_edge.name = "EntryGuidanceEdgeLeft"
	var right_edge := _box(markings, Vector3(0.07, 0.045, 1.9), Vector3(2.15, 0.105, -8.8), glow)
	right_edge.name = "EntryGuidanceEdgeRight"


func _build_zone_landmark(parent: Node3D, zone_id: String, zone_name: String, tint: Color) -> void:
	# Silhuetas e equipamentos distintos tornam cada território reconhecível à distância.
	# A divisão continua ficcional e não atribui os bairros reais a zonas sem cartografia.
	var landmark := Node3D.new()
	landmark.name = "Landmark_" + zone_id
	landmark.add_to_group("zone_landmarks")
	landmark.set_meta("zone_id", zone_id)
	parent.add_child(landmark)
	var wall := _mat(Color(0.075, 0.09, 0.13), 0.28, 0.78)
	var trim := _mat(tint * 0.72, 0.35, 0.38, tint * 0.22)
	var glass := _mat(Color(0.025, 0.12, 0.18), 0.42, 0.2, tint * 0.34)
	var dark := _mat(Color(0.025, 0.035, 0.055), 0.62, 0.4)
	for index in range(2):
		var building := Node3D.new()
		building.name = "ZoneBuilding_%s_%d" % [zone_id, index + 1]
		building.add_to_group("zone_landmark_buildings")
		building.position = Vector3(-10.0 if index == 0 else 10.0, 0.0, 1.0)
		landmark.add_child(building)
		var width := 6.4 if index == 0 else 5.2
		var height := 5.5 if index == 0 else 7.0
		if zone_id == "zone_a":
			height += 1.4 if index == 1 else 0.0
		elif zone_id == "zone_b":
			width += 1.2 if index == 0 else 0.0
			height += 0.8 if index == 0 else 0.0
		elif zone_id == "zone_c":
			height += 1.8 if index == 0 else 0.4
		elif zone_id == "zone_d":
			width += 0.8
		_box(building, Vector3(width, height, 4.2), Vector3(0.0, height * 0.5, 0.0), wall)
		_box(building, Vector3(width + 0.18, 0.22, 4.38), Vector3(0.0, height + 0.11, 0.0), trim)
		_box(building, Vector3(width * 0.62, 1.25, 0.12), Vector3(0.0, 2.0, 2.16), dark)
		_box(building, Vector3(width * 0.54, 0.82, 0.08), Vector3(0.0, 2.0, 2.24), glass)
		for window_x in [-1.0, 1.0]:
			_box(building, Vector3(0.82, 1.1, 0.1), Vector3(window_x * width * 0.31, height * 0.62, 2.16), glass)
		_box(building, Vector3(0.12, height * 0.68, 0.14), Vector3(-width * 0.42, height * 0.55, 2.2), trim)
		_box(building, Vector3(0.12, height * 0.68, 0.14), Vector3(width * 0.42, height * 0.55, 2.2), trim)
		match zone_id:
			"zone_a":
				# Norte: antenas e painéis de dados do Consórcio Vértice.
				_cylinder(building, 0.11, 3.2, Vector3(0.0, height + 1.65, 0.0), trim)
				_box(building, Vector3(2.8, 0.12, 0.18), Vector3(0.0, height + 2.1, 0.0), trim)
				_box(building, Vector3(1.8, 0.72, 0.12), Vector3(0.0, height - 0.65, 2.2), glass)
			"zone_b":
				# Leste: dutos, exaustores e chaminés da Liga da Ferrugem.
				for stack_x in [-1.5, 1.5]:
					_cylinder(building, 0.32, 2.4, Vector3(stack_x, height + 1.2, -0.7), dark)
				_box(building, Vector3(width + 0.8, 0.18, 0.35), Vector3(0.0, height - 0.25, -1.5), trim)
			"zone_c":
				# Sul: pórtico luminoso e painéis assimétricos do Coletivo Nébula.
				_box(building, Vector3(width * 0.78, 0.16, 0.22), Vector3(0.0, height + 0.65, 0.0), trim)
				_box(building, Vector3(0.18, 2.1, 0.22), Vector3(-width * 0.39, height + 0.1, 0.0), trim)
				_box(building, Vector3(0.18, 2.1, 0.22), Vector3(width * 0.39, height + 0.1, 0.0), trim)
			"zone_d":
				# Oeste: reservatórios elevados e tubulação do Clã da Maré.
				_cylinder(building, 0.82, 1.45, Vector3(0.0, height + 0.95, -0.4), glass)
				_cylinder(building, 0.9, 0.16, Vector3(0.0, height + 1.72, -0.4), trim)
				_box(building, Vector3(width * 0.72, 0.14, 0.22), Vector3(0.0, height + 0.25, -1.5), trim)
		# Faixas de identidade e sigla territorial tornam as fachadas legíveis à distância.
		var facade_glow := _mat(tint, 0.18, 0.28, tint * 0.72)
		_box(building, Vector3(width * 0.72, 0.09, 0.16), Vector3(0.0, 3.05, 2.24), facade_glow)
		_box(building, Vector3(0.10, height * 0.42, 0.16), Vector3(-width * 0.46, height * 0.28, 2.22), facade_glow)
		_box(building, Vector3(0.10, height * 0.42, 0.16), Vector3(width * 0.46, height * 0.28, 2.22), facade_glow)
		var faction_mark := Label3D.new()
		faction_mark.name = "FactionFacadeMark"
		faction_mark.text = "VERTICE" if zone_id == "zone_a" else "FERRUGEM" if zone_id == "zone_b" else "NEBULA" if zone_id == "zone_c" else "MARE"
		faction_mark.font_size = 13
		faction_mark.pixel_size = 0.007
		faction_mark.position = Vector3(0.0, 3.42, 2.25)
		faction_mark.modulate = tint.lightened(0.18)
		faction_mark.outline_size = 4
		building.add_child(faction_mark)
		# Lojas de rua dão função cotidiana às fachadas e distinguem a economia
		# visual de cada território sem criar novos pontos de interação fictícios.
		var shopfront := Node3D.new()
		shopfront.name = "Shopfront_" + zone_id + "_" + str(index + 1)
		shopfront.add_to_group("zone_shopfronts")
		shopfront.set_meta("zone_id", zone_id)
		building.add_child(shopfront)
		var shop_dark := _mat(Color(0.018, 0.028, 0.045), 0.58, 0.34)
		var shop_glass := _mat(tint.darkened(0.42), 0.32, 0.22, tint * 0.24)
		var shop_trim := _mat(tint.lightened(0.12), 0.22, 0.32, tint * 0.62)
		var canopy := _box(shopfront, Vector3(width * 0.82, 0.16, 1.05), Vector3(0.0, 2.82, 2.72), shop_dark)
		canopy.name = "ShopfrontCanopy"
		var canopy_edge := _box(shopfront, Vector3(width * 0.82, 0.12, 0.10), Vector3(0.0, 2.76, 3.22), shop_trim)
		canopy_edge.name = "ShopfrontCanopyEdge"
		for support_x in [-width * 0.34, width * 0.34]:
			var support := _box(shopfront, Vector3(0.09, 0.68, 0.09), Vector3(support_x, 2.43, 3.12), shop_trim)
			support.name = "ShopfrontCanopySupport"
		var display := _box(shopfront, Vector3(width * 0.58, 0.62, 0.055), Vector3(0.0, 2.0, 2.31), shop_glass)
		display.name = "ShopfrontDisplayGlass"
		var sign_panel := _box(shopfront, Vector3(width * 0.72, 0.48, 0.10), Vector3(0.0, 3.42, 2.46), shop_dark)
		sign_panel.name = "ShopfrontSignPanel"
		var shop_sign := Label3D.new()
		shop_sign.name = "ShopfrontSign"
		shop_sign.text = [
			["REDE // VÉRTICE", "DADOS // VÉRTICE"],
			["FORJA // PEÇAS", "SUCATA // FERRUGEM"],
			["NÉBULA // MODA", "SINAL // NÉBULA"],
			["MARÉ // OFICINA", "CAIS // SUPRIMENTOS"]
		][["zone_a", "zone_b", "zone_c", "zone_d"].find(zone_id)][index]
		shop_sign.font_size = 15
		shop_sign.pixel_size = 0.0065
		shop_sign.position = Vector3(0.0, 3.34, 2.53)
		shop_sign.modulate = tint.lightened(0.28)
		shop_sign.outline_size = 5
		shopfront.add_child(shop_sign)
		# Vitrine com produtos cenográficos diferentes por território; não são
		# itens compráveis nem pontos de interação, apenas leitura comercial.
		var display_shelf := _box(shopfront, Vector3(width * 0.48, 0.075, 0.28), Vector3(0.0, 1.72, 2.08), shop_dark)
		display_shelf.name = "ShopfrontDisplayShelf"
		var product_primary := _mat(tint.lightened(0.08), 0.18, 0.38)
		var product_secondary := _mat(Color(0.72, 0.48, 0.25), 0.12, 0.48)
		var product_dark := _mat(Color(0.035, 0.045, 0.065), 0.52, 0.32)
		for product_index in range(3):
			var product_position := Vector3(-0.48 + float(product_index) * 0.48, 1.98, 2.10)
			var product: MeshInstance3D
			if zone_id == "zone_a":
				product = _box(shopfront, Vector3(0.28, 0.34, 0.22), product_position, product_primary if product_index != 1 else product_dark)
			elif zone_id == "zone_b":
				product = _cylinder(shopfront, 0.13, 0.34, product_position, product_secondary if product_index == 1 else product_dark)
			elif zone_id == "zone_c":
				product = _box(shopfront, Vector3(0.22, 0.38, 0.16), product_position, product_primary)
			else:
				product = _cylinder(shopfront, 0.16, 0.28, product_position, product_primary if product_index == 0 else product_secondary)
			product.name = "ShopfrontDisplayProduct_%02d" % (product_index + 1)
		var sign_light := OmniLight3D.new()
		sign_light.name = "ShopfrontSignLight"
		sign_light.position = Vector3(0.0, 3.42, 2.9)
		sign_light.light_color = tint
		sign_light.light_energy = 0.32
		sign_light.omni_range = 3.8
		sign_light.shadow_enabled = false
		shopfront.add_child(sign_light)
		# Módulo de fachada habitada: janelas superiores, peitoris luminosos e
		# unidades técnicas de cobertura variam a leitura dos edifícios sem colisões.
		var facade_module := Node3D.new()
		facade_module.name = "FacadeLife_" + zone_id + "_" + str(index + 1)
		facade_module.add_to_group("zone_facade_modules")
		facade_module.set_meta("zone_id", zone_id)
		building.add_child(facade_module)
		var window_glow := _mat(tint.lightened(0.22), 0.12, 0.24, tint * 0.48)
		var window_dark := _mat(Color(0.012, 0.025, 0.045), 0.35, 0.2)
		for row_index in range(2):
			for side_index in range(2):
				var side_x := -1.0 if side_index == 0 else 1.0
				var window_y := height * (0.48 if row_index == 0 else 0.76)
				var window := _box(
					facade_module,
					Vector3(0.72, 0.78, 0.075),
					Vector3(side_x * width * 0.31, window_y, 2.25),
					window_glow if (row_index + side_index + index) % 2 == 0 else window_dark
				)
				window.name = "UpperWindow_%d_%d" % [row_index + 1, side_index + 1]
				window.add_to_group("zone_facade_windows")
				var sill := _box(
					facade_module,
					Vector3(0.84, 0.055, 0.11),
					Vector3(side_x * width * 0.31, window_y - 0.43, 2.28),
					facade_glow
				)
				sill.name = "WindowSill_%d_%d" % [row_index + 1, side_index + 1]
		# Caixas de climatização no telhado quebram a silhueta repetida.
		for unit_index in range(2):
			var unit_x := -width * 0.27 if unit_index == 0 else width * 0.27
			var ac_unit := _box(
				facade_module,
				Vector3(1.05, 0.48, 0.82),
				Vector3(unit_x, height + 0.34, -0.72),
				dark
			)
			ac_unit.name = "RoofClimateUnit_%02d" % (unit_index + 1)
			var roof_trim := _box(facade_module, Vector3(0.72, 0.08, 0.08), Vector3(unit_x, height + 0.34, -0.27), facade_glow)
			roof_trim.name = "RoofClimateTrim_%02d" % (unit_index + 1)
		if index == 0:
			var sign := Label3D.new()
			sign.name = "DistrictIdentitySign"
			sign.text = zone_name
			sign.font_size = 18
			sign.pixel_size = 0.008
			sign.position = Vector3(0.0, height + 0.45, 0.0)
			sign.modulate = tint
			sign.outline_size = 6
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			building.add_child(sign)


func _add_region_label(parent: Node3D, heading: String, detail: String, tint: Color) -> void:
	var label := Label3D.new()
	label.text = heading + "\n" + detail
	label.font_size = 30
	label.pixel_size = 0.012
	label.position = Vector3(0.0, 4.2, 0.0)
	label.modulate = tint
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)


func _build_center_paving_modules(parent: Node3D) -> void:
	# Primeiro conjunto de substituição do piso graybox do Centro: módulos
	# de pavimentação urbana com juntas, bordas e orientação visual consistente.
	# A colisão contínua original permanece intacta para não alterar o gameplay.
	var stone_a := _mat(Color(0.22, 0.25, 0.29), 0.08, 0.92)
	var stone_b := _mat(Color(0.16, 0.19, 0.23), 0.10, 0.9)
	var seam := _mat(Color(0.055, 0.075, 0.095), 0.18, 0.82)
	var module_index := 0
	var paving := Node3D.new()
	paving.name = "CenterPavingModules"
	paving.add_to_group("center_paving_modules_root")
	parent.add_child(paving)
	for row in range(4):
		for column in range(4):
			module_index += 1
			var tile := Node3D.new()
			tile.name = "CenterPavingModule_%02d" % module_index
			tile.position = Vector3(-10.5 + float(column) * 7.0, 0.0, -10.5 + float(row) * 7.0)
			tile.add_to_group("center_paving_modules")
			tile.set_meta("module_index", module_index)
			paving.add_child(tile)
			_box(tile, Vector3(6.82, 0.035, 6.82), Vector3(0.0, 0.067, 0.0), stone_a if (row + column) % 2 == 0 else stone_b)
			_box(tile, Vector3(6.84, 0.018, 0.055), Vector3(0.0, 0.094, -3.39), seam)
			_box(tile, Vector3(6.84, 0.018, 0.055), Vector3(0.0, 0.094, 3.39), seam)
			_box(tile, Vector3(0.055, 0.018, 6.84), Vector3(-3.39, 0.094, 0.0), seam)
			_box(tile, Vector3(0.055, 0.018, 6.84), Vector3(3.39, 0.094, 0.0), seam)


func _build_civic_plaza(parent: Node3D) -> void:
	# Pequena praça cívica coberta: ponto de encontro legível no núcleo comercial.
	# A estrutura aberta preserva circulação e não bloqueia as rotas do jogador.
	var plaza := Node3D.new()
	plaza.name = "CivicPlaza_Centro"
	plaza.add_to_group("civic_plazas")
	plaza.position = Vector3(0.0, 0.0, 7.0)
	parent.add_child(plaza)
	var frame := _mat(Color(0.075, 0.095, 0.13), 0.62, 0.38)
	var canopy := _mat(Color(0.12, 0.19, 0.24), 0.32, 0.52)
	var cyan := _mat(Color(0.12, 0.78, 0.88), 0.24, 0.3, Color(0.04, 0.42, 0.56))
	var warm := _mat(Color(0.88, 0.58, 0.28), 0.12, 0.62, Color(0.32, 0.13, 0.035))
	for x in [-4.0, 4.0]:
		for z in [-3.0, 3.0]:
			var post := _box(plaza, Vector3(0.22, 3.5, 0.22), Vector3(x, 1.75, z), frame)
			post.name = "PlazaCanopyPost"
	for z in [-3.0, 3.0]:
		_box(plaza, Vector3(8.25, 0.22, 0.24), Vector3(0.0, 3.55, z), frame)
	for x in [-4.0, 4.0]:
		_box(plaza, Vector3(0.24, 0.22, 6.25), Vector3(x, 3.55, 0.0), frame)
	_box(plaza, Vector3(7.9, 0.12, 5.9), Vector3(0.0, 3.72, 0.0), canopy)
	for slat_index in range(9):
		var slat := _box(plaza, Vector3(0.08, 0.06, 5.55), Vector3(-3.5 + float(slat_index) * 0.875, 3.81, 0.0), cyan if slat_index % 3 == 0 else frame)
		slat.name = "PlazaShadeSlat_%02d" % (slat_index + 1)
	# Cobertura fotovoltaica: seis módulos integrados à pérgola alimentam a rede cívica.
	var solar_array := Node3D.new()
	solar_array.name = "CivicSolarArray"
	solar_array.position = Vector3(0.0, 3.9, 0.0)
	solar_array.add_to_group("civic_solar_arrays")
	plaza.add_child(solar_array)
	var solar_frame := _mat(Color(0.12, 0.18, 0.23), 0.82, 0.32)
	var solar_cell := _mat(Color(0.025, 0.09, 0.17), 0.62, 0.26, Color(0.012, 0.045, 0.11))
	var solar_trace := _mat(Color(0.12, 0.68, 0.82), 0.48, 0.28, Color(0.035, 0.32, 0.48))
	for panel_z in [-1.05, 1.05]:
		for panel_x in [-2.25, 0.0, 2.25]:
			var panel := Node3D.new()
			panel.name = "CivicSolarPanel_%02d" % (solar_array.get_child_count() + 1)
			panel.position = Vector3(panel_x, 0.0, panel_z)
			panel.add_to_group("civic_solar_panels")
			solar_array.add_child(panel)
			_box(panel, Vector3(2.02, 0.075, 1.84), Vector3.ZERO, solar_frame)
			var surface := _box(panel, Vector3(1.88, 0.045, 1.70), Vector3(0.0, 0.055, 0.0), solar_cell)
			surface.name = "SolarPanelSurface"
			for grid_x in [-0.62, 0.0, 0.62]:
				_box(panel, Vector3(0.025, 0.018, 1.58), Vector3(grid_x, 0.084, 0.0), solar_trace)
			for grid_z in [-0.52, 0.52]:
				_box(panel, Vector3(1.78, 0.018, 0.025), Vector3(0.0, 0.084, grid_z), solar_trace)
	# Totem de serviços e encontro, com painel visível nos dois lados do passeio.
	var kiosk := Node3D.new()
	kiosk.name = "CivicServiceKiosk"
	kiosk.position = Vector3(0.0, 0.0, -4.2)
	plaza.add_child(kiosk)
	_box(kiosk, Vector3(1.55, 2.25, 0.72), Vector3(0.0, 1.125, 0.0), frame)
	var screen := _box(kiosk, Vector3(1.22, 0.92, 0.08), Vector3(0.0, 1.55, 0.39), cyan)
	screen.name = "CivicServiceDisplay"
	var kiosk_label := Label3D.new()
	kiosk_label.name = "CivicServiceLabel"
	kiosk_label.text = "TOBIAS CITY\nSERVIÇOS // REDE"
	kiosk_label.font_size = 14
	kiosk_label.pixel_size = 0.009
	kiosk_label.position = Vector3(0.0, 0.72, 0.42)
	kiosk_label.modulate = Color(0.72, 0.96, 1.0)
	kiosk.add_child(kiosk_label)
	# Dois bancos baixos mantêm o espaço com escala humana.
	for bench_index in range(2):
		var bench := Node3D.new()
		bench.name = "CivicPlazaBench_%02d" % (bench_index + 1)
		bench.position = Vector3(-2.6 if bench_index == 0 else 2.6, 0.0, 4.15)
		plaza.add_child(bench)
		_box(bench, Vector3(2.25, 0.16, 0.58), Vector3(0.0, 0.62, 0.0), warm)
		_box(bench, Vector3(2.0, 0.48, 0.14), Vector3(0.0, 0.88, -0.22), frame)
	# Canteiros baixos acrescentam vegetação ao espaço público sem estreitar os percursos.
	var planting := Node3D.new()
	planting.name = "CivicPlazaPlanters"
	planting.add_to_group("civic_plaza_planters")
	plaza.add_child(planting)
	var planter_body := _mat(Color(0.22, 0.16, 0.12), 0.04, 0.94)
	var planter_rim := _mat(Color(0.14, 0.2, 0.2), 0.48, 0.5)
	var soil := _mat(Color(0.075, 0.055, 0.035), 0.0, 1.0)
	var foliage_a := _mat(Color(0.12, 0.32, 0.19), 0.0, 0.98)
	var foliage_b := _mat(Color(0.24, 0.43, 0.22), 0.0, 0.96)
	for planter_index in range(2):
		var planter := Node3D.new()
		planter.name = "CivicPlazaPlanter_%02d" % (planter_index + 1)
		planter.position = Vector3(-5.25 if planter_index == 0 else 5.25, 0.0, -0.2)
		planter.add_to_group("civic_plaza_planter_instances")
		planting.add_child(planter)
		_box(planter, Vector3(1.65, 0.52, 2.0), Vector3(0.0, 0.26, 0.0), planter_body)
		_box(planter, Vector3(1.76, 0.09, 2.1), Vector3(0.0, 0.54, 0.0), planter_rim)
		_box(planter, Vector3(1.48, 0.035, 1.82), Vector3(0.0, 0.595, 0.0), soil)
		for shrub_index in range(3):
			var shrub := MeshInstance3D.new()
			shrub.name = "PlanterShrub_%02d" % (shrub_index + 1)
			var shrub_mesh := SphereMesh.new()
			shrub_mesh.radius = 0.34
			shrub_mesh.height = 0.62
			shrub.mesh = shrub_mesh
			shrub.position = Vector3(-0.48 + float(shrub_index) * 0.48, 0.91, 0.0 if shrub_index == 1 else 0.28)
			shrub.material_override = foliage_a if shrub_index % 2 == 0 else foliage_b
			shrub.add_to_group("civic_plaza_shrubs")
			planter.add_child(shrub)
	var plaza_light := OmniLight3D.new()
	plaza_light.name = "CivicPlazaLight"
	plaza_light.position = Vector3(0.0, 3.1, 0.0)
	plaza_light.light_color = Color(0.18, 0.72, 0.86)
	plaza_light.light_energy = 0.65
	plaza_light.omni_range = 8.0
	plaza.add_child(plaza_light)

func _build_civic_streetscape(parent: Node3D) -> void:
	# Serviços de bairro no lado leste da praça, fora do eixo central de circulação.
	var streetscape := Node3D.new()
	streetscape.name = "CivicStreetscape_Centro"
	streetscape.add_to_group("center_civic_streetscape")
	parent.add_child(streetscape)
	var dark := _mat(Color(0.025, 0.04, 0.06), 0.72, 0.36)
	var metal := _mat(Color(0.18, 0.23, 0.27), 0.78, 0.34)
	var cyan := _mat(Color(0.12, 0.72, 0.82), 0.2, 0.28, Color(0.035, 0.42, 0.62))
	var warm := _mat(Color(0.82, 0.48, 0.22), 0.12, 0.62, Color(0.28, 0.1, 0.025))
	var map_totem := Node3D.new()
	map_totem.name = "CivicWayfindingTotem"
	map_totem.position = Vector3(8.5, 0.0, -2.0)
	streetscape.add_child(map_totem)
	_box(map_totem, Vector3(0.78, 2.05, 0.38), Vector3(0.0, 1.025, 0.0), dark)
	_box(map_totem, Vector3(0.58, 1.12, 0.07), Vector3(0.0, 1.35, 0.225), cyan)
	var map_label := Label3D.new()
	map_label.name = "CivicWayfindingLabel"
	map_label.text = "CENTRO\nMERCADO  •  CLÍNICA\nPRAÇA  •  LAGUS"
	map_label.font_size = 12
	map_label.pixel_size = 0.007
	map_label.position = Vector3(0.0, 1.28, 0.275)
	map_label.modulate = Color(0.78, 0.96, 1.0)
	map_label.outline_size = 4
	map_totem.add_child(map_label)
	var map_body := StaticBody3D.new()
	map_body.name = "CivicWayfindingCollision"
	map_body.position = Vector3(0.0, 1.0, 0.0)
	map_body.add_to_group("center_civic_streetscape_colliders")
	var map_shape := BoxShape3D.new()
	map_shape.size = Vector3(0.82, 2.0, 0.42)
	var map_collision := CollisionShape3D.new()
	map_collision.shape = map_shape
	map_body.add_child(map_collision)
	map_totem.add_child(map_body)
	var bike_rack := Node3D.new()
	bike_rack.name = "CivicBikeRack"
	bike_rack.position = Vector3(8.5, 0.0, -6.0)
	streetscape.add_child(bike_rack)
	for rack_index in range(3):
		var hoop := _cylinder(bike_rack, 0.045, 0.95, Vector3(-0.72 + float(rack_index) * 0.72, 0.58, 0.0), metal)
		hoop.rotation_degrees.z = 90.0
		_box(bike_rack, Vector3(0.12, 0.12, 0.48), Vector3(-0.72 + float(rack_index) * 0.72, 0.08, 0.0), dark)
	_box(bike_rack, Vector3(2.25, 0.08, 0.12), Vector3(0.0, 0.12, 0.0), cyan)
	var rack_body := StaticBody3D.new()
	rack_body.name = "CivicBikeRackCollision"
	rack_body.position = Vector3(0.0, 0.48, 0.0)
	rack_body.add_to_group("center_civic_streetscape_colliders")
	var rack_shape := BoxShape3D.new()
	rack_shape.size = Vector3(2.35, 0.96, 0.58)
	var rack_collision := CollisionShape3D.new()
	rack_collision.shape = rack_shape
	rack_body.add_child(rack_collision)
	bike_rack.add_child(rack_body)
	var water_point := Node3D.new()
	water_point.name = "CivicWaterStation"
	water_point.position = Vector3(8.5, 0.0, 3.0)
	streetscape.add_child(water_point)
	_box(water_point, Vector3(0.72, 0.16, 0.68), Vector3(0.0, 0.88, 0.0), metal)
	_box(water_point, Vector3(0.48, 0.9, 0.44), Vector3(0.0, 0.43, 0.0), dark)
	_box(water_point, Vector3(0.34, 0.045, 0.32), Vector3(0.0, 0.99, 0.0), cyan)
	_box(water_point, Vector3(0.16, 0.08, 0.12), Vector3(0.0, 1.12, -0.17), warm)
	var water_label := Label3D.new()
	water_label.name = "CivicWaterLabel"
	water_label.text = "ÁGUA"
	water_label.font_size = 12
	water_label.pixel_size = 0.008
	water_label.position = Vector3(0.0, 1.28, 0.24)
	water_label.modulate = Color(0.55, 0.9, 1.0)
	water_point.add_child(water_label)
	var water_body := StaticBody3D.new()
	water_body.name = "CivicWaterStationCollision"
	water_body.position = Vector3(0.0, 0.55, 0.0)
	water_body.add_to_group("center_civic_streetscape_colliders")
	var water_shape := BoxShape3D.new()
	water_shape.size = Vector3(0.82, 1.1, 0.78)
	var water_collision := CollisionShape3D.new()
	water_collision.shape = water_shape
	water_body.add_child(water_collision)
	water_point.add_child(water_body)
	# Estação seletiva compacta: coleta de papel e metal no eixo de serviços.
	var recycling := Node3D.new()
	recycling.name = "CivicRecyclingStation"
	recycling.position = Vector3(11.5, 0.0, 0.5)
	recycling.add_to_group("center_civic_recycling")
	streetscape.add_child(recycling)
	var bin_dark := _mat(Color(0.035, 0.075, 0.085), 0.42, 0.48)
	var paper_blue := _mat(Color(0.08, 0.34, 0.62), 0.18, 0.42, Color(0.025, 0.12, 0.32))
	var metal_green := _mat(Color(0.12, 0.46, 0.31), 0.18, 0.42, Color(0.025, 0.16, 0.075))
	for bin_index in range(2):
		var bin := Node3D.new()
		bin.name = "RecyclingBin_Paper" if bin_index == 0 else "RecyclingBin_Metal"
		bin.position = Vector3(0.0, 0.0, -0.48 + float(bin_index) * 0.96)
		recycling.add_child(bin)
		_box(bin, Vector3(0.72, 0.92, 0.72), Vector3(0.0, 0.46, 0.0), bin_dark)
		_box(bin, Vector3(0.78, 0.12, 0.78), Vector3(0.0, 0.98, 0.0), paper_blue if bin_index == 0 else metal_green)
		_box(bin, Vector3(0.34, 0.055, 0.12), Vector3(0.0, 0.89, 0.37), dark)
		var bin_label := Label3D.new()
		bin_label.name = "RecyclingBinLabel"
		bin_label.text = "PAPEL" if bin_index == 0 else "METAL"
		bin_label.font_size = 10
		bin_label.pixel_size = 0.008
		bin_label.position = Vector3(0.0, 0.58, 0.371)
		bin_label.modulate = Color(0.72, 0.9, 1.0) if bin_index == 0 else Color(0.72, 1.0, 0.82)
		bin.add_child(bin_label)
	var recycling_sign := Label3D.new()
	recycling_sign.name = "CivicRecyclingLabel"
	recycling_sign.text = "COLETA SELETIVA"
	recycling_sign.font_size = 12
	recycling_sign.pixel_size = 0.008
	recycling_sign.position = Vector3(0.0, 1.42, 0.0)
	recycling_sign.modulate = Color(0.72, 0.96, 0.84)
	recycling.add_child(recycling_sign)
	var recycling_body := StaticBody3D.new()
	recycling_body.name = "CivicRecyclingCollision"
	recycling_body.position = Vector3(0.0, 0.52, 0.0)
	recycling_body.add_to_group("center_civic_streetscape_colliders")
	var recycling_shape := BoxShape3D.new()
	recycling_shape.size = Vector3(0.86, 1.08, 1.82)
	var recycling_collision := CollisionShape3D.new()
	recycling_collision.shape = recycling_shape
	recycling_body.add_child(recycling_collision)
	recycling.add_child(recycling_body)


func _build_civic_shade_trees(parent: Node3D) -> void:
	# Árvores de copa ampla em canteiros periféricos: sombra e vegetação
	# tropicalizada sem estreitar a circulação da praça ou dos serviços.
	var grove := Node3D.new()
	grove.name = "CivicShadeTrees_Centro"
	grove.add_to_group("center_civic_shade_trees")
	parent.add_child(grove)
	var planter_mat := _mat(Color(0.28, 0.17, 0.12), 0.08, 0.9)
	var rim_mat := _mat(Color(0.12, 0.18, 0.2), 0.62, 0.42)
	var soil_mat := _mat(Color(0.10, 0.075, 0.05), 0.0, 1.0)
	var bark_mat := _mat(Color(0.32, 0.19, 0.11), 0.0, 0.94)
	var leaf_a := _mat(Color(0.16, 0.36, 0.22), 0.0, 0.96)
	var leaf_b := _mat(Color(0.25, 0.46, 0.27), 0.0, 0.94)
	for index in range(2):
		var tree := Node3D.new()
		tree.name = "CivicShadeTree_%02d" % (index + 1)
		tree.position = Vector3(-7.4 if index == 0 else 7.4, 0.0, 7.2)
		tree.add_to_group("center_shade_tree_instances")
		grove.add_child(tree)
		_box(tree, Vector3(1.85, 0.68, 1.85), Vector3(0.0, 0.36, 0.0), planter_mat)
		_box(tree, Vector3(1.92, 0.09, 1.92), Vector3(0.0, 0.72, 0.0), rim_mat)
		_box(tree, Vector3(1.68, 0.035, 1.68), Vector3(0.0, 0.78, 0.0), soil_mat)
		_cylinder(tree, 0.19, 2.55, Vector3(0.0, 2.02, 0.0), bark_mat)
		var crown := MeshInstance3D.new()
		crown.name = "ShadeCanopy_Main"
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.22
		crown_mesh.height = 2.35
		crown.mesh = crown_mesh
		crown.position = Vector3(0.0, 3.45, 0.0)
		crown.material_override = leaf_a if index == 0 else leaf_b
		tree.add_child(crown)
		for lobe in range(3):
			var cluster := MeshInstance3D.new()
			cluster.name = "ShadeCanopyCluster_%02d" % (lobe + 1)
			var cluster_mesh := SphereMesh.new()
			cluster_mesh.radius = 0.68
			cluster_mesh.height = 1.3
			cluster.mesh = cluster_mesh
			cluster.position = Vector3([-0.72, 0.72, 0.0][lobe], 3.35 + (0.18 if lobe == 1 else 0.0), [0.18, 0.18, -0.72][lobe])
			cluster.material_override = leaf_b if lobe % 2 == 0 else leaf_a
			tree.add_child(cluster)
		var body := StaticBody3D.new()
		body.name = tree.name + "_Collision"
		body.add_to_group("center_shade_tree_colliders")
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 0.82, 1.9)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(0.0, 0.4, 0.0)
		body.add_child(collision)
		tree.add_child(body)


func _build_civic_textile_art(parent: Node3D) -> void:
	# Instalação pública inspirada nas tramas e no Richelieu de Tobias Barreto.
	# Implantada na borda oeste do núcleo, sem invadir a praça ou a rota de pedestres.
	var artwork := Node3D.new()
	artwork.name = "CivicTextileArtwork"
	artwork.position = Vector3(-11.0, 0.0, -6.0)
	artwork.add_to_group("center_civic_textile_art")
	parent.add_child(artwork)
	var dark := _mat(Color(0.035, 0.055, 0.085), 0.58, 0.42)
	var indigo := _mat(Color(0.12, 0.2, 0.38), 0.16, 0.62, Color(0.025, 0.055, 0.14))
	var terracotta := _mat(Color(0.72, 0.29, 0.18), 0.08, 0.72)
	var cream := _mat(Color(0.91, 0.79, 0.61), 0.0, 0.82)
	var teal := _mat(Color(0.12, 0.58, 0.62), 0.18, 0.48, Color(0.025, 0.2, 0.24))
	_box(artwork, Vector3(2.8, 0.38, 0.92), Vector3(0.0, 0.19, 0.0), dark)
	_box(artwork, Vector3(2.45, 2.45, 0.18), Vector3(0.0, 1.58, -0.18), dark)
	# Fios verticais e faixas horizontais formam um painel de tecelagem estilizado.
	var thread_materials: Array[Material] = [cream, terracotta, indigo, teal]
	for thread in range(9):
		var material: Material = thread_materials[thread % thread_materials.size()]
		var strand := _box(artwork, Vector3(0.12, 2.08, 0.055), Vector3(-0.96 + float(thread) * 0.24, 1.58, -0.065), material)
		strand.name = "TextileWarpThread_%02d" % (thread + 1)
	for row in range(5):
		var band := _box(artwork, Vector3(2.12, 0.13, 0.07), Vector3(0.0, 0.78 + float(row) * 0.4, 0.035), thread_materials[(row + 1) % thread_materials.size()])
		band.name = "TextileWeftBand_%02d" % (row + 1)
	var title := Label3D.new()
	title.name = "CivicTextileArtworkLabel"
	title.text = "TRAMAS DA CIDADE"
	title.font_size = 16
	title.pixel_size = 0.008
	title.position = Vector3(0.0, 2.92, 0.12)
	title.modulate = Color(1.0, 0.86, 0.68)
	title.outline_size = 5
	artwork.add_child(title)
	var accent_light := OmniLight3D.new()
	accent_light.name = "CivicTextileArtworkLight"
	accent_light.position = Vector3(0.0, 2.15, 1.0)
	accent_light.light_color = Color(0.95, 0.55, 0.32)
	accent_light.light_energy = 0.42
	accent_light.omni_range = 4.0
	artwork.add_child(accent_light)
	var body := StaticBody3D.new()
	body.name = "CivicTextileArtworkCollision"
	body.add_to_group("center_civic_textile_art_colliders")
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.85, 0.42, 0.98)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.2, 0.0)
	body.add_child(collision)
	artwork.add_child(body)


func _build_zone_gate(parent: Node3D, faction_name: String, tint: Color) -> void:
	var material := _mat(tint, 0.42, 0.32, tint * 0.28)
	var dark := _mat(Color(0.025, 0.035, 0.055), 0.68, 0.38)
	_box(parent, Vector3(0.45, 5.0, 0.55), Vector3(-11.0, 2.5, -11.0), dark)
	_box(parent, Vector3(0.45, 5.0, 0.55), Vector3(11.0, 2.5, -11.0), dark)
	_box(parent, Vector3(23.0, 0.42, 0.65), Vector3(0.0, 5.0, -11.0), material)
	var sign := Label3D.new()
	sign.text = faction_name
	sign.font_size = 22
	sign.pixel_size = 0.009
	sign.position = Vector3(0.0, 5.65, -10.5)
	sign.modulate = tint
	sign.outline_size = 8
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(sign)


func _build_zone_storm_drains(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Grelhas pluviais de passeio reforçam a infraestrutura urbana sem criar
	# obstáculos nas rotas, nas áreas de combate ou nos pontos de busca.
	var group := Node3D.new()
	group.name = "StormDrainSet_" + zone_id
	group.add_to_group("zone_storm_drain_sets")
	group.set_meta("zone_id", zone_id)
	parent.add_child(group)
	var frame_mat := _mat(Color(0.075, 0.09, 0.11), 0.78, 0.42)
	var grate_mat := _mat(Color(0.16, 0.19, 0.22), 0.86, 0.34)
	var marker_mat := _mat(tint.darkened(0.12), 0.35, 0.38, tint * 0.28)
	for index in range(2):
		var drain := Node3D.new()
		drain.name = "StormDrain_%02d" % (index + 1)
		drain.position = Vector3(-9.0 if index == 0 else 9.0, 0.075, 15.0)
		drain.add_to_group("zone_storm_drains")
		drain.set_meta("zone_id", zone_id)
		group.add_child(drain)
		var frame := _box(drain, Vector3(1.72, 0.10, 0.78), Vector3.ZERO, frame_mat)
		frame.name = "DrainFrame"
		var inset := _box(drain, Vector3(1.48, 0.035, 0.56), Vector3(0.0, 0.065, 0.0), grate_mat)
		inset.name = "DrainChannel"
		for slot in range(7):
			var bar := _box(drain, Vector3(0.055, 0.045, 0.52), Vector3(-0.62 + float(slot) * 0.205, 0.09, 0.0), frame_mat)
			bar.name = "DrainGrateBar_%02d" % (slot + 1)
		var marker := _box(drain, Vector3(0.20, 0.035, 0.10), Vector3(0.0, 0.095, 0.30), marker_mat)
		marker.name = "DrainZoneMarker"


func _build_zone_faction_banners(parent: Node3D, zone_id: String, faction_name: String, tint: Color) -> void:
	# Bandeiras de fachada dão uma silhueta própria às quatro zonas sem bloquear rotas.
	# A peça é decorativa: não cria colisores nem interfere com combate ou contentores.
	var dark := _mat(Color(0.018, 0.028, 0.045), 0.62, 0.42)
	var cloth := _mat(tint.darkened(0.28), 0.08, 0.88)
	var trim := _mat(tint.lightened(0.16), 0.22, 0.34, tint * 0.72)
	var crest_text: String = str({"zone_a":"V", "zone_b":"F", "zone_c":"N", "zone_d":"M"}.get(zone_id, "?"))
	for index in range(2):
		var banner := Node3D.new()
		banner.name = "FactionBanner_%s_%02d" % [zone_id, index + 1]
		banner.position = Vector3(-7.1 if index == 0 else 7.1, 0.0, 4.5)
		banner.add_to_group("zone_faction_banners")
		banner.set_meta("zone_id", zone_id)
		banner.set_meta("faction_name", faction_name)
		parent.add_child(banner)
		var pole := _cylinder(banner, 0.065, 3.65, Vector3(0.0, 1.825, 0.0), dark)
		pole.name = "BannerPole"
		var cap := _cylinder(banner, 0.105, 0.12, Vector3(0.0, 3.68, 0.0), trim)
		cap.name = "BannerPoleCap"
		var panel := _box(banner, Vector3(1.22, 2.25, 0.11), Vector3(0.68, 2.55, 0.0), cloth)
		panel.name = "BannerCloth"
		var top_edge := _box(banner, Vector3(1.28, 0.09, 0.15), Vector3(0.68, 3.69, 0.0), trim)
		top_edge.name = "BannerTopTrim"
		var lower_edge := _box(banner, Vector3(1.28, 0.09, 0.15), Vector3(0.68, 1.41, 0.0), trim)
		lower_edge.name = "BannerLowerTrim"
		var crest := Label3D.new()
		crest.name = "BannerFactionCrest"
		crest.text = str(crest_text)
		crest.font_size = 54
		crest.pixel_size = 0.014
		crest.position = Vector3(0.68, 2.72, 0.075)
		crest.modulate = tint.lightened(0.3)
		crest.outline_size = 7
		crest.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		banner.add_child(crest)
		var label := Label3D.new()
		label.name = "BannerFactionName"
		label.text = faction_name
		label.font_size = 9
		label.pixel_size = 0.006
		label.position = Vector3(0.68, 1.82, 0.08)
		label.modulate = Color(0.88, 0.92, 1.0)
		label.outline_size = 4
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		banner.add_child(label)



func _build_zone_signature_installation(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Uma instalação central exclusiva por território cria um marco legível sem
	# ocupar as fachadas laterais, as entradas ou os pontos de busca.
	var installation := Node3D.new()
	installation.name = "SignatureInstallation_" + zone_id
	installation.add_to_group("zone_signature_installations")
	installation.set_meta("zone_id", zone_id)
	installation.position = Vector3(0.0, 0.0, -2.4)
	parent.add_child(installation)
	var dark := _mat(Color(0.018, 0.028, 0.045), 0.72, 0.38)
	var trim := _mat(tint.lightened(0.12), 0.3, 0.3, tint * 0.78)
	var accent := _mat(tint.darkened(0.2), 0.46, 0.34, tint * 0.34)
	_box(installation, Vector3(3.2, 0.18, 1.55), Vector3(0.0, 0.12, 0.0), dark)
	_box(installation, Vector3(2.85, 0.07, 1.28), Vector3(0.0, 0.245, 0.0), accent)
	match zone_id:
		"zone_a":
			installation.name = "NorthDataRelay"
			for x in [-1.05, 1.05]:
				_cylinder(installation, 0.075, 2.7, Vector3(x, 1.62, 0.0), dark)
				_cylinder(installation, 0.13, 0.12, Vector3(x, 2.99, 0.0), trim)
			_box(installation, Vector3(2.55, 0.12, 0.16), Vector3(0.0, 2.72, 0.0), trim)
			_box(installation, Vector3(1.45, 0.52, 0.12), Vector3(0.0, 1.85, 0.0), dark)
			_box(installation, Vector3(1.18, 0.08, 0.08), Vector3(0.0, 2.12, 0.075), trim)
		"zone_b":
			installation.name = "EastFoundryStack"
			for x in [-0.82, 0.82]:
				var stack := _cylinder(installation, 0.32, 2.25, Vector3(x, 1.35, 0.0), dark)
				stack.name = "FoundryExhaustStack"
				var rim := _cylinder(installation, 0.39, 0.13, Vector3(x, 2.48, 0.0), trim)
				rim.name = "FoundryStackRim"
			var pipe := _cylinder(installation, 0.12, 2.1, Vector3(0.0, 1.65, 0.0), accent)
			pipe.rotation_degrees.z = 90.0
			_box(installation, Vector3(2.55, 0.1, 0.12), Vector3(0.0, 2.62, 0.0), trim)
		"zone_c":
			installation.name = "SouthNebulaPrism"
			_cylinder(installation, 0.13, 2.35, Vector3(0.0, 1.35, 0.0), dark)
			var core := MeshInstance3D.new()
			core.name = "NebulaHologramCore"
			var sphere := SphereMesh.new()
			sphere.radius = 0.72
			sphere.height = 1.44
			core.mesh = sphere
			core.position = Vector3(0.0, 2.72, 0.0)
			core.material_override = trim
			installation.add_child(core)
			for ring_index in range(3):
				var ring := _cylinder(installation, 0.82 - float(ring_index) * 0.13, 0.045, Vector3(0.0, 2.12 + float(ring_index) * 0.58, 0.0), accent if ring_index % 2 == 0 else trim)
				ring.name = "NebulaSignalRing_%02d" % (ring_index + 1)
		"zone_d":
			installation.name = "WestTideBeacon"
			_cylinder(installation, 0.52, 0.32, Vector3(0.0, 0.42, 0.0), dark)
			_cylinder(installation, 0.25, 2.35, Vector3(0.0, 1.72, 0.0), dark)
			for level in range(3):
				var wave := _box(installation, Vector3(1.7 - float(level) * 0.28, 0.1, 0.12), Vector3(0.0, 1.0 + float(level) * 0.62, 0.0), trim if level == 1 else accent)
				wave.name = "TideBeaconWave_%02d" % (level + 1)
			_cylinder(installation, 0.38, 0.18, Vector3(0.0, 2.98, 0.0), trim)
	var label := Label3D.new()
	label.name = "DistrictSignatureLabel"
	label.text = {
		"zone_a": "REDE VÉRTICE",
		"zone_b": "FORJA BAIXA",
		"zone_c": "SINAL NÉBULA",
		"zone_d": "FAROL DA MARÉ"
	}.get(zone_id, "ZONA")
	label.font_size = 13
	label.pixel_size = 0.007
	label.position = Vector3(0.0, 3.35, 0.18)
	label.modulate = tint.lightened(0.24)
	label.outline_size = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	installation.add_child(label)

func _build_zone_streetscape(parent: Node3D, zone_id: String, tint: Color) -> void:
	# Mobiliário de borda reforça a leitura territorial sem ocupar rotas,
	# pontos de busca, áreas de combate ou volumes de colisão existentes.
	var streetscape := Node3D.new()
	streetscape.name = "Streetscape_" + zone_id
	streetscape.add_to_group("zone_streetscape_details")
	streetscape.set_meta("zone_id", zone_id)
	parent.add_child(streetscape)
	var dark := _mat(Color(0.025, 0.035, 0.055), 0.72, 0.38)
	var glow := _mat(tint.lightened(0.08), 0.3, 0.28, tint * 0.72)
	var accent := _mat(tint.darkened(0.22), 0.42, 0.34, tint * 0.3)
	var anchors := [
		Vector3(-14.0, 0.0, -6.5),
		Vector3(14.0, 0.0, -6.5),
		Vector3(-14.0, 0.0, 8.5),
		Vector3(14.0, 0.0, 8.5)
	]
	for index in range(anchors.size()):
		var post := Node3D.new()
		post.name = "TerritorialFixture_%02d" % (index + 1)
		post.position = anchors[index]
		streetscape.add_child(post)
		_cylinder(post, 0.22, 0.24, Vector3(0.0, 0.12, 0.0), dark)
		_cylinder(post, 0.075, 2.35, Vector3(0.0, 1.36, 0.0), dark)
		match zone_id:
			"zone_a":
				_box(post, Vector3(0.16, 0.82, 0.12), Vector3(0.0, 1.72, 0.12), glow)
				_box(post, Vector3(0.42, 0.08, 0.18), Vector3(0.0, 2.32, 0.0), accent)
				_box(post, Vector3(0.48, 0.055, 0.055), Vector3(0.0, 2.08, 0.0), glow)
			"zone_b":
				var pipe := _cylinder(post, 0.12, 0.62, Vector3(0.0, 2.18, 0.0), accent)
				pipe.rotation_degrees.z = 90.0
				_box(post, Vector3(0.34, 0.12, 0.22), Vector3(0.0, 1.72, 0.0), glow)
				_box(post, Vector3(0.12, 0.42, 0.12), Vector3(0.0, 2.42, 0.0), accent)
			"zone_c":
				_cylinder(post, 0.28, 0.07, Vector3(0.0, 2.25, 0.0), glow)
				_cylinder(post, 0.19, 0.055, Vector3(0.0, 1.88, 0.0), accent)
				_box(post, Vector3(0.1, 0.72, 0.1), Vector3(0.0, 1.45, 0.0), glow)
			"zone_d":
				_box(post, Vector3(0.48, 0.09, 0.16), Vector3(0.0, 1.12, 0.0), glow)
				_box(post, Vector3(0.38, 0.09, 0.14), Vector3(0.0, 1.48, 0.0), accent)
				_cylinder(post, 0.19, 0.12, Vector3(0.0, 2.05, 0.0), glow)
		var base_ring := _cylinder(post, 0.17, 0.055, Vector3(0.0, 0.34, 0.0), accent)
		base_ring.name = "FactionBaseRing"
		# Placa de identificação legível aproxima a assinatura da escala de rua.
		var plaque := _box(post, Vector3(0.62, 0.28, 0.07), Vector3(0.0, 0.78, 0.18), dark)
		plaque.name = "FixtureFactionPlaque"
		var plaque_text := Label3D.new()
		plaque_text.name = "FixtureFactionCode"
		plaque_text.text = str({"zone_a": "VERTICE", "zone_b": "FORJA", "zone_c": "NEBULA", "zone_d": "MARE"}.get(zone_id, "ZONA"))
		plaque_text.font_size = 10
		plaque_text.pixel_size = 0.004
		plaque_text.position = Vector3(0.0, 0.78, 0.225)
		plaque_text.modulate = tint.lightened(0.32)
		plaque_text.outline_size = 3
		plaque_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		post.add_child(plaque_text)
		# Painel técnico lateral identifica o controlador de energia e manutenção do marco.
		var service_panel := _box(post, Vector3(0.08, 0.38, 0.30), Vector3(0.245, 0.70, -0.015), dark)
		service_panel.name = "FixtureServicePanel"
		for vent_index in range(3):
			var vent := _box(post, Vector3(0.035, 0.025, 0.19), Vector3(0.292, 0.60 + float(vent_index) * 0.075, -0.015), accent)
			vent.name = "FixtureServiceVent_%02d" % (vent_index + 1)
		var service_status := _box(post, Vector3(0.045, 0.06, 0.045), Vector3(0.292, 0.87, 0.055), glow)
		service_status.name = "FixtureServiceStatus"

func _add_world_boundary(boundary_name: String, origin: Vector3, dimensions: Vector3) -> void:
	var boundary := StaticBody3D.new()
	boundary.name = boundary_name
	boundary.position = origin
	boundary.add_to_group("world_bounds")
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = shape
	boundary.add_child(collision)
	add_child(boundary)

func _build_building_asset(asset_path: String, origin: Vector3, asset_scale: Vector3, facing_y: float, collision_size: Vector3) -> void:
	var packed: PackedScene = load(asset_path)
	if packed == null:
		push_error("Asset arquitetônico não foi importado: " + asset_path)
		return
	var building: Node3D = packed.instantiate()
	building.name = asset_path.get_file().replace(".glb", "") + "_" + str(get_child_count())
	building.add_to_group("street_buildings")
	building.set_meta("asset_path", asset_path)
	building.set_meta("collision_size", collision_size * asset_scale)
	building.position = origin
	building.scale = asset_scale
	building.rotation.y = facing_y
	add_child(building)
	var building_body := StaticBody3D.new()
	building_body.name = building.name + "_Collision"
	building_body.add_to_group("building_colliders")
	building_body.add_to_group("street_building_colliders")
	building_body.set_meta("asset_path", asset_path)
	building_body.position = origin + Vector3(0.0, collision_size.y * asset_scale.y * 0.5, 0.0)
	var building_collision := CollisionShape3D.new()
	var building_shape := BoxShape3D.new()
	building_shape.size = collision_size * asset_scale
	building_collision.shape = building_shape
	building_body.add_child(building_collision)
	add_child(building_body)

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



func _build_sidewalk_planters() -> void:
	# Canteiros baixos nos extremos dos passeios: vegetação resistente ao calor,
	# materiais minerais e detalhes metálicos, sem ocupar os acessos centrais.
	var planter_mat := _mat(Color(0.34, 0.19, 0.13), 0.08, 0.86)
	var rim_mat := _mat(Color(0.16, 0.19, 0.22), 0.68, 0.42)
	var soil_mat := _mat(Color(0.12, 0.085, 0.055), 0.0, 1.0)
	var leaf_dark := _mat(Color(0.12, 0.29, 0.19), 0.0, 0.92)
	var leaf_light := _mat(Color(0.26, 0.43, 0.24), 0.0, 0.88)
	var positions := [
		Vector3(-15.0, 0.0, -12.25),
		Vector3(15.0, 0.0, -12.25),
		Vector3(-15.0, 0.0, 12.25),
		Vector3(15.0, 0.0, 12.25)
	]
	for index in range(positions.size()):
		var planter := Node3D.new()
		planter.name = "StreetPlanter_%02d" % (index + 1)
		planter.position = positions[index]
		planter.add_to_group("street_planters")
		add_child(planter)
		_box(planter, Vector3(2.0, 0.68, 0.82), Vector3(0.0, 0.38, 0.0), planter_mat)
		_box(planter, Vector3(2.08, 0.09, 0.9), Vector3(0.0, 0.75, 0.0), rim_mat)
		_box(planter, Vector3(1.82, 0.035, 0.68), Vector3(0.0, 0.81, 0.0), soil_mat)
		for leaf_index in range(5):
			var leaf_x := -0.68 + float(leaf_index) * 0.34
			var leaf := _cylinder(
				planter,
				0.055 if leaf_index % 2 == 0 else 0.045,
				0.82 if leaf_index % 2 == 0 else 0.68,
				Vector3(leaf_x, 1.18, 0.0),
				leaf_light if (leaf_index + index) % 2 == 0 else leaf_dark
			)
			leaf.rotation_degrees.z = float(leaf_index - 2) * 9.0
			leaf.rotation_degrees.x = float((index % 2) * 12 - 6)
		var collar := _box(planter, Vector3(1.82, 0.045, 0.035), Vector3(0.0, 0.48, 0.425), rim_mat)
		collar.name = "PlanterFrontMetalBand"
		var body := StaticBody3D.new()
		body.name = planter.name + "_Collision"
		body.position = positions[index] + Vector3(0.0, 0.38, 0.0)
		body.add_to_group("street_planter_colliders")
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0, 0.76, 0.82)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		add_child(body)



func _build_transit_shelter() -> void:
	# Abrigo aberto de transporte coletivo, com assento, painel de rotas e luz
	# suave. A estrutura fica junto ao terminal, sem fechar a circulação do passeio.
	var metal := _mat(Color(0.045, 0.065, 0.09), 0.78, 0.32)
	var glass := _mat(Color(0.10, 0.28, 0.34), 0.38, 0.22, Color(0.025, 0.09, 0.12))
	var seat_mat := _mat(Color(0.30, 0.19, 0.12), 0.08, 0.82)
	var cyan := _mat(Color(0.06, 0.58, 0.76), 0.22, 0.28, Color(0.035, 0.38, 0.62))
	var shelter := Node3D.new()
	shelter.name = "TransitShelter_South"
	shelter.position = Vector3(-9.0, 0.0, 11.0)
	shelter.add_to_group("street_transit_shelters")
	add_child(shelter)
	# Quatro montantes e cobertura leve; frente voltada para a avenida permanece aberta.
	for x in [-1.85, 1.85]:
		for z in [-0.72, 0.72]:
			_cylinder(shelter, 0.065, 2.65, Vector3(x, 1.32, z), metal)
	_box(shelter, Vector3(4.05, 0.16, 1.82), Vector3(0.0, 2.67, 0.0), metal)
	_box(shelter, Vector3(3.72, 0.055, 1.52), Vector3(0.0, 2.58, 0.0), cyan)
	var front_trim := _box(shelter, Vector3(4.05, 0.09, 0.12), Vector3(0.0, 2.48, -0.84), cyan)
	front_trim.name = "ShelterFrontCanopyTrim"
	var rear_trim := _box(shelter, Vector3(4.05, 0.09, 0.12), Vector3(0.0, 2.48, 0.84), metal)
	rear_trim.name = "ShelterRearCanopyTrim"
	var canopy_brace := _box(shelter, Vector3(3.35, 0.075, 0.075), Vector3(0.0, 2.43, 0.0), metal)
	canopy_brace.name = "ShelterCanopyCrossBrace"
	var left_frame := _box(shelter, Vector3(0.12, 1.48, 0.10), Vector3(-1.78, 1.48, 0.70), metal)
	left_frame.name = "ShelterLeftGlassFrame"
	var right_frame := _box(shelter, Vector3(0.12, 1.48, 0.10), Vector3(1.78, 1.48, 0.70), metal)
	right_frame.name = "ShelterRightGlassFrame"
	# Painel traseiro translúcido e faixa de privacidade em vidro fumê.
	_box(shelter, Vector3(3.55, 1.45, 0.055), Vector3(0.0, 1.48, 0.70), glass)
	_box(shelter, Vector3(3.58, 0.10, 0.08), Vector3(0.0, 0.78, 0.66), metal)
	# Banco linear com ripas separadas para leitura de material na câmera isométrica.
	_box(shelter, Vector3(2.75, 0.14, 0.48), Vector3(0.0, 0.78, 0.30), seat_mat)
	for slat in range(5):
		_box(shelter, Vector3(2.72, 0.035, 0.055), Vector3(0.0, 0.87, 0.08 + float(slat) * 0.105), seat_mat)
	_box(shelter, Vector3(2.72, 0.10, 0.12), Vector3(0.0, 1.20, 0.56), seat_mat)
	var route_panel := Label3D.new()
	route_panel.name = "TransitRoutePanel"
	route_panel.text = "PONTO // TC-04\nCENTRO • LAGUS"
	route_panel.font_size = 18
	route_panel.pixel_size = 0.007
	route_panel.position = Vector3(0.0, 2.12, -0.77)
	route_panel.modulate = Color(0.55, 0.88, 1.0)
	route_panel.outline_size = 5
	shelter.add_child(route_panel)
	# Painel de partidas e faixa fotovoltaica ampliam a leitura funcional do abrigo.
	var board_frame := _mat(Color(0.018, 0.035, 0.055), 0.72, 0.3)
	var board_glass := _mat(Color(0.025, 0.13, 0.19), 0.42, 0.22, Color(0.02, 0.22, 0.34))
	var departure_board := Node3D.new()
	departure_board.name = "TransitDepartureBoard"
	departure_board.position = Vector3(-1.42, 1.62, -0.78)
	departure_board.add_to_group("transit_departure_boards")
	shelter.add_child(departure_board)
	_box(departure_board, Vector3(0.78, 0.94, 0.12), Vector3.ZERO, board_frame)
	var display := _box(departure_board, Vector3(0.62, 0.66, 0.035), Vector3(0.0, 0.0, -0.075), board_glass)
	display.name = "TransitDepartureDisplay"
	var board_label := Label3D.new()
	board_label.name = "TransitDepartureText"
	board_label.text = "LINHA 04\\nCENTRO  →  LAGUS\\nSERVIÇO LOCAL"
	board_label.font_size = 10
	board_label.pixel_size = 0.0045
	board_label.position = Vector3(0.0, 0.0, -0.105)
	board_label.modulate = Color(0.62, 0.94, 1.0)
	board_label.outline_size = 3
	departure_board.add_child(board_label)
	# Sinalização de acesso livre destaca a entrada frontal e mantém o corredor desobstruído.
	var access_panel := Node3D.new()
	access_panel.name = "TransitAccessibilitySign"
	access_panel.position = Vector3(1.42, 1.62, -0.78)
	access_panel.add_to_group("transit_accessibility_signs")
	shelter.add_child(access_panel)
	_box(access_panel, Vector3(0.78, 0.94, 0.12), Vector3.ZERO, board_frame)
	var access_display := _box(access_panel, Vector3(0.62, 0.66, 0.035), Vector3(0.0, 0.0, -0.075), board_glass)
	access_display.name = "TransitAccessibilityDisplay"
	var access_label := Label3D.new()
	access_label.name = "TransitAccessibilityText"
	access_label.text = "ACESSO\\nLIVRE"
	access_label.font_size = 13
	access_label.pixel_size = 0.0055
	access_label.position = Vector3(0.0, 0.0, -0.105)
	access_label.modulate = Color(0.58, 0.96, 0.82)
	access_label.outline_size = 3
	access_panel.add_child(access_label)
	var solar_strip := _box(shelter, Vector3(2.65, 0.045, 0.62), Vector3(0.0, 2.79, 0.0), board_glass)
	solar_strip.name = "TransitShelterSolarStrip"
	for solar_line in range(4):
		var trace := _box(shelter, Vector3(0.025, 0.012, 0.52), Vector3(-0.95 + float(solar_line) * 0.63, 2.82, 0.0), cyan)
		trace.name = "TransitSolarTrace_%02d" % (solar_line + 1)
	var lamp := OmniLight3D.new()
	lamp.name = "TransitShelterLight"
	lamp.position = Vector3(0.0, 2.38, 0.0)
	lamp.light_color = Color(0.34, 0.72, 0.92)
	lamp.light_energy = 0.42
	lamp.omni_range = 5.2
	lamp.shadow_enabled = false
	shelter.add_child(lamp)
	var body := StaticBody3D.new()
	body.name = "TransitShelter_South_Collision"
	body.add_to_group("street_transit_shelter_colliders")
	for x in [-1.85, 1.85]:
		for z in [-0.72, 0.72]:
			var post_shape := BoxShape3D.new()
			post_shape.size = Vector3(0.16, 2.65, 0.16)
			var post_collision := CollisionShape3D.new()
			post_collision.shape = post_shape
			post_collision.position = Vector3(x, 1.32, z)
			body.add_child(post_collision)
	body.position = shelter.position
	add_child(body)

func _build_market_stall() -> void:
	# Pequena banca de feira de rua: traz escala cotidiana e comércio local
	# para o passeio sem substituir as fachadas permanentes do Mercado Lagus.
	var frame := _mat(Color(0.055, 0.075, 0.095), 0.62, 0.42)
	var fabric_a := _mat(Color(0.72, 0.27, 0.16), 0.0, 0.96)
	var fabric_b := _mat(Color(0.88, 0.72, 0.48), 0.0, 0.98)
	var wood := _mat(Color(0.31, 0.18, 0.11), 0.05, 0.9)
	var produce_green := _mat(Color(0.32, 0.58, 0.24), 0.0, 0.88)
	var produce_gold := _mat(Color(0.92, 0.59, 0.16), 0.0, 0.82)
	var stall := Node3D.new()
	stall.name = "StreetMarketStall_Lagus"
	stall.position = Vector3(-1.8, 0.0, -11.0)
	stall.add_to_group("street_market_stalls")
	add_child(stall)
	for x in [-1.35, 1.35]:
		for z in [-0.72, 0.72]:
			_cylinder(stall, 0.055, 2.55, Vector3(x, 1.28, z), frame)
	_box(stall, Vector3(3.05, 0.12, 1.78), Vector3(0.0, 2.58, 0.0), frame)
	for panel_index in range(5):
		_box(stall, Vector3(0.60, 0.10, 1.72), Vector3(-1.20 + float(panel_index) * 0.60, 2.49, 0.0), fabric_a if panel_index % 2 == 0 else fabric_b)
	_box(stall, Vector3(2.72, 0.12, 0.78), Vector3(0.0, 0.88, 0.12), wood)
	_box(stall, Vector3(2.78, 0.08, 0.84), Vector3(0.0, 1.36, 0.12), frame)
	for crate_index in range(3):
		var crate_x := -0.86 + float(crate_index) * 0.86
		_box(stall, Vector3(0.62, 0.30, 0.52), Vector3(crate_x, 1.58, 0.10), wood)
		for item_index in range(3):
			var fruit := MeshInstance3D.new()
			var fruit_mesh := SphereMesh.new()
			fruit_mesh.radius = 0.105
			fruit_mesh.height = 0.21
			fruit.mesh = fruit_mesh
			fruit.position = Vector3(crate_x - 0.18 + float(item_index) * 0.18, 1.82 + float(item_index % 2) * 0.035, 0.10)
			fruit.material_override = produce_green if (crate_index + item_index) % 2 == 0 else produce_gold
			stall.add_child(fruit)
	var sign := Label3D.new()
	sign.name = "MarketStallSign"
	sign.text = "FEIRA // LAGUS"
	sign.font_size = 22
	sign.pixel_size = 0.008
	sign.position = Vector3(0.0, 2.20, 0.91)
	sign.modulate = Color(1.0, 0.82, 0.58)
	sign.outline_size = 5
	stall.add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.name = "MarketStallWarmLight"
	lamp.position = Vector3(0.0, 2.25, 0.35)
	lamp.light_color = Color(1.0, 0.62, 0.34)
	lamp.light_energy = 0.38
	lamp.omni_range = 4.0
	lamp.shadow_enabled = false
	stall.add_child(lamp)
	var body := StaticBody3D.new()
	body.name = "StreetMarketStall_Lagus_Collision"
	body.position = stall.position + Vector3(0.0, 0.48, 0.12)
	body.add_to_group("street_market_stall_colliders")
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.72, 0.96, 0.82)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _build_street_props() -> void:
	# Mobiliário urbano original para dar escala humana e densidade aos passeios.
	_place_street_prop("res://art/environment/street/street_bin.glb", "StreetBin_North", Vector3(-12.0, 0.0, -9.7), Vector3(0.95, 1.4, 0.9))
	_place_street_prop("res://art/environment/street/street_bench.glb", "StreetBench_South", Vector3(10.0, 0.0, 9.7), Vector3(2.0, 1.2, 0.9))
	_place_street_prop("res://art/environment/street/public_terminal.glb", "PublicTerminal_South", Vector3(-3.0, 0.0, 9.7), Vector3(0.9, 2.3, 0.8))

func _place_street_prop(asset_path: String, prop_name: String, origin: Vector3, collision_size: Vector3) -> void:
	var packed: PackedScene = load(asset_path)
	if packed == null:
		push_error("Mobiliário urbano não foi importado: " + asset_path)
		return
	var prop: Node3D = packed.instantiate()
	prop.name = prop_name
	prop.position = origin
	prop.add_to_group("street_props")
	add_child(prop)
	_decorate_street_prop(prop, prop_name)
	if prop_name == "StreetBin_North":
		_attach_angel_search_spot(prop)
	var body := StaticBody3D.new()
	body.name = prop_name + "_Collision"
	body.add_to_group("street_prop_colliders")
	body.position = origin + Vector3(0.0, collision_size.y * 0.5, 0.0)
	var shape := BoxShape3D.new()
	shape.size = collision_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func _decorate_street_prop(prop: Node3D, prop_name: String) -> void:
	# Acabamento luminoso integrado aos três módulos existentes; não altera
	# seus pontos de interação, grupos nem volumes de colisão.
	var details := Node3D.new()
	details.name = "StreetPropVisualDetails"
	prop.add_child(details)
	var frame := _mat(Color(0.025, 0.04, 0.065), 0.72, 0.34)
	var cyan := _mat(Color(0.08, 0.62, 0.78), 0.22, 0.3, Color(0.04, 0.48, 0.78))
	var warm := _mat(Color(0.78, 0.42, 0.16), 0.18, 0.42, Color(0.55, 0.19, 0.035))
	match prop_name:
		"StreetBin_North":
			_box(details, Vector3(0.72, 0.055, 0.055), Vector3(0.0, 0.82, 0.48), cyan)
			_box(details, Vector3(0.12, 0.18, 0.08), Vector3(0.26, 1.12, 0.48), warm)
			var bin_label := Label3D.new()
			bin_label.name = "RecyclingMark"
			bin_label.text = "ECO"
			bin_label.font_size = 16
			bin_label.pixel_size = 0.006
			bin_label.position = Vector3(0.0, 1.18, 0.51)
			bin_label.modulate = Color(0.42, 0.9, 0.82)
			bin_label.outline_size = 4
			details.add_child(bin_label)
		"StreetBench_South":
			_box(details, Vector3(1.65, 0.07, 0.08), Vector3(0.0, 0.62, 0.42), frame)
			_box(details, Vector3(1.35, 0.035, 0.045), Vector3(0.0, 0.68, 0.47), cyan)
			for side in [-1.0, 1.0]:
				_box(details, Vector3(0.07, 0.48, 0.07), Vector3(side * 0.78, 0.28, 0.0), warm)
		"PublicTerminal_South":
			_box(details, Vector3(0.62, 0.92, 0.09), Vector3(0.0, 1.52, 0.43), frame)
			_box(details, Vector3(0.48, 0.62, 0.035), Vector3(0.0, 1.55, 0.49), cyan)
			_box(details, Vector3(0.5, 0.055, 0.04), Vector3(0.0, 2.02, 0.5), warm)
			var terminal_label := Label3D.new()
			terminal_label.name = "PublicNetworkLabel"
			terminal_label.text = "REDE // TC"
			terminal_label.font_size = 13
			terminal_label.pixel_size = 0.005
			terminal_label.position = Vector3(0.0, 2.12, 0.5)
			terminal_label.modulate = Color(0.5, 0.9, 1.0)
			terminal_label.outline_size = 3
			details.add_child(terminal_label)

func _attach_angel_search_spot(prop: Node3D) -> void:
	var spot := Area3D.new()
	spot.name = "AngelSearchSpot"
	spot.set_script(load("res://scripts/street_search_spot.gd"))
	spot.set("spot_id", "lagus_street_bin_01")
	spot.set("spot_kind", "bin")
	spot.position = Vector3(0.0, 0.75, 0.0)
	var shape := SphereShape3D.new()
	shape.radius = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	spot.add_child(collision)
	prop.add_child(spot)


func _build_search_containers() -> void:
	# Contentores industriais acessíveis na rua; cada um tem colisão física e
	# um ponto de busca persistente próprio do Jogo do Anjo.
	var variants := [
		{"name": "SearchContainer_West", "id": "lagus_container_01", "position": Vector3(-12.4, 0.0, 4.6), "color": Color(0.30, 0.16, 0.12)},
		{"name": "SearchContainer_East", "id": "lagus_container_02", "position": Vector3(12.4, 0.0, -4.6), "color": Color(0.10, 0.24, 0.31)},
		{"name": "SearchContainer_ZoneA_01", "id": "zone_a_container_01", "zone_id": "zone_a", "position": Vector3(-13.0, 0.0, -63.0), "color": Color(0.12, 0.27, 0.38)},
		{"name": "SearchContainer_ZoneA_02", "id": "zone_a_container_02", "zone_id": "zone_a", "position": Vector3(13.0, 0.0, -37.0), "color": Color(0.16, 0.32, 0.43)},
		{"name": "SearchContainer_ZoneB_01", "id": "zone_b_container_01", "zone_id": "zone_b", "position": Vector3(37.0, 0.0, -13.0), "color": Color(0.34, 0.19, 0.12)},
		{"name": "SearchContainer_ZoneB_02", "id": "zone_b_container_02", "zone_id": "zone_b", "position": Vector3(63.0, 0.0, 13.0), "color": Color(0.42, 0.24, 0.14)},
		{"name": "SearchContainer_ZoneC_01", "id": "zone_c_container_01", "zone_id": "zone_c", "position": Vector3(-13.0, 0.0, 37.0), "color": Color(0.25, 0.17, 0.39)},
		{"name": "SearchContainer_ZoneC_02", "id": "zone_c_container_02", "zone_id": "zone_c", "position": Vector3(13.0, 0.0, 63.0), "color": Color(0.33, 0.20, 0.48)},
		{"name": "SearchContainer_ZoneD_01", "id": "zone_d_container_01", "zone_id": "zone_d", "position": Vector3(-63.0, 0.0, -13.0), "color": Color(0.11, 0.29, 0.26)},
		{"name": "SearchContainer_ZoneD_02", "id": "zone_d_container_02", "zone_id": "zone_d", "position": Vector3(-37.0, 0.0, 13.0), "color": Color(0.15, 0.37, 0.32)}
	]
	for variant in variants:
		var container := Node3D.new()
		container.name = str(variant["name"])
		container.position = variant["position"]
		var zone_id := str(variant.get("zone_id", ""))
		if not zone_id.is_empty():
			container.set_meta("zone_id", zone_id)
		container.add_to_group("street_search_containers")
		add_child(container)
		var base_color: Color = variant["color"]
		var shell := _mat(base_color, 0.42, 0.68)
		var dark := _mat(Color(0.035, 0.045, 0.06), 0.68, 0.42)
		var edge := _mat(base_color.lightened(0.22), 0.48, 0.55)
		_box(container, Vector3(3.25, 2.05, 1.72), Vector3(0.0, 1.05, 0.0), shell)
		_box(container, Vector3(3.38, 0.12, 1.84), Vector3(0.0, 0.12, 0.0), dark)
		_box(container, Vector3(3.38, 0.12, 1.84), Vector3(0.0, 1.98, 0.0), dark)
		for rib_index in range(16):
			var rib_x := -1.48 + float(rib_index) * 0.197
			_box(container, Vector3(0.045, 1.72, 0.055), Vector3(rib_x, 1.05, 0.89), edge)
			_box(container, Vector3(0.045, 1.72, 0.055), Vector3(rib_x, 1.05, -0.89), edge)
		_box(container, Vector3(0.08, 1.72, 1.72), Vector3(-1.63, 1.05, 0.0), dark)
		_box(container, Vector3(0.08, 1.72, 1.72), Vector3(1.63, 1.05, 0.0), dark)
		_box(container, Vector3(0.10, 1.72, 0.78), Vector3(1.70, 1.05, -0.43), edge)
		_box(container, Vector3(0.10, 1.72, 0.78), Vector3(1.70, 1.05, 0.43), edge)
		# Sinalização territorial diferencia os pontos de busca sem alterar
		# IDs persistentes, áreas de interação ou colisões dos contentores.
		var faction_code := "LAGUS"
		var faction_tint := Color(0.35, 0.72, 0.82)
		match zone_id:
			"zone_a":
				faction_code = "VERTICE"
				faction_tint = Color(0.28, 0.72, 0.95)
			"zone_b":
				faction_code = "FERRUGEM"
				faction_tint = Color(0.94, 0.52, 0.28)
			"zone_c":
				faction_code = "NEBULA"
				faction_tint = Color(0.68, 0.48, 0.96)
			"zone_d":
				faction_code = "MARE"
				faction_tint = Color(0.30, 0.82, 0.68)
		var faction_trim := _mat(faction_tint, 0.24, 0.3, faction_tint * 0.68)
		_box(container, Vector3(2.9, 0.075, 0.08), Vector3(0.0, 1.78, 0.94), faction_trim)
		_box(container, Vector3(0.075, 1.45, 0.08), Vector3(-1.56, 1.05, 0.94), faction_trim)
		var label := Label3D.new()
		label.name = "TerritorialSearchLabel"
		label.text = faction_code + "  //  BUSCA" if not zone_id.is_empty() else "LAGUS  //  BUSCA"
		label.font_size = 17
		label.pixel_size = 0.008
		label.position = Vector3(0.0, 2.28, 0.0)
		label.modulate = faction_tint.lightened(0.16)
		label.outline_size = 5
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		container.add_child(label)

		var body := StaticBody3D.new()
		body.name = str(variant["name"]) + "_Collision"
		body.position = container.position + Vector3(0.0, 1.05, 0.0)
		body.add_to_group("street_search_container_colliders")
		var body_shape := BoxShape3D.new()
		body_shape.size = Vector3(3.3, 2.1, 1.8)
		var body_collision := CollisionShape3D.new()
		body_collision.shape = body_shape
		body.add_child(body_collision)
		add_child(body)

		var spot := Area3D.new()
		spot.name = "AngelContainerSearchSpot"
		spot.set_script(load("res://scripts/street_search_spot.gd"))
		spot.set("spot_id", str(variant["id"]))
		spot.set("spot_kind", "container")
		if not zone_id.is_empty():
			spot.set_meta("zone_id", zone_id)
		spot.position = Vector3(0.0, 1.0, 0.0)
		var search_shape := SphereShape3D.new()
		search_shape.radius = 2.2
		var search_collision := CollisionShape3D.new()
		search_collision.shape = search_shape
		spot.add_child(search_collision)
		container.add_child(spot)

func _build_streetlight(position: Vector3) -> void:
	var packed: PackedScene = load("res://art/environment/street/street_lamp.glb")
	if packed == null:
		push_error("Módulo de poste urbano não foi importado.")
		return
	var lamp := Node3D.new()
	lamp.name = "StreetLamp_%02d" % (get_tree().get_nodes_in_group("street_lamps").size() + 1)
	lamp.position = position
	lamp.add_to_group("street_lamps")
	add_child(lamp)
	var lamp_asset: Node3D = packed.instantiate()
	lamp_asset.name = "StreetLampAsset"
	lamp.add_child(lamp_asset)
	var light := OmniLight3D.new()
	light.name = "StreetLampLED"
	light.position = Vector3(1.14, 3.92, 0.0)
	light.light_color = Color(0.14, 0.62, 0.95)
	light.light_energy = 0.72
	light.omni_range = 8.5
	light.shadow_enabled = false
	lamp.add_child(light)

func _build_player() -> void:
	var player_scene: PackedScene = load("res://scenes/player.tscn")
	player = player_scene.instantiate()
	player.position = Vector3(0.0, 0.0, 3.0)
	add_child(player)

func _build_home_entry_portal() -> void:
	# Entrada visível e iluminada para a residência da Lagoa da Porta.
	var entry := Node3D.new()
	entry.name = "HomeEntryFacade"
	entry.position = Vector3(0.0, 0.0, 7.65)
	entry.add_to_group("home_entry_facade")
	add_child(entry)
	_build_home_path_lighting(entry)
	var frame := _mat(Color(0.035, 0.055, 0.085), 0.72, 0.3)
	var door := _mat(Color(0.035, 0.16, 0.2), 0.45, 0.28, Color(0.02, 0.32, 0.42))
	var neon := _mat(Color(0.04, 0.72, 0.92), 0.25, 0.25, Color(0.04, 0.72, 0.92))
	_box(entry, Vector3(0.22, 3.0, 0.32), Vector3(-1.55, 1.5, 0.0), frame)
	_box(entry, Vector3(0.22, 3.0, 0.32), Vector3(1.55, 1.5, 0.0), frame)
	_box(entry, Vector3(3.32, 0.24, 0.32), Vector3(0.0, 3.0, 0.0), frame)
	_box(entry, Vector3(1.28, 2.55, 0.12), Vector3(0.0, 1.28, -0.12), door)
	_box(entry, Vector3(0.055, 2.35, 0.04), Vector3(0.0, 1.28, -0.20), neon)
	_box(entry, Vector3(0.08, 0.42, 0.08), Vector3(0.48, 1.15, -0.25), frame)
	_box(entry, Vector3(2.65, 0.07, 0.08), Vector3(0.0, 3.28, -0.08), neon)
	var entry_label := Label3D.new()
	entry_label.text = "LAGOA DA PORTA"
	entry_label.font_size = 30
	entry_label.pixel_size = 0.009
	entry_label.position = Vector3(0.0, 3.65, -0.12)
	entry_label.modulate = Color(0.48, 0.9, 1.0)
	entry_label.outline_size = 6
	entry.add_child(entry_label)

	var portal := Area3D.new()
	portal.name = "HomeEntryPortal"
	portal.set_script(load("res://scripts/door_portal.gd"))
	portal.destination_scene = "res://scenes/home_interior.tscn"
	portal.destination_scene_id = "lagoa_da_porta_home"
	portal.destination_spawn = Vector3(0, 0, 1)
	portal.position = Vector3(0, 0, 7.2)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.5, 1.8)
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)


func _build_home_path_lighting(parent: Node3D) -> void:
	# Balizadores de baixa altura destacam o acesso da residência sem bloquear
	# a passagem nem introduzir colisões no portal da Lagoa da Porta.
	var path_lights := Node3D.new()
	path_lights.name = "HomePathLighting"
	path_lights.add_to_group("home_path_lighting")
	parent.add_child(path_lights)
	var housing := _mat(Color(0.025, 0.045, 0.07), 0.72, 0.34)
	var cyan_glow := _mat(Color(0.12, 0.72, 0.86), 0.18, 0.28, Color(0.08, 0.58, 0.82))
	var anchors := [
		Vector3(-2.15, 0.0, -0.85),
		Vector3(2.15, 0.0, -0.85),
		Vector3(-2.15, 0.0, 1.55),
		Vector3(2.15, 0.0, 1.55)
	]
	for index in range(anchors.size()):
		var fixture := Node3D.new()
		fixture.name = "HomePathLight_%02d" % (index + 1)
		fixture.add_to_group("home_path_light_fixtures")
		fixture.position = anchors[index]
		path_lights.add_child(fixture)
		_cylinder(fixture, 0.19, 0.16, Vector3(0.0, 0.08, 0.0), housing)
		_cylinder(fixture, 0.105, 0.72, Vector3(0.0, 0.48, 0.0), housing)
		var cap := _cylinder(fixture, 0.13, 0.08, Vector3(0.0, 0.86, 0.0), cyan_glow)
		cap.name = "EmissiveCap"
		var light := OmniLight3D.new()
		light.name = "PathOmniLight"
		light.position = Vector3(0.0, 0.82, 0.0)
		light.light_color = Color(0.12, 0.68, 0.9)
		light.light_energy = 0.32
		light.omni_range = 2.8
		light.shadow_enabled = false
		fixture.add_child(light)


func _build_angel_club_entry() -> void:
	# Boate do Anjo no núcleo central de Downtown; interior próprio e salvável.
	var origin := Vector3(18.0, 0.0, 12.0)
	_build_facade(origin, Vector3(9.0, 7.0, 5.0), Color(0.075, 0.045, 0.12), "BOATE DO ANJO", Color(0.22, 0.72, 1.0))
	var portal := Area3D.new()
	portal.name = "AngelClubEntryPortal"
	portal.set_script(load("res://scripts/door_portal.gd"))
	portal.destination_scene = "res://scenes/angel_club.tscn"
	portal.destination_scene_id = "downtown_angel_club"
	portal.destination_spawn = Vector3(0.0, 0.0, 7.0)
	portal.position = origin + Vector3(0.0, 0.0, 3.4)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 2.5, 1.8)
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 25.0
	camera.position = CAMERA_OFFSET
	add_child(camera)
	camera.look_at(Vector3(0, 0.8, 0), Vector3.UP)
	camera.current = true

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "VisualFoundationHeader"
	add_child(layer)
	var title := Label.new()
	title.name = "CityTitle"
	title.text = "TOBIAS CITY  //  CENTRO + QUATRO ZONAS — 0.10.0"
	title.position = Vector2(28, 22)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.58, 0.91, 1.0))
	layer.add_child(title)
	var hint := Label.new()
	hint.name = "ExplorationHint"
	hint.text = "EXPLORE A CIDADE • ENFRENTE AMEAÇAS • DESCUBRA NOVOS LUGARES"
	hint.position = Vector2(28, 54)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.82, 0.84, 0.91))
	layer.add_child(hint)
	get_viewport().size_changed.connect(_layout_visual_header.bind(title, hint))
	_layout_visual_header(title, hint)


func _layout_visual_header(title: Label, hint: Label) -> void:
	# O HUD de campanha ocupa o topo em telas estreitas; ocultar o cabeçalho
	# evita sobreposição com vida, inventário e controles móveis.
	var compact_layout := get_viewport().get_visible_rect().size.x < 720.0
	title.visible = not compact_layout
	hint.visible = not compact_layout


func _spawn_raider() -> void:
	var raider_scene: PackedScene = load("res://scenes/raider.tscn")
	if raider_scene == null:
		push_error("Cena do raider não foi carregada.")
		return
	var raider: CharacterBody3D = raider_scene.instantiate()
	raider.name = "Raider_Street_01"
	raider.position = Vector3(5.0, 0.0, -3.0)
	add_child(raider)


func _build_contacts() -> void:
	_spawn_contact("maya", "MAYA // MERCADO", "Tenho suprimentos e equipamentos. Nada é de graça nesta cidade.", Vector3(3.0, 0.0, -8.0), Color(0.82, 0.56, 0.24))
	_spawn_contact("dr_icaro", "DR. ÍCARO // CLÍNICA", "A cidade machuca. Eu conserto pessoas, mas não faço milagres.", Vector3(-13.0, 0.0, 0.0), Color(0.25, 0.72, 0.58))
	_spawn_contact("razor", "RAZOR // CLUBE VÉRTICE", "Quer trabalho? Limpe as ruas e prove seu valor.", Vector3(10.0, 0.0, 8.0), Color(0.64, 0.36, 0.82))

func _spawn_contact(contact_id: String, display_name: String, dialogue: String, origin: Vector3, outfit: Color) -> void:
	var contact := Area3D.new()
	contact.name = "Contact_" + contact_id
	contact.set_script(load("res://scripts/street_contact.gd"))
	contact.set("contact_id", contact_id)
	contact.set("display_name", display_name)
	contact.set("dialogue_line", dialogue)
	contact.set("outfit_color", outfit)
	contact.position = origin
	add_child(contact)


func _build_clinic_front(parent: Node3D) -> void:
	# Fachada compacta da clínica do Dr. Ícaro, ligada ao contato já existente.
	# A entrada fica aberta para preservar a circulação e a aproximação do jogador.
	var clinic := Node3D.new()
	clinic.name = "ClinicFront_Centro"
	clinic.position = Vector3(-10.35, 0.0, 0.45)
	clinic.add_to_group("center_clinic_fronts")
	parent.add_child(clinic)
	var frame := _mat(Color(0.035, 0.075, 0.09), 0.58, 0.4)
	var wall := _mat(Color(0.13, 0.22, 0.24), 0.12, 0.78)
	var teal := _mat(Color(0.18, 0.78, 0.68), 0.22, 0.3, Color(0.06, 0.52, 0.4))
	var pale := _mat(Color(0.78, 0.9, 0.84), 0.04, 0.52, Color(0.16, 0.34, 0.25))
	var glass := _mat(Color(0.06, 0.19, 0.22), 0.62, 0.22)
	# Duas laterais e cobertura formam uma fachada aberta, não um bloco fechado.
	for x in [-2.0, 2.0]:
		_box(clinic, Vector3(0.18, 3.0, 0.18), Vector3(x, 1.5, -1.35), frame)
		_box(clinic, Vector3(0.18, 2.4, 0.18), Vector3(x, 1.2, 1.25), frame)
	_box(clinic, Vector3(4.35, 0.2, 3.15), Vector3(0.0, 3.0, -0.05), frame)
	_box(clinic, Vector3(4.05, 0.12, 2.9), Vector3(0.0, 3.13, -0.05), teal)
	# Painel traseiro com visor de triagem e identificação clínica.
	_box(clinic, Vector3(3.8, 2.15, 0.16), Vector3(0.0, 1.18, -1.38), wall)
	_box(clinic, Vector3(1.75, 0.78, 0.08), Vector3(0.0, 1.82, -1.27), glass)
	_box(clinic, Vector3(0.12, 0.58, 0.06), Vector3(0.0, 1.82, -1.20), pale)
	_box(clinic, Vector3(0.48, 0.12, 0.06), Vector3(0.0, 1.82, -1.19), pale)
	# Molduras, sinalização lateral e proteção do visor dão leitura própria à fachada.
	_box(clinic, Vector3(1.95, 0.1, 0.12), Vector3(0.0, 2.28, -1.18), teal)
	_box(clinic, Vector3(1.95, 0.1, 0.12), Vector3(0.0, 1.36, -1.18), teal)
	_box(clinic, Vector3(0.12, 0.95, 0.12), Vector3(-0.98, 1.82, -1.18), frame)
	_box(clinic, Vector3(0.12, 0.95, 0.12), Vector3(0.98, 1.82, -1.18), frame)
	# Cruz clínica iluminada como marco visual legível à distância.
	_box(clinic, Vector3(0.72, 0.14, 0.08), Vector3(1.25, 2.48, 1.64), teal)
	_box(clinic, Vector3(0.14, 0.72, 0.08), Vector3(1.25, 2.48, 1.64), teal)
	# Balcão de atendimento e banco de espera.
	_box(clinic, Vector3(3.25, 0.82, 0.62), Vector3(0.0, 0.48, 0.25), frame)
	_box(clinic, Vector3(2.9, 0.08, 0.5), Vector3(0.0, 0.93, 0.25), pale)
	_box(clinic, Vector3(1.8, 0.16, 0.48), Vector3(0.0, 0.28, 1.55), teal)
	for leg_x in [-0.72, 0.72]:
		_box(clinic, Vector3(0.1, 0.28, 0.1), Vector3(leg_x, 0.14, 1.55), frame)
	var sign := Label3D.new()
	sign.name = "ClinicFrontSign"
	sign.text = "DR. ÍCARO  //  CLÍNICA"
	sign.font_size = 20
	sign.pixel_size = 0.009
	sign.position = Vector3(0.0, 2.55, 1.58)
	sign.modulate = Color(0.68, 1.0, 0.88)
	clinic.add_child(sign)
	var subtitle := Label3D.new()
	subtitle.name = "ClinicServiceLabel"
	subtitle.text = "TRIAGEM  •  REPARO  •  SAÚDE"
	subtitle.font_size = 11
	subtitle.pixel_size = 0.008
	subtitle.position = Vector3(0.0, 1.25, 1.61)
	subtitle.modulate = Color(0.76, 0.9, 0.86)
	clinic.add_child(subtitle)
	var light := OmniLight3D.new()
	light.name = "ClinicFrontLight"
	light.position = Vector3(0.0, 2.55, 0.0)
	light.light_color = Color(0.25, 0.92, 0.72)
	light.light_energy = 0.62
	light.omni_range = 5.5
	clinic.add_child(light)
	var body := StaticBody3D.new()
	body.name = "ClinicRearCollision"
	body.position = Vector3(0.0, 1.1, -1.48)
	body.add_to_group("center_clinic_colliders")
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(3.9, 2.2, 0.2)
	shape.shape = bounds
	body.add_child(shape)
	clinic.add_child(body)

	# Primeiro módulo de fachada autoral do Centro: molduras, vitrine lateral,
	# grelhas técnicas, marquise de entrada e acabamento sem fechar a passagem.
	var facade := Node3D.new()
	facade.name = "ClinicFacadeModule_Centro"
	facade.add_to_group("center_facade_modules")
	facade.set_meta("facade_type", "clinic")
	clinic.add_child(facade)
	_box(facade, Vector3(4.12, 0.16, 0.24), Vector3(0.0, 2.78, -1.30), frame).name = "ClinicFacadeCrown"
	_box(facade, Vector3(4.08, 0.12, 0.22), Vector3(0.0, 0.18, -1.28), frame).name = "ClinicFacadePlinth"
	for side_index in range(2):
		var side_x := -1.48 if side_index == 0 else 1.48
		_box(facade, Vector3(0.82, 1.12, 0.07), Vector3(side_x, 1.72, -1.265), glass).name = "ClinicFacadeWindow_%02d" % (side_index + 1)
		_box(facade, Vector3(0.94, 0.08, 0.12), Vector3(side_x, 2.31, -1.22), teal)
		_box(facade, Vector3(0.94, 0.08, 0.12), Vector3(side_x, 1.13, -1.22), teal)
		_box(facade, Vector3(0.07, 1.28, 0.12), Vector3(side_x - 0.47, 1.72, -1.22), frame)
		_box(facade, Vector3(0.07, 1.28, 0.12), Vector3(side_x + 0.47, 1.72, -1.22), frame)
		var service_vent := _box(facade, Vector3(0.62, 0.34, 0.30), Vector3(side_x, 2.52, -0.82), frame)
		service_vent.name = "ClinicFacadeVent_%02d" % (side_index + 1)
		for vent_line in range(4):
			_box(facade, Vector3(0.48, 0.025, 0.035), Vector3(side_x, 2.40 + float(vent_line) * 0.075, -0.64), pale)
	_box(facade, Vector3(3.25, 0.13, 0.82), Vector3(0.0, 2.95, 1.62), frame).name = "ClinicEntranceCanopy"
	_box(facade, Vector3(3.05, 0.055, 0.68), Vector3(0.0, 3.04, 1.62), teal).name = "ClinicCanopyLightStrip"
	for support_x in [-1.42, 1.42]:
		_box(facade, Vector3(0.09, 0.78, 0.10), Vector3(support_x, 2.52, 1.91), frame)
	for edge_index in range(2):
		_box(facade, Vector3(0.055, 2.35, 0.08), Vector3(-2.08 if edge_index == 0 else 2.08, 1.45, 1.42), teal)
	facade.set_meta("visual_only", true)

func _build_centro_gallery_entry() -> void:
	# A entrada leva ao interior comercial; o anexo mantém acesso e colisão próprios.
	var portal := Area3D.new()
	portal.name = "CentroGalleryEntryPortal"
	portal.set_script(load("res://scripts/door_portal.gd"))
	portal.destination_scene = "res://scenes/centro_gallery_interior.tscn"
	portal.destination_scene_id = "centro_gallery_interior"
	portal.destination_spawn = Vector3(0.0, 0.0, -5.0)
	portal.prompt_text = "E — ENTRAR NA GALERIA"
	portal.position = Vector3(7.0, 0.0, 10.25)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.5, 1.5)
	collision.shape = shape
	portal.add_child(collision)
	add_child(portal)
