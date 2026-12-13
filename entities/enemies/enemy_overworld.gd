extends CharacterBody2D
class_name OverworldEnemy

@export var enemy_id: String = "enemy_01"
@export var enemy_data: EnemyData
@export var speed: float = 50.0
@export var is_ghost: bool = false

@export_group("Ataque de Pescoço (Rokurokubi)")
@export var neck_attack_range: float = 48.0
@export var neck_reach_distance: float = 48.0
@export var neck_width_bonus: float = 16.0
@export var neck_sprite_shift: Vector2 = Vector2(8.0, 14.0)
@export var neck_cooldown: float = 0.8

@onready var interaction_area: Area2D = $InteractionArea
@onready var interaction_shape: CollisionShape2D = $InteractionArea/CollisionShape2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var detection_area: Area2D
var target_player: CharacterBody2D = null

var _has_neck_attack: bool = false
var _is_stretching_neck: bool = false
var _neck_cooldown_timer: float = 0.0
var _neck_dir: Vector2 = Vector2.DOWN

var _base_hitbox_size: Vector2 = Vector2.ZERO
var _base_hitbox_pos: Vector2 = Vector2.ZERO
var _base_sprite_offset: Vector2 = Vector2.ZERO

func _ready() -> void:
	if GameManager.is_enemy_defeated(enemy_id):
		queue_free()
		return
	if enemy_data and enemy_data.sprite_frames:
		animated_sprite.sprite_frames = enemy_data.sprite_frames
		_has_neck_attack = enemy_data.sprite_frames.has_animation("cabeca_baixo")
		_play_default_idle_animation()
	_base_sprite_offset = animated_sprite.offset
	_setup_hitbox_duplicate()
	_setup_ghost_collision()
	interaction_area.body_entered.connect(_on_body_entered)
	animated_sprite.frame_changed.connect(_on_sprite_frame_changed)
	animated_sprite.animation_finished.connect(_on_sprite_animation_finished)
	_setup_detection_area()

func _setup_hitbox_duplicate() -> void:
	if interaction_shape and interaction_shape.shape:
		interaction_shape.shape = interaction_shape.shape.duplicate()
		_base_hitbox_pos = interaction_shape.position
		if interaction_shape.shape is RectangleShape2D:
			_base_hitbox_size = (interaction_shape.shape as RectangleShape2D).size

func _physics_process(delta: float) -> void:
	if _neck_cooldown_timer > 0.0:
		_neck_cooldown_timer -= delta
	if _is_stretching_neck:
		velocity = Vector2.ZERO
		return
	if is_instance_valid(target_player):
		var to_player := target_player.global_position - global_position
		var dist := to_player.length()
		if _has_neck_attack and dist <= neck_attack_range and _neck_cooldown_timer <= 0.0:
			velocity = Vector2.ZERO
			_start_neck_attack(to_player.normalized())
			return
		var direction := to_player.normalized()
		velocity = direction * speed
		_update_walk_animation(direction)
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		_play_default_idle_animation()

func _start_neck_attack(direction: Vector2) -> void:
	_is_stretching_neck = true
	animated_sprite.rotation = 0.0
	animated_sprite.flip_h = false
	if abs(direction.x) > abs(direction.y):
		_neck_dir = Vector2.RIGHT if direction.x >= 0 else Vector2.LEFT
		animated_sprite.flip_h = _neck_dir == Vector2.LEFT
		animated_sprite.play("cabeca_lado")
	else:
		if direction.y >= 0:
			_neck_dir = Vector2.DOWN
			animated_sprite.play("cabeca_baixo")
		else:
			_neck_dir = Vector2.UP
			animated_sprite.play("cabeca_cima")
	_update_neck_hitbox(0.0)

func _on_sprite_frame_changed() -> void:
	if not _is_stretching_neck or not animated_sprite.sprite_frames:
		return
	var anim := animated_sprite.animation
	var total_frames := animated_sprite.sprite_frames.get_frame_count(anim)
	if total_frames <= 1:
		return
	var ratio := float(animated_sprite.frame) / float(total_frames - 1)
	_update_neck_hitbox(ratio)

func _on_sprite_animation_finished() -> void:
	if _is_stretching_neck:
		_is_stretching_neck = false
		_neck_cooldown_timer = neck_cooldown
		_reset_hitbox()
		_play_default_idle_animation()

func _update_neck_hitbox(stretch_ratio: float) -> void:
	var shift_x := neck_sprite_shift.x * stretch_ratio if _neck_dir.x != 0 else 0.0
	var shift_y := _neck_dir.y * (neck_sprite_shift.y * stretch_ratio)
	animated_sprite.offset = _base_sprite_offset + Vector2(shift_x, shift_y)
	if not (interaction_shape and interaction_shape.shape is RectangleShape2D):
		return
	var rect := interaction_shape.shape as RectangleShape2D
	var extra_length := neck_reach_distance * stretch_ratio
	var extra_width := neck_width_bonus * stretch_ratio
	if _neck_dir.x != 0:
		rect.size = Vector2(_base_hitbox_size.x + extra_length, _base_hitbox_size.y + extra_width)
		interaction_shape.position = _base_hitbox_pos + Vector2(_neck_dir.x * (extra_length * 0.5), 0)
	else:
		rect.size = Vector2(_base_hitbox_size.x + extra_width, _base_hitbox_size.y + extra_length)
		interaction_shape.position = _base_hitbox_pos + Vector2(0, _neck_dir.y * (extra_length * 0.5))

func _reset_hitbox() -> void:
	animated_sprite.offset = _base_sprite_offset
	if not (interaction_shape and interaction_shape.shape is RectangleShape2D):
		return
	var rect := interaction_shape.shape as RectangleShape2D
	rect.size = _base_hitbox_size
	interaction_shape.position = _base_hitbox_pos

func _update_walk_animation(direction: Vector2) -> void:
	if not animated_sprite or not animated_sprite.sprite_frames:
		return
	var frames = animated_sprite.sprite_frames
	if frames.has_animation("andando"):
		animated_sprite.play("andando")
		animated_sprite.rotation = direction.angle() - (PI / 2)
		return
	animated_sprite.rotation = 0.0
	animated_sprite.flip_h = false
	if abs(direction.x) > abs(direction.y):
		if frames.has_animation("andando_lado"):
			animated_sprite.play("andando_lado")
			animated_sprite.flip_h = direction.x < 0
	else:
		if direction.y > 0 and frames.has_animation("andando_baixo"):
			animated_sprite.play("andando_baixo")
		elif direction.y < 0 and frames.has_animation("andando_cima"):
			animated_sprite.play("andando_cima")

func _play_default_idle_animation() -> void:
	if not animated_sprite or not animated_sprite.sprite_frames:
		return
	animated_sprite.rotation = 0.0
	var frames = animated_sprite.sprite_frames
	if frames.has_animation("idle"):
		animated_sprite.play("idle")
	elif frames.has_animation("andando_baixo"):
		animated_sprite.play("andando_baixo")
		animated_sprite.stop()
	elif frames.has_animation("em_batalha"):
		animated_sprite.play("em_batalha")

func _setup_ghost_collision() -> void:
	if is_ghost or (enemy_data and "yuurei" in enemy_data.enemy_name.to_lower()):
		set_collision_mask_value(1, false)

func _setup_detection_area() -> void:
	detection_area = get_node_or_null("DetectionArea")
	if not detection_area:
		detection_area = Area2D.new()
		var shape = CollisionShape2D.new()
		var circle = CircleShape2D.new()
		circle.radius = 125.0
		shape.shape = circle
		detection_area.add_child(shape)
		add_child(detection_area)
	detection_area.body_entered.connect(_on_detection_entered)
	detection_area.body_exited.connect(_on_detection_exited)

func _on_detection_entered(body: Node2D) -> void:
	if body is Seiji:
		target_player = body

func _on_detection_exited(body: Node2D) -> void:
	if body == target_player:
		target_player = null

func _on_body_entered(body: Node2D) -> void:
	if body is Seiji:
		if enemy_data == null or GameManager.is_transitioning:
			return
		GameManager.is_transitioning = true
		target_player = null
		velocity = Vector2.ZERO
		interaction_area.set_deferred("monitoring", false)
		GameManager.player_map_position = body.global_position
		GameManager.returning_from_battle = true
		GameManager.defeated_enemy_id = enemy_id
		GameManager.current_map_scene_path = get_tree().current_scene.scene_file_path
		GameManager.current_enemy_party_data = EncounterManager.generate_encounter(
			enemy_data,
			GameManager.current_level
		)
		if body.has_method("set_in_battle"):
			body.set_in_battle(true)
		SceneTransition.fade_to_battle("res://battle/battle_scene.tscn")
