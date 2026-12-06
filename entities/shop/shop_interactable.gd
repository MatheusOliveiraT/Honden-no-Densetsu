extends Area2D
class_name ShopInteractable

enum ShopType { COINS_SHOP, SOULS_SANCTUARY }

@export var shop_type: ShopType = ShopType.COINS_SHOP
@export var shop_title: String = "Hifumi - Mercadora"

@export var items_for_sale: Array[ItemData] = []
@export var equipments_for_sale: Array[EquipmentData] = []
@export var spells_for_sale: Array[SpellData] = []

@export_group("Diálogos da Fase")

@export_multiline var greeting_text: String = "Boas vindas, jovem mestre."

@export var dialogue_questions: Array[String] = []
@export_multiline var dialogue_answers: Array[String] = []

const SHOP_UI_SCENE: PackedScene = preload("res://ui/shop/ShopUI.tscn")

var _is_open: bool = false

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _is_open or get_tree().paused:
		return
		
	if body.is_in_group("Players") or body.name == "Seiji":
		_open_shop()

#func _on_body_exited(body: Node2D) -> void:
	#if body.is_in_group("Players") or body.name == "Seiji":
		#_player_in_range = false
#
#func _unhandled_input(event: InputEvent) -> void:
	#if _player_in_range and not get_tree().paused and event.is_action_pressed("interagir"):
		#get_viewport().set_input_as_handled()
		#_open_shop()

func _open_shop() -> void:
	_is_open = true
	
	var shop_ui := SHOP_UI_SCENE.instantiate() as ShopUI
	get_tree().root.add_child(shop_ui)
	
	shop_ui.tree_exited.connect(_on_shop_closed)
	
	if shop_ui.has_method("setup_dialogues"):
		shop_ui.setup_dialogues(greeting_text, dialogue_questions, dialogue_answers)
	
	if shop_type == ShopType.COINS_SHOP:
		shop_ui.open_coins_shop(shop_title, items_for_sale, equipments_for_sale)
	else:
		shop_ui.open_souls_shop(shop_title, spells_for_sale)

func _on_shop_closed() -> void:
	await get_tree().create_timer(0.3).timeout
	_is_open = false
