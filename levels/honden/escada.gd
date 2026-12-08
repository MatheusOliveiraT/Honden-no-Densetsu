extends Area2D
class_name Escada

@export var andar_superior: TileMapLayer
@export var sobe_para_cima: bool = true
@export var camadas_terreo: Array[TileMapLayer] = []
@export var nos_segundo_andar: Array[Node2D] = []

@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _colisao_corrimao_esq: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var _colisao_corrimao_dir: CollisionShape2D = $StaticBody2D/StaticBody2D/CollisionShape2D
@onready var _colisao_topo: CollisionShape2D = $StaticBody2D/topo
@export var velocidade_fade: float = 5

var _jogador: Node2D = null
var _no_segundo_andar: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	call_deferred("_definir_andar", false)

func _physics_process(_delta: float) -> void:
	if _jogador:
		var t := _progresso(_jogador)
		var alpha := clampf(t * velocidade_fade, 0.0, 1.0)
		andar_superior.visible = alpha > 0.0
		andar_superior.modulate.a = alpha
		for no in nos_segundo_andar:
					if no != null:
						no.visible = alpha > 0.0
						no.modulate.a = alpha
						
func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("Players"):
		return

	var retangulo := _shape.shape as RectangleShape2D
	var meia_largura: float = retangulo.size.x * 0.5 * absf(_shape.global_scale.x)
	var dist_x: float = absf(body.global_position.x - _shape.global_position.x)

	
	if dist_x > meia_largura * 0.85:
		return
	var t := _progresso(body)

	if _no_segundo_andar and t < 0.65:
		return
	if not _no_segundo_andar and t > 0.35:
		return

	_jogador = body
	_set_corrimao_ativo(true)
	if _colisao_topo:
		_colisao_topo.set_deferred("disabled", true)

func _on_body_exited(body: Node2D) -> void:
	if body != _jogador:
		return

	var subiu := _progresso(body) >= 0.5
	_definir_andar(subiu)
	_jogador = null

func _progresso(alvo: Node2D) -> float:
	var retangulo := _shape.shape as RectangleShape2D
	var meia_altura: float = retangulo.size.y * 0.5 * absf(_shape.global_scale.y)
	var y_topo: float = _shape.global_position.y - meia_altura
	var y_base: float = _shape.global_position.y + meia_altura
	var t: float = inverse_lerp(y_base, y_topo, alvo.global_position.y)
	if not sobe_para_cima:
		t = 1.0 - t
	return clampf(t, 0.0, 1.0)

func _definir_andar(segundo_andar: bool) -> void:
	_no_segundo_andar = segundo_andar

	if andar_superior == null:
		return

	andar_superior.visible = segundo_andar
	andar_superior.modulate.a = 1.0 if segundo_andar else 0.0
	andar_superior.collision_enabled = segundo_andar

	for filho in andar_superior.get_children():
		if filho is TileMapLayer:
			filho.collision_enabled = segundo_andar

	for no in nos_segundo_andar:
			if no != null:
				no.visible = segundo_andar
				no.modulate.a = 1.0 if segundo_andar else 0.0
				no.process_mode = Node.PROCESS_MODE_INHERIT if segundo_andar else Node.PROCESS_MODE_DISABLED

	_set_corrimao_ativo(not segundo_andar)
	if _colisao_topo:
		_colisao_topo.set_deferred("disabled", segundo_andar) 
		
	for camada in camadas_terreo:
		if camada != null:
			camada.collision_enabled = not segundo_andar

func _set_corrimao_ativo(ativo: bool) -> void:
	if _colisao_corrimao_esq:
		_colisao_corrimao_esq.set_deferred("disabled", not ativo)
	if _colisao_corrimao_dir:
		_colisao_corrimao_dir.set_deferred("disabled", not ativo)
