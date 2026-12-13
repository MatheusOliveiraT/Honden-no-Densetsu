extends StaticBody2D
class_name Chest

@export var chest_id: String = "chest_fase1_01"

@export_group("Recompensas do Baú")
@export var coins_amount: int = 0
@export var souls_amount: int = 0

@export var items: Array[ItemData] = []
@export var item_quantities: Array[int] = []

@export var equipments: Array[EquipmentData] = []
@export var spells: Array[SpellData] = []

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_opened: bool = false

func _ready() -> void:
	if GameManager.defeated_enemies.has(chest_id):
		is_opened = true
		_play_open_animation_instant()

func interact(_player: Seiji) -> void:
	if is_opened:
		return
	is_opened = true
	GameManager.register_defeated_enemy(chest_id)
	_grant_reward()
	AudioManager.play_sfx(preload("res://audio/sfx/chest.mp3"))
	if animated_sprite and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("abrir"):
		animated_sprite.play("abrir")

func _grant_reward() -> void:
	var reward_lines: Array[String] = []
	if coins_amount > 0:
		GameManager.add_coins(coins_amount)
		reward_lines.append("[color=yellow]+ %d Moedas[/color]" % coins_amount)
	if souls_amount > 0:
		GameManager.add_souls(souls_amount)
		reward_lines.append("[color=cyan]+ %d Almas[/color]" % souls_amount)

	for i in range(items.size()):
		var item := items[i]
		if item == null:
			continue
		var qty: int = item_quantities[i] if i < item_quantities.size() and item_quantities[i] > 0 else 1
		GameManager.add_item(item, qty, false)
		reward_lines.append("%dx %s" % [qty, item.item_name])
	for equip in equipments:
		if equip == null:
			continue
		var instance := equip.duplicate() as EquipmentData
		instance.source_path = equip.resource_path
		GameManager.add_equipment(instance, false)
		reward_lines.append("[color=orange]%s[/color]" % equip.get_display_name())
	for spell in spells:
		if spell == null:
			continue
		GameManager.unlock_spell(spell, false)
		reward_lines.append("[color=magenta]Magia: %s[/color]" % spell.spell_name)
	if reward_lines.is_empty():
		GameManager.show_message_box("O baú estava vazio...")
	else:
		var msg := "Você abriu o baú e encontrou:\n" + "\n".join(reward_lines)
		GameManager.show_message_box(msg)
		
func _play_open_animation_instant() -> void:
	if not animated_sprite or not animated_sprite.sprite_frames:
		return
	if animated_sprite.sprite_frames.has_animation("aberto"):
		animated_sprite.play("aberto")
	elif animated_sprite.sprite_frames.has_animation("abrir"):
		animated_sprite.play("abrir")
		animated_sprite.frame = animated_sprite.sprite_frames.get_frame_count("abrir") - 1
