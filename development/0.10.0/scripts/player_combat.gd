extends Node
## Ataque em tempo real com alcance e direção, desacoplado do controlador de movimento.

@export var attack_range: float = 1.75
@export var attack_cooldown: float = 0.48
var actor: CharacterBody3D
var cooldown_left := 0.0

func _ready() -> void:
	actor = get_parent() as CharacterBody3D

func _physics_process(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left <= 0.0 and Input.is_action_just_pressed("attack"):
		_attack()

func _attack() -> void:
	cooldown_left = attack_cooldown
	var player_data: Dictionary = SaveManager.state.get("player", {})
	var damage := int(player_data.get("weapon_damage", 28))
	var yaw := actor.get_node("VisualRoot").rotation.y
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var best_target: Node3D
	var best_distance := attack_range
	for candidate in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or not candidate.has_method("take_damage"):
			continue
		var offset := candidate.global_position - actor.global_position
		var distance := Vector2(offset.x, offset.z).length()
		if distance < best_distance and (distance < 0.75 or facing.dot(Vector3(offset.x, 0, offset.z).normalized()) > 0.15):
			best_distance = distance
			best_target = candidate
	if is_instance_valid(best_target):
		best_target.call("take_damage", damage)

