extends RefCounted
## Resolve a cena inicial a partir do identificador persistido do jogador.

const OUTSIDE_SCENE := "res://scenes/visual_foundation.tscn"
const HOME_SCENE := "res://scenes/home_interior.tscn"

func get_scene_path(scene_id: String) -> String:
	match scene_id:
		"lagoa_da_porta_home":
			return HOME_SCENE
		"lagoa_da_porta_outside", "":
			return OUTSIDE_SCENE
		_:
			# IDs ainda não migrados continuam recuperáveis pela rua inicial; não inventa interiores.
			return OUTSIDE_SCENE
