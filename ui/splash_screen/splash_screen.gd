extends Control
class_name SplashScreen

@export_file("*.tscn") var next_scene_path: String = "res://ui/main_menu/main_menu.tscn"
@export var fade_in_duration: float = 0.8
@export var hold_duration: float = 1.8
@export var fade_out_duration: float = 0.8
@export var allow_skip: bool = true

@onready var logo: TextureRect = $CenterContainer/Logo

var _tween: Tween
var _transitioning: bool = false

func _ready() -> void:
	logo.modulate.a = 0.0
	_play_splash_sequence()

func _play_splash_sequence() -> void:
	_tween = create_tween()
	_tween.tween_property(logo, "modulate:a", 1.0, fade_in_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(hold_duration)
	_tween.tween_property(logo, "modulate:a", 0.0, fade_out_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_go_to_main_menu)

func _unhandled_input(event: InputEvent) -> void:
	if not allow_skip or _transitioning:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		_skip_splash()

func _skip_splash() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_transitioning = true
	var skip_tween := create_tween()
	skip_tween.tween_property(logo, "modulate:a", 0.0, 0.25)
	skip_tween.tween_callback(_go_to_main_menu)

func _go_to_main_menu() -> void:
	_transitioning = true
	get_tree().change_scene_to_file(next_scene_path)
