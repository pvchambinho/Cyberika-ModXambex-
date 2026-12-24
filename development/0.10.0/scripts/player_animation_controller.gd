extends Node
## Seleciona clips do GLB conforme movimento e ações do protagonista.
## Se o modelo ainda não estiver importado, permanece inativo sem quebrar o controle.

@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var attack_animation: StringName = &"attack"
@export var run_animation: StringName = &"run"
@export var hit_animation: StringName = &"hit"
@export var death_animation: StringName = &"death"
@export var movement_threshold: float = 0.18

var actor: CharacterBody3D
var animator: AnimationPlayer
var attack_locked := false
var reaction_locked := false
var death_locked := false
var current_clip: StringName = &""

func _ready() -> void:
	actor = get_parent() as CharacterBody3D
	var players := actor.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
		animator.animation_finished.connect(_on_animation_finished)
		_set_loop(idle_animation)
		_set_loop(walk_animation)
		_set_loop(run_animation)
		_set_one_shot(attack_animation)
		_set_one_shot(hit_animation)
		_set_one_shot(death_animation)
		_play(idle_animation)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(animator) or not is_instance_valid(actor):
		return
	if Input.is_action_just_pressed("attack"):
		play_attack()
		return
	if attack_locked or reaction_locked or death_locked:
		return
	var speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	if speed <= movement_threshold:
		_play(idle_animation)
	elif speed > float(actor.get("walk_speed")) * 1.05 and animator.has_animation(run_animation):
		_play(run_animation)
	else:
		_play(walk_animation)

func _set_loop(clip: StringName) -> void:
	if animator.has_animation(clip):
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

func _set_one_shot(clip: StringName) -> void:
	if animator.has_animation(clip):
		animator.get_animation(clip).loop_mode = Animation.LOOP_NONE

func _play(clip: StringName) -> void:
	if not animator.has_animation(clip) or current_clip == clip:
		return
	current_clip = clip
	animator.play(clip, 0.16)

func play_attack() -> void:
	if not is_instance_valid(animator) or death_locked or reaction_locked or not animator.has_animation(attack_animation):
		return
	attack_locked = true
	current_clip = &""
	_play(attack_animation)

func play_hit() -> void:
	if not is_instance_valid(animator) or death_locked or not animator.has_animation(hit_animation):
		return
	attack_locked = false
	reaction_locked = true
	current_clip = &""
	_play(hit_animation)

func play_death() -> void:
	if not is_instance_valid(animator) or not animator.has_animation(death_animation):
		return
	attack_locked = false
	reaction_locked = false
	death_locked = true
	current_clip = &""
	_play(death_animation)

func play_idle() -> void:
	if not is_instance_valid(animator):
		return
	attack_locked = false
	reaction_locked = false
	death_locked = false
	current_clip = &""
	_play(idle_animation)

func _on_animation_finished(clip: StringName) -> void:
	if clip == attack_animation:
		attack_locked = false
		current_clip = &""
	elif clip == hit_animation:
		reaction_locked = false
		current_clip = &""
