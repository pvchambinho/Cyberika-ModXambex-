extends RefCounted
## Resolve a cena inicial a partir do identificador persistido do jogador.

const OUTSIDE_SCENE := "res://scenes/visual_foundation.tscn"
const HOME_SCENE := "res://scenes/home_interior.tscn"
const ANGEL_CLUB_SCENE := "res://scenes/angel_club.tscn"
const CENTRO_GALLERY_SCENE := "res://scenes/centro_gallery_interior.tscn"

func get_scene_path(scene_id: String) -> String:
	match scene_id:
		"lagoa_da_porta_home":
			return HOME_SCENE
		"downtown_angel_club":
			return ANGEL_CLUB_SCENE
		"centro_gallery_interior":
			return CENTRO_GALLERY_SCENE
		"lagoa_da_porta_outside", "":
			return OUTSIDE_SCENE
		_:
			# IDs ainda não migrados continuam recuperáveis pela rua inicial; não inventa interiores.
			return OUTSIDE_SCENE
