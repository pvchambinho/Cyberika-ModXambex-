extends SceneTree
## Valida os três modelos 3D originais dos contatos da campanha.

func _initialize() -> void:
    var expected := {
        "maya": "MAYA_MARKETAPRON",
        "dr_icaro": "DR_ICARO_CLINICCOATFRONTLEFT",
        "razor": "RAZOR_SHOULDERARMORLEFT"
    }
    for contact_id in expected:
        var path := "res://art/characters/contacts/%s.glb" % contact_id
        var packed := load(path) as PackedScene
        if packed == null:
            _fail("Modelo de contato não importado: " + path)
            return
        var model := packed.instantiate()
        var meshes := model.find_children("*", "MeshInstance3D", true, false)
        var skeletons := model.find_children("*", "Skeleton3D", true, false)
        var animators := model.find_children("*", "AnimationPlayer", true, false)
        if meshes.size() < 20 or skeletons.is_empty() or animators.is_empty():
            _fail("Contato sem malha, rig ou AnimationPlayer: " + contact_id)
            return
        var names: Array[String] = []
        for node in model.find_children("*", "", true, false):
            names.append(str(node.name).to_upper())
        if not names.has(str(expected[contact_id])):
            _fail("Acessório de identidade ausente no modelo: " + contact_id)
            return
        var animator := animators[0] as AnimationPlayer
        for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
            if not animator.has_animation(clip):
                _fail("Clip ausente em %s: %s" % [contact_id, clip])
                return
            var animation := animator.get_animation(clip)
            if animation == null or animation.length <= 0.0 or animation.get_track_count() == 0:
                _fail("Clip inválido em %s: %s" % [contact_id, clip])
                return
        print("CONTACT_ASSET_OK: %s, %d meshes, rig and six gameplay clips." % [contact_id, meshes.size()])
        model.free()
    await process_frame
    quit(0)

func _fail(message: String) -> void:
    push_error("CONTACT_ASSET_VALIDATION_FAILED: " + message)
    quit(1)
