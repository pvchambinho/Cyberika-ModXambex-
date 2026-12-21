extends SceneTree
## Confere que o GLB exportado contém malha, esqueleto e animações esperadas.

func _initialize() -> void:
	var packed: PackedScene = load("res://art/characters/player/player.glb")
	if packed == null:
		_fail("GLB do protagonista não foi importado como PackedScene.")
		return
	var model := packed.instantiate()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	var animators := model.find_children("*", "AnimationPlayer", true, false)
	if meshes.is_empty() or skeletons.is_empty() or animators.is_empty():
		_fail("GLB sem malha, esqueleto ou AnimationPlayer.")
		return
	var valid_meshes := 0
	for mesh_node in meshes:
		if (mesh_node as MeshInstance3D).mesh != null:
			valid_meshes += 1
	if valid_meshes == 0:
		_fail("GLB importou MeshInstance3D sem recursos de malha.")
		return
	var animator := animators[0] as AnimationPlayer
	for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
		if not animator.has_animation(clip):
			_fail("Clip de animação ausente: " + clip)
			return
	print("PLAYER_ASSET_OK: %d/%d valid meshes, %d skeletons, idle/walk/attack." % [valid_meshes, meshes.size(), skeletons.size()])
	model.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error("PLAYER_ASSET_VALIDATION_FAILED: " + message)
	quit(1)
