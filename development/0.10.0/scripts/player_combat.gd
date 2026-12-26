extends Node
## Ataque em tempo real com alcance e direção, desacoplado do controlador de movimento.

@export var attack_range: float = 1.75
@export var pistol_range: float = 14.0
@export var attack_cooldown: float = 0.48
var actor: CharacterBody3D
var cooldown_left: float = 0.0

func _ready() -> void:
	actor = get_parent() as CharacterBody3D

func _physics_process(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left <= 0.0 and Input.is_action_just_pressed("attack"):
		_attack()

func _attack() -> void:
	if not is_instance_valid(actor):
		return
	if bool(actor.get("is_dead")):
		return
	cooldown_left = attack_cooldown
	var animation_controller := actor.get_node_or_null("AnimationController")
	if is_instance_valid(animation_controller) and animation_controller.has_method("play_attack"):
		animation_controller.call("play_attack")
	var player_data: Dictionary = SaveManager.state.get("player", {})
	var damage: int = int(player_data.get("weapon_damage", 28))
	var weapon_id := str(player_data.get("equipped_weapon", "pistol_mk1"))
	var catalog := EconomyManager.get_catalog()
	var weapon_data: Dictionary = catalog.get(weapon_id, {})
	var effective_range := float(weapon_data.get("weapon_range", player_data.get("weapon_range", pistol_range if weapon_id.begins_with("pistol") else attack_range)))
	var visual_root: Node3D = actor.get_node("VisualRoot") as Node3D
	var yaw: float = visual_root.rotation.y
	var facing: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var best_target: Node3D = null
	var best_distance: float = effective_range
	for candidate in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = candidate as Node3D
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var offset: Vector3 = enemy.global_position - actor.global_position
		var distance: float = Vector2(offset.x, offset.z).length()
		var direction: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized()
		if distance < best_distance and (distance < 0.75 or facing.dot(direction) > 0.15) and _has_line_of_sight(enemy):
			best_distance = distance
			best_target = enemy
	if is_instance_valid(best_target):
		print("COMBAT_SAVE_TRACE: before_take_damage combat_id=", get_instance_id(), " save_manager_id=", SaveManager.get_instance_id(), " blocked=", SaveManager.save_write_blocked, " target=", best_target.get_path(), " health=", best_target.get("health"))
		if OS.has_feature("editor") or OS.has_feature("debug"):
			print("COMBAT_DIAGNOSTIC: attack instance=", get_instance_id(), " damage=", damage, " target=", best_target.get_path(), " health_before=", best_target.get("health"))
		best_target.call("take_damage", damage, actor.global_position)
		print("COMBAT_SAVE_TRACE: after_take_damage combat_id=", get_instance_id(), " save_manager_id=", SaveManager.get_instance_id(), " blocked=", SaveManager.save_write_blocked, " target_valid=", is_instance_valid(best_target), " target_health=", best_target.get("health") if is_instance_valid(best_target) else -1)
		if OS.has_feature("editor") or OS.has_feature("debug"):
			print("COMBAT_DIAGNOSTIC: health_after=", best_target.get("health"))


func _has_line_of_sight(enemy: Node3D) -> bool:
	# Disparos não atravessam paredes ou estruturas sólidas.
	var origin := actor.global_position + Vector3.UP * 1.0
	var destination := enemy.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [actor.get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == enemy
