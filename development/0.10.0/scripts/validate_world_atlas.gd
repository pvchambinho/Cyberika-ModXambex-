extends SceneTree
## Validação estrutural do atlas; preserva os bairros sem atribuição até revisão cartográfica.

const ATLAS_PATH := "res://data/world/territorial_atlas.json"
const EXPECTED_ZONES := ["zone_a", "zone_b", "zone_c", "zone_d"]
const EXPECTED_ZONE_NAMES := ["Zona A", "Zona B", "Zona C", "Zona D"]
const EXPECTED_FACTIONS := ["faction_a", "faction_b", "faction_c", "faction_d"]
const EXPECTED_FACTION_NAMES := ["Consórcio Vértice", "Liga da Ferrugem", "Coletivo Nébula", "Clã da Maré"]
const EXPECTED_GANGS := ["gang_a1", "gang_a2", "gang_b1", "gang_b2", "gang_c1", "gang_c2", "gang_d1", "gang_d2"]
const EXPECTED_GANG_NAMES := ["Cães de Vidro", "Linha de Choque", "Forja Baixa", "Martelo Cinza", "Sinal Fantasma", "Máscaras de Dados", "Cais Seco", "Dentes do Rio"]
const EXPECTED_NEIGHBORHOOD_DISTRIBUTION := [4, 4, 4, 3]

const EXPECTED_NEIGHBORHOOD_IDS := [
	"palame", "santa_rita", "pinheiro", "avenida", "bom_jardim",
	"vicentino", "bela_vista", "cruz", "campos", "castelo_branco",
	"santos_dumont", "suti", "centenario", "zona_de_expansao", "sao_jose"
]
const EXPECTED_NEIGHBORHOOD_NAMES := [
	"Palame", "Santa Rita", "Pinheiro", "Avenida", "Bom Jardim",
	"Vicentino", "Bela Vista", "Cruz", "Campos", "Castelo Branco",
	"Santos Dumont", "Suti", "Centenário", "Zona de Expansão", "São José"
]

const EXPECTED_REFERENCE_ORIENTATIONS := [
	"southwest", "west", "west_southwest", "west", "north_northwest",
	"central", "north_central", "northwest", "south", "south_central",
	"southeast_central", "southeast", "east", "northeast", "southeast_south"
]

func _initialize() -> void:
	var file := FileAccess.open(ATLAS_PATH, FileAccess.READ)
	if file == null:
		_fail("Não foi possível abrir o atlas: " + ATLAS_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("O atlas não contém um objeto JSON válido.")
		return

	if str(parsed.get("schema_version", "")) != "1.0" or str(parsed.get("project", "")) != "Cyberika: Tobias City":
		_fail("Versão de esquema ou identidade do projeto divergente no atlas.")
		return

	var world: Dictionary = parsed.get("world_model", {})
	var zones: Array = world.get("zones", [])
	var factions: Array = world.get("factions", [])
	var gangs: Array = world.get("gangs", [])
	var neighborhoods: Array = world.get("neighborhoods", [])
	if zones.size() != 4 or factions.size() != 4 or gangs.size() != 8 or neighborhoods.size() != 15:
		_fail("Estrutura territorial esperada: 4 zonas, 4 facções, 8 gangues e 15 bairros.")
		return

	var core: Dictionary = world.get("central_core", {})
	if core.get("id", "") != "centro" or core.get("name", "") != "Centro" or core.get("role", "") != "central_commercial_narrative_hub":
		_fail("O Centro precisa preservar identidade e função de núcleo comercial e narrativo da cidade.")
		return

	var zone_ids: Dictionary = {}
	for zone_index in range(zones.size()):
		var zone: Dictionary = zones[zone_index]
		var zone_id := str(zone.get("id", ""))
		if zone_id.is_empty() or zone_ids.has(zone_id):
			_fail("ID de zona vazio ou duplicado: " + zone_id)
			return
		zone_ids[zone_id] = true
		if zone_id != EXPECTED_ZONES[zone_index] or str(zone.get("name", "")) != EXPECTED_ZONE_NAMES[zone_index]:
			_fail("As quatro zonas devem manter IDs e nomes canônicos em ordem: " + zone_id)
			return
		if str(zone.get("faction_id", "")) != EXPECTED_FACTIONS[zone_index]:
			_fail("Cada zona deve manter sua facção canônica correspondente: " + zone_id)
			return
		var linked_neighborhoods = zone.get("neighborhood_ids", [])
		if typeof(linked_neighborhoods) != TYPE_ARRAY or not linked_neighborhoods.is_empty():
			_fail("Bairros não podem ser atribuídos antes da revisão cartográfica: " + zone_id)
			return
	if zone_ids.size() != EXPECTED_ZONES.size():
		_fail("O atlas deve usar exatamente as quatro zonas cardeais previstas.")
		return
	for expected_zone in EXPECTED_ZONES:
		if not zone_ids.has(expected_zone):
			_fail("Zona cardeal ausente: " + expected_zone)
			return

	var faction_ids: Dictionary = {}
	var faction_gangs: Dictionary = {}
	for faction_index in range(factions.size()):
		var faction: Dictionary = factions[faction_index]
		var faction_id := str(faction.get("id", ""))
		if faction_id.is_empty() or faction_ids.has(faction_id):
			_fail("ID de facção vazio ou duplicado: " + faction_id)
			return
		if faction_id != EXPECTED_FACTIONS[faction_index] or str(faction.get("name", "")) != EXPECTED_FACTION_NAMES[faction_index]:
			_fail("Identidade ou nome canônico de facção divergente: " + faction_id)
			return
		faction_ids[faction_id] = true
		var dominant_zone := str(faction.get("dominant_zone_id", ""))
		if dominant_zone != EXPECTED_ZONES[faction_index] or not zone_ids.has(dominant_zone):
			_fail("Cada facção deve manter sua zona dominante canônica: " + faction_id)
			return
		var gang_ids: Array = faction.get("gang_ids", [])
		var expected_gang_pair := [EXPECTED_GANGS[faction_index * 2], EXPECTED_GANGS[faction_index * 2 + 1]]
		if gang_ids != expected_gang_pair:
			_fail("Cada facção deve manter exatamente seu par canônico de gangues: " + faction_id)
			return
		faction_gangs[faction_id] = gang_ids
	for expected_faction in EXPECTED_FACTIONS:
		if not faction_ids.has(expected_faction):
			_fail("Facção prevista ausente: " + expected_faction)
			return

	var gang_ids_seen: Dictionary = {}
	var gang_counts: Dictionary = {}
	for gang_index in range(gangs.size()):
		var gang: Dictionary = gangs[gang_index]
		var gang_id := str(gang.get("id", ""))
		var zone_id := str(gang.get("zone_id", ""))
		var faction_id := str(gang.get("faction_id", ""))
		if gang_id.is_empty() or gang_ids_seen.has(gang_id):
			_fail("ID de gangue vazio ou duplicado: " + gang_id)
			return
		if gang_id != EXPECTED_GANGS[gang_index] or str(gang.get("name", "")) != EXPECTED_GANG_NAMES[gang_index]:
			_fail("Identidade ou nome canônico de gangue divergente: " + gang_id)
			return
		if not zone_ids.has(zone_id) or not faction_ids.has(faction_id):
			_fail("Gangue com vínculo territorial inválido: " + gang_id)
			return
		var zone_faction := ""
		for zone in zones:
			if str(zone.get("id", "")) == zone_id:
				zone_faction = str(zone.get("faction_id", ""))
				break
		if zone_faction != faction_id or not faction_gangs.get(faction_id, []).has(gang_id):
			_fail("Gangue não corresponde à facção dominante da zona: " + gang_id)
			return
		gang_ids_seen[gang_id] = true
		gang_counts[zone_id] = int(gang_counts.get(zone_id, 0)) + 1
	for expected_gang in EXPECTED_GANGS:
		if not gang_ids_seen.has(expected_gang):
			_fail("Gangue prevista ausente: " + expected_gang)
			return
	for zone_id in EXPECTED_ZONES:
		if int(gang_counts.get(zone_id, 0)) != 2:
			_fail("Cada zona deve ter exatamente duas gangues: " + zone_id)
			return

	var neighborhood_ids: Dictionary = {}
	var neighborhood_names: Dictionary = {}
	var ordered_neighborhood_ids: Array[String] = []
	var ordered_neighborhood_names: Array[String] = []
	for neighborhood in neighborhoods:
		var neighborhood_id := str(neighborhood.get("id", ""))
		if neighborhood_id.is_empty() or neighborhood_ids.has(neighborhood_id):
			_fail("ID de bairro vazio ou duplicado: " + neighborhood_id)
			return
		if neighborhood.get("zone_id", null) != null:
			_fail("Bairro foi atribuído antes da validação cartográfica: " + str(neighborhood.get("name", "")))
			return
		if neighborhood.get("mapping_status", "") != "pending_verified_cartography":
			_fail("Bairro sem status explícito de validação pendente: " + neighborhood_id)
			return
		var neighborhood_name := str(neighborhood.get("name", ""))
		if neighborhood_name.is_empty() or neighborhood_names.has(neighborhood_name):
			_fail("Nome de bairro vazio ou duplicado: " + neighborhood_name)
			return
		neighborhood_ids[neighborhood_id] = true
		neighborhood_names[neighborhood_name] = true
		ordered_neighborhood_ids.append(neighborhood_id)
		ordered_neighborhood_names.append(neighborhood_name)

	if ordered_neighborhood_ids != EXPECTED_NEIGHBORHOOD_IDS:
		_fail("A lista e a ordem dos 15 bairros devem corresponder ao inventário cartográfico documentado.")
		return
	if ordered_neighborhood_names != EXPECTED_NEIGHBORHOOD_NAMES:
		_fail("Os nomes dos 15 bairros devem corresponder ao inventário cartográfico documentado.")
		return
	for index in range(neighborhoods.size()):
		var neighborhood: Dictionary = neighborhoods[index]
		if str(neighborhood.get("reference_orientation", "")) != EXPECTED_REFERENCE_ORIENTATIONS[index]:
			_fail("Orientação aproximada diverge do registro cartográfico UFS 2022: " + str(neighborhood.get("id", "")))
			return
		if str(neighborhood.get("orientation_evidence", "")) != "ufs_figure_06_2022" or str(neighborhood.get("orientation_precision", "")) != "approximate_visual_reference_not_geometry":
			_fail("Referência de orientação não pode ser tratada como geometria: " + str(neighborhood.get("id", "")))
			return
	if neighborhood_ids.has(str(core.get("id", ""))):
		_fail("O Centro é o núcleo central e não pode ser duplicado como bairro periférico.")
		return

	var mapping_policy: Dictionary = parsed.get("mapping_policy", {})
	if mapping_policy.get("assign_neighborhoods_only_after", "") != "verified_contiguous_cartographic_review":
		_fail("A atribuição territorial exige revisão cartográfica contínua e verificada.")
		return
	if mapping_policy.get("do_not_invent_road_geometry", false) != true:
		_fail("A política deve proibir geometria viária inventada.")
		return
	var target_distribution = mapping_policy.get("target_distribution", [])
	if typeof(target_distribution) != TYPE_ARRAY or target_distribution.size() != EXPECTED_NEIGHBORHOOD_DISTRIBUTION.size():
		_fail("Distribuição-alvo dos 15 bairros deve permanecer 4/4/4/3.")
		return
	for index in range(EXPECTED_NEIGHBORHOOD_DISTRIBUTION.size()):
		if int(target_distribution[index]) != EXPECTED_NEIGHBORHOOD_DISTRIBUTION[index]:
			_fail("Distribuição-alvo dos 15 bairros deve permanecer 4/4/4/3.")
			return
	var continuous_world: Dictionary = parsed.get("continuous_world", {})
	if continuous_world.get("enabled", false) != true or continuous_world.get("travel_mode", "") != "continuous_on_foot" or continuous_world.get("mandatory_district_teleport", true) != false:
		_fail("A exploração deve permanecer contínua e sem teleporte obrigatório entre distritos.")
		return
	var home: Dictionary = parsed.get("player_home", {})
	if home.get("neighborhood_reference", "") != "Lagoa da Porta":
		_fail("A residência do protagonista deve permanecer em Lagoa da Porta.")
		return
	if home.get("street_reference", "") != "Travessa Maria Alves de Menezes (Maria Mulata)":
		_fail("A referência de rua da residência deve permanecer identificada corretamente.")
		return
	if home.get("street_reference_usage", "") != "cartographic_only":
		_fail("A referência de rua da residência deve ser usada somente para localização cartográfica.")
		return
	if home.get("exact_coordinates_status", "") != "not_verified":
		_fail("Não declarar coordenadas residenciais sem verificação.")
		return

	print("ATLAS_OK: Centro + 4 zonas + 4 facções + 8 gangues + 15 bairros únicos; atribuições geográficas preservadas como pendentes.")
	quit(0)

func _fail(message: String) -> void:
	push_error("ATLAS_VALIDATION_FAILED: " + message)
	quit(1)
