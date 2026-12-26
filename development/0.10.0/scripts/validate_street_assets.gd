extends SceneTree
## Valida integridade geométrica e materiais dos módulos GLB de edifícios e rua.

func _initialize() -> void:
	var paths := [
		"res://art/environment/street/lagus_market.glb",
		"res://art/environment/street/centro_commercial.glb",
		"res://art/environment/street/centro_civic_hub.glb",
		"res://art/environment/street/centro_residential_gallery.glb",
		"res://art/environment/street/centro_gallery_annex.glb",
		"res://art/environment/street/workshop_07.glb",
		"res://art/environment/street/lagoa_residential.glb",
		"res://art/environment/street/richelieu_atelier.glb",
		"res://art/environment/street/street_bin.glb",
		"res://art/environment/street/street_bench.glb",
		"res://art/environment/street/public_terminal.glb",
		"res://art/environment/street/street_lamp.glb",
		"res://art/environment/street/pedestrian_signal.glb"
	]
	for asset_path in paths:
		var packed: PackedScene = load(asset_path)
		if packed == null:
			_fail("Asset arquitetônico não foi importado: " + asset_path)
			return
		var instance: Node3D = packed.instantiate()
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			_fail("Módulo arquitetônico sem MeshInstance3D: " + asset_path)
			return
		var surface_count := 0
		var material_surfaces := 0
		var valid_bounds := false
		for mesh_node in meshes:
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance.mesh == null:
				_fail("MeshInstance3D sem malha: " + asset_path + " / " + mesh_instance.name)
				return
			var bounds := mesh_instance.mesh.get_aabb()
			if bounds.size.length() > 1.0:
				valid_bounds = true
			for surface in range(mesh_instance.mesh.get_surface_count()):
				surface_count += 1
				if mesh_instance.mesh.surface_get_material(surface) != null:
					material_surfaces += 1
		if not valid_bounds:
			_fail("Módulo com bounds vazios ou escala inválida: " + asset_path)
			return
		if surface_count < 5 or material_surfaces < 5:
			_fail("Módulo sem geometria/material PBR suficiente: " + asset_path)
			return
		print("STREET_ASSET_OK: %s — %d meshes, %d surfaces, %d materials." % [asset_path, meshes.size(), surface_count, material_surfaces])
		instance.free()
	quit(0)

func _fail(message: String) -> void:
	push_error("STREET_ASSET_VALIDATION_FAILED: " + message)
	quit(1)
