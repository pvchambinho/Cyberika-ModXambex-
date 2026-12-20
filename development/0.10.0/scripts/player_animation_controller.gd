extends Node
## Seleciona clips do GLB conforme movimento e ações do protagonista.
## Se o modelo ainda não estiver importado, permanece inativo sem quebrar o controle.

@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var attack_animation: StringName = &"attack"
@export var movement_threshold: float = 0.18

var actor: CharacterBody3D
var animator: AnimationPlayer
var attack_locked := false
var current_clip: StringName = &""

func _ready() -> void:
	actor = get_parent() as CharacterBody3D
	var players := actor.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer
		animator.animation_finished.connect(_on_animation_finished)
		_set_loop(idle_animation)
		_set_loop(walk_animation)
		_play(idle_animation)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(animator) or not is_instance_valid(actor):
		return
	if Input.is_action_just_pressed("attack") and animator.has_animation(attack_animation):
		attack_locked = true
		_play(attack_animation)
		return
	if attack_locked:
		return
	var moving := Vector2(actor.velocity.x, actor.velocity.z).length() > movement_threshold
	_play(walk_animation if moving else idle_animation)

func _set_loop(clip: StringName) -> void:
	if animator.has_animation(clip):
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

func _play(clip: StringName) -> void:
	if not animator.has_animation(clip) or current_clip == clip:
		return
	current_clip = clip
	animator.play(clip, 0.16)

func _on_animation_finished(clip: StringName) -> void:
	if clip == attack_animation:
		attack_locked = false
		current_clip = &""
