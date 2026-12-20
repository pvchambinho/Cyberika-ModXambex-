extends SceneTree
## Valida o GLB variante dos invasores gerado no pipeline Blender.

func _initialize() -> void:
	var packed: PackedScene = load("res://art/characters/enemies/raider/raider.glb")
	if packed == null:
		_fail("GLB do invasor não foi importado como PackedScene.")
		return
	var model := packed.instantiate()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	var animators := model.find_children("*", "AnimationPlayer", true, false)
	if meshes.is_empty() or skeletons.is_empty() or animators.is_empty():
		_fail("GLB do invasor sem malha, esqueleto ou AnimationPlayer.")
		return
	var animator := animators[0] as AnimationPlayer
	for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
		if not animator.has_animation(clip):
			_fail("Clip ausente no invasor: " + clip)
			return
	print("RAIDER_ASSET_OK: %d meshes, rig and idle/walk/attack." % meshes.size())
	model.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error("RAIDER_ASSET_VALIDATION_FAILED: " + message)
	quit(1)
