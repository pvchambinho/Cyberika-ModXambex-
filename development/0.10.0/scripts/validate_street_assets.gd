extends SceneTree
## Confere os três módulos arquitetônicos GLB usados na rua inicial.

func _initialize() -> void:
	var paths := [
		"res://art/environment/street/lagus_market.glb",
		"res://art/environment/street/workshop_07.glb",
		"res://art/environment/street/lagoa_residential.glb"
	]
	for asset_path in paths:
		var packed: PackedScene = load(asset_path)
		if packed == null:
			_fail("Asset arquitetônico não foi importado: " + asset_path)
			return
		var instance: Node3D = packed.instantiate()
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			_fail("Módulo arquitetônico sem malha combinada: " + asset_path)
			return
		var material_surfaces := 0
		for mesh_node in meshes:
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance.mesh == null:
				continue
			for surface in range(mesh_instance.mesh.get_surface_count()):
				if mesh_instance.mesh.surface_get_material(surface) != null:
					material_surfaces += 1
		if material_surfaces < 5:
			_fail("Módulo sem superfícies PBR suficientes: " + asset_path)
			return
		print("STREET_ASSET_OK: %s — %d combined meshes, %d material surfaces." % [asset_path, meshes.size(), material_surfaces])
		instance.free()
	quit(0)

func _fail(message: String) -> void:
	push_error("STREET_ASSET_VALIDATION_FAILED: " + message)
	quit(1)
