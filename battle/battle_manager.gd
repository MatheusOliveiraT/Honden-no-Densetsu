extends Node
class_name BattleManager

const SLOTS_PANEL_SCENE: PackedScene = preload("res://ui/components/slots_panel/slots_panel.tscn") # Ajuste para o caminho exato do seu SlotsPanel.tscn
const MAIN_MENU_PATH: String = "res://ui/main_menu/main_menu.tscn"

enum BattleState { START, TURN_CHECK, PLAYER_TURN, ENEMY_TURN, WIN, LOSE, FLEE }
var current_state: BattleState = BattleState.START

var turn_queue: Array[Node] = []
var pending_player_action: Dictionary = {}
var current_character: Node = null

@export var player_scene: PackedScene

@onready var player_spawn: Marker2D = $"../SpawnPositions/PlayerSpawn"
@export var enemy_spawns: Array[Marker2D] = []

@onready var log_scroll: ScrollContainer = $"../CanvasLayer/Control/HBoxContainer/LogContainer/MarginContainer/VBoxContainer/ScrollContainer"
@onready var log_label: RichTextLabel = $"../CanvasLayer/Control/HBoxContainer/LogContainer/MarginContainer/VBoxContainer/ScrollContainer/RichTextLabel"
@onready var status_header: BattleStatusHeader = $"../CanvasLayer/Control/HBoxContainer/LogContainer/MarginContainer/VBoxContainer/Status"
@onready var action_panel: PanelContainer = $"../CanvasLayer/Control/HBoxContainer/PanelContainer"
@onready var main_action_container: VBoxContainer = $"../CanvasLayer/Control/HBoxContainer/PanelContainer/MarginContainer/VBoxContainer"
@onready var sub_menu_panel: PanelContainer = $"../CanvasLayer/Control/PanelContainer"
@onready var sub_menu_container: VBoxContainer = $"../CanvasLayer/Control/PanelContainer/MarginContainer/VBoxContainer"

var player_party: Array[Node] = []
var enemy_party: Array[Node] = []

const BATTLE_BACKGROUNDS := {
	"res://levels/floresta/floresta.tscn": "res://battle/backgrounds/floresta.png",
	"res://levels/escadas/escadas.tscn": "res://battle/backgrounds/escadas.png",
	"res://levels/sandou/sandou.tscn": "res://battle/backgrounds/sandou.png",
	"res://levels/tamagaki/tamagaki.tscn": "res://battle/backgrounds/tamagaki.png",
	"res://levels/honden/Honden.tscn": "res://battle/backgrounds/honden.png",
}

@onready var background: Sprite2D = $"../Background"

const ENDING_CUTSCENE_PATH: String = "res://cutscenes/ending_cutscene/ending_cutscene.tscn"
const ENDING_ENEMY_ID: String = "tengu"

func _ready() -> void:
	var intro = preload("res://audio/bgm/battle_intro.ogg")
	var loop = preload("res://audio/bgm/battle_loop.ogg")
	AudioManager.play_bgm_with_intro(intro, loop)
	_apply_background()
	_hide_all_ui()
	var success = await _spawn_combatants()
	if success:
		start_battle()

func _spawn_combatants() -> bool:
	if enemy_spawns.is_empty():
		var spawns_container = get_node_or_null("../SpawnPositions")
		if spawns_container:
			for spawn_node in spawns_container.get_children():
				if spawn_node is Marker2D and "EnemySpawn" in spawn_node.name:
					enemy_spawns.append(spawn_node)
		enemy_spawns.sort_custom(func(a, b): return a.name < b.name)
	var party_data = GameManager.current_enemy_party_data
	if party_data.is_empty() and GameManager.current_enemy_data:
		party_data.append(GameManager.current_enemy_data)
	if party_data.is_empty():
		push_warning("BattleManager iniciou sem dados de inimigos válidos. Cancelando batalha...")
		SceneTransition.fade_to_battle(GameManager.current_map_scene_path)
		return false
	if GameManager.defeated_enemy_id == ENDING_ENEMY_ID:
		var tengu_only := party_data.filter(func(d: EnemyData) -> bool: return d != null and d.is_boss)
		if not tengu_only.is_empty():
			party_data = [tengu_only[0]]
	else:
		var bosses := party_data.filter(func(d: EnemyData) -> bool: return d != null and d.is_boss)
		if not bosses.is_empty():
			party_data = [bosses[0]]
	if player_scene and player_spawn:
		var player_instance = player_scene.instantiate()
		player_party.append(player_instance)
		player_instance.add_to_group("Players")
		get_parent().add_child.call_deferred(player_instance)
	for i in range(party_data.size()):
		var data = party_data[i]
		var enemy_instance = BattleEnemy.new()
		var sprite = AnimatedSprite2D.new()
		sprite.sprite_frames = data.sprite_frames
		sprite.scale = data.battle_sprite_scale
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		enemy_instance.add_child(sprite)
		if data.stats:
			enemy_instance.stats = data.stats.duplicate()
		enemy_instance.set_meta("enemy_data", data)
		if "enemy_data" in enemy_instance:
			enemy_instance.enemy_data = data
		enemy_party.append(enemy_instance)
		enemy_instance.add_to_group("Enemies")
		get_parent().add_child.call_deferred(enemy_instance)
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("em_batalha"):
			sprite.play("em_batalha")
	await get_tree().process_frame
	for player in player_party:
		if is_instance_valid(player) and player_spawn:
			player.global_position = player_spawn.global_position.round()
			player.set_physics_process(false)
			if player.has_method("set_in_battle"):
				player.set_in_battle(true)
	for i in range(enemy_party.size()):
		if is_instance_valid(enemy_party[i]):
			if i < enemy_spawns.size() and enemy_spawns[i] != null:
				enemy_party[i].global_position = enemy_spawns[i].global_position.round()
			elif not enemy_spawns.is_empty() and enemy_spawns[0] != null:
				enemy_party[i].global_position = (enemy_spawns[0].global_position + Vector2(i * 32, 0)).round()
	return true

func _get_enemy_data(enemy: Node) -> EnemyData:
	if not is_instance_valid(enemy):
		return null
	if enemy.has_meta("enemy_data"):
		return enemy.get_meta("enemy_data") as EnemyData
	if "enemy_data" in enemy:
		return enemy.get("enemy_data") as EnemyData
	return null

func log_msg(text: String) -> void:
	if log_label:
		log_label.append_text(text + "\n")
		await get_tree().process_frame
		if log_scroll:
			var v_scroll = log_scroll.get_v_scroll_bar()
			v_scroll.value = v_scroll.max_value

func start_battle() -> void:
	current_state = BattleState.START
	log_msg("[b][color=yellow]=== INÍCIO DA BATALHA ===[/color][/b]")
	for player in player_party:
		if "stats" in player and player.stats: 
			player.stats.initialize()
	if not player_party.is_empty() and "stats" in player_party[0] and player_party[0].stats:
		status_header.bind(player_party[0].stats)
	for enemy in enemy_party:
		if "stats" in enemy and enemy.stats: 
			enemy.stats.initialize()
	_start_round()

func _start_round() -> void:
	_hide_all_ui()
	if await check_battle_end():
		return
	pending_player_action.clear()
	var alive_players := player_party.filter(func(p): return p.stats and p.stats.current_hp > 0)
	if alive_players.is_empty():
		await check_battle_end()
		return
	current_character = alive_players[0]
	current_state = BattleState.PLAYER_TURN
	enable_player_ui()

func _queue_player_action(action: Dictionary) -> void:
	if current_state != BattleState.PLAYER_TURN:
		return
	pending_player_action = action
	_hide_all_ui()
	await _resolve_round()

func _resolve_round() -> void:
	current_state = BattleState.TURN_CHECK
	generate_turn_queue()
	while not turn_queue.is_empty():
		current_character = turn_queue.pop_front()
		if not is_instance_valid(current_character) or current_character.stats.current_hp <= 0:
			continue
		log_msg("\n--- Vez de: " + current_character.stats.character_name + " ---")
		current_character.stats.process_turn_statuses()
		if current_character.stats.current_hp <= 0:
			log_msg(current_character.stats.character_name + " sucumbiu aos efeitos de status.")
			_play_combatant_animation(current_character, "derrotado")
			if await check_battle_end():
				return
			continue
		if not current_character.stats.can_take_action():
			log_msg(current_character.stats.character_name + " está paralisado e perdeu o turno!")
			await get_tree().create_timer(1.0).timeout
			continue
		if current_character in player_party:
			await _execute_queued_player_action()
		else:
			current_state = BattleState.ENEMY_TURN
			await execute_enemy_ai()
		if current_state == BattleState.FLEE or await check_battle_end():
			return
	_start_round()

func generate_turn_queue() -> void:
	turn_queue.clear()
	for player in player_party:
		if player.stats and player.stats.current_hp > 0:
			turn_queue.append(player)
	for enemy in enemy_party:
		if enemy.stats and enemy.stats.current_hp > 0:
			turn_queue.append(enemy)
	
	var is_using_item: bool = pending_player_action.get("type", "") == "item"
	
	turn_queue.sort_custom(func(a: Node, b: Node) -> bool:
		if is_using_item:
			var a_is_player: bool = a in player_party
			var b_is_player: bool = b in player_party
			if a_is_player != b_is_player:
				return a_is_player
		return a.stats.get_current_speed() > b.stats.get_current_speed()
	)
	
func process_next_turn() -> void:
	_hide_all_ui()
	if turn_queue.is_empty():
		generate_turn_queue()
		if turn_queue.is_empty():
			await check_battle_end()
			return
	current_character = turn_queue.pop_front()
	if current_character.stats.current_hp <= 0:
		process_next_turn()
		return
	log_msg("\n--- Vez de: " + current_character.stats.character_name + " ---")
	current_character.stats.process_turn_statuses()
	if current_character.stats.current_hp <= 0:
		log_msg(current_character.stats.character_name + " sucumbiu aos efeitos de status.")
		_play_combatant_animation(current_character, "derrotado")
		await check_battle_end()
		return
	if not current_character.stats.can_take_action():
		log_msg(current_character.stats.character_name + " está paralisado e perdeu o turno!")
		await get_tree().create_timer(1.0).timeout
		process_next_turn()
		return
	if current_character in player_party:
		current_state = BattleState.PLAYER_TURN
		enable_player_ui()
	else:
		current_state = BattleState.ENEMY_TURN
		execute_enemy_ai()

func enable_player_ui() -> void:
	_clear_container(main_action_container)
	_clear_container(sub_menu_container)
	sub_menu_container.hide()
	sub_menu_panel.hide()
	var btn_attack = _create_pixel_button("Atacar")
	btn_attack.pressed.connect(_show_target_selection)
	main_action_container.add_child(btn_attack)
	var btn_magic = _create_pixel_button("Magia")
	btn_magic.pressed.connect(_show_magic_menu)
	main_action_container.add_child(btn_magic)
	var btn_item = _create_pixel_button("Item")
	btn_item.pressed.connect(_show_item_menu)
	main_action_container.add_child(btn_item)
	var btn_flee = _create_pixel_button("Fugir")
	var has_boss := enemy_party.any(func(e):
		var data := _get_enemy_data(e)
		return data != null and data.is_boss and e.stats.current_hp > 0
	)
	btn_flee.disabled = has_boss
	btn_flee.pressed.connect(_player_choose_flee)
	main_action_container.add_child(btn_flee)
	main_action_container.show()
	action_panel.show()
	_focus_element(btn_attack)

func _show_target_selection() -> void:
	_clear_container(sub_menu_container)
	var valid_enemies = enemy_party.filter(func(e): return e.stats.current_hp > 0)
	var first_btn: Button = null
	for enemy in valid_enemies:
		var btn = _create_pixel_button(enemy.stats.character_name + " (" + str(enemy.stats.current_hp) + " HP)")
		btn.pressed.connect(func(): player_choose_attack(enemy))
		sub_menu_container.add_child(btn)
		if first_btn == null: first_btn = btn
	_add_back_button(main_action_container.get_child(0))
	sub_menu_container.show()
	sub_menu_panel.show()
	_focus_element(first_btn)

func _show_magic_menu() -> void:
	_clear_container(sub_menu_container)
	var spells = GameManager.equipped_spells
	var first_btn: Button = null
	if spells.is_empty():
		var btn_empty = _create_pixel_button("Sem magias")
		btn_empty.disabled = true
		sub_menu_container.add_child(btn_empty)
		first_btn = btn_empty
	else:
		for spell in spells:
			var btn = _create_pixel_button(spell.spell_name + " (" + str(spell.mp_cost) + " MP)")
			btn.disabled = current_character.stats.current_mp < spell.mp_cost
			btn.pressed.connect(func(): _on_spell_selected(spell))
			sub_menu_container.add_child(btn)
			if first_btn == null: first_btn = btn
	_add_back_button(main_action_container.get_child(1))
	sub_menu_container.show()
	sub_menu_panel.show()
	_focus_element(first_btn)

func _on_spell_selected(spell: SpellData) -> void:
	if spell.type == SpellData.SpellType.HEAL or spell.type == SpellData.SpellType.BUFF:
		_cast_spell(spell, current_character)
	else:
		_select_spell_target(spell)

func _select_spell_target(spell: SpellData) -> void:
	_clear_container(sub_menu_container)
	var valid_enemies = enemy_party.filter(func(e): return e.stats.current_hp > 0)
	var first_btn: Button = null
	for enemy in valid_enemies:
		var btn = _create_pixel_button(spell.spell_name + " -> " + enemy.stats.character_name)
		btn.pressed.connect(func(): _cast_spell(spell, enemy))
		sub_menu_container.add_child(btn)
		if first_btn == null: first_btn = btn
	_add_back_button(sub_menu_container.get_child(0))
	sub_menu_container.show()
	_focus_element(first_btn)

func _show_item_menu() -> void:
	_clear_container(sub_menu_container)
	var first_btn: Button = null
	if GameManager.inventory.is_empty():
		var btn_empty = _create_pixel_button("Sem itens")
		btn_empty.disabled = true
		sub_menu_container.add_child(btn_empty)
		first_btn = btn_empty
	else:
		for item in GameManager.inventory.keys():
			var count = GameManager.inventory[item]
			var btn = _create_pixel_button(item.item_name + " x" + str(count))
			btn.pressed.connect(func():
				_use_item_in_battle(item)
			)
			sub_menu_container.add_child(btn)
			if first_btn == null: first_btn = btn
	_add_back_button(main_action_container.get_child(2))
	sub_menu_container.show()
	sub_menu_panel.show()
	_focus_element(first_btn)

func player_choose_attack(target: Node) -> void:
	_queue_player_action({ "type": "attack", "target": target })

func _cast_spell(spell: SpellData, target: Node) -> void:
	_queue_player_action({ "type": "spell", "spell": spell, "target": target })

func _use_item_in_battle(item: ItemData) -> void:
	_queue_player_action({ "type": "item", "item": item })

func _player_choose_flee() -> void:
	if current_state != BattleState.PLAYER_TURN:
		return
	for enemy in enemy_party:
		var data := _get_enemy_data(enemy)
		if data and data.is_boss and enemy.stats.current_hp > 0:
			log_msg("[color=red]Não é possível fugir de uma batalha contra um chefe![/color]")
			return
	_queue_player_action({ "type": "flee" })

func _execute_queued_player_action() -> void:
	var action_type: String = pending_player_action.get("type", "")
	match action_type:
		"attack":
			var target: Node = pending_player_action.get("target")
			if not is_instance_valid(target) or target.stats.current_hp <= 0:
				var alive_enemies := enemy_party.filter(func(e): return e.stats.current_hp > 0)
				if alive_enemies.is_empty():
					return
				target = alive_enemies[0]
			await execute_attack(current_character, target)
		"spell":
			var spell: SpellData = pending_player_action.get("spell")
			var target: Node = pending_player_action.get("target")
			if spell.audio_file:
				AudioManager.play_sfx(spell.audio_file)
			current_character.stats.current_mp -= spell.mp_cost
			match spell.type:
				SpellData.SpellType.HEAL:
					target.stats.heal(spell.base_value)
					log_msg(current_character.stats.character_name + " usou " + spell.spell_name + " e recuperou " + str(spell.base_value) + " HP!")
				SpellData.SpellType.DAMAGE:
					if not is_instance_valid(target) or target.stats.current_hp <= 0:
						var alive_enemies := enemy_party.filter(func(e): return e.stats.current_hp > 0)
						if alive_enemies.is_empty():
							return
						target = alive_enemies[0]
					log_msg(current_character.stats.character_name + " usou " + spell.spell_name + " em " + target.stats.character_name + "!")
					await _apply_damage_and_animate(target, spell.base_value)
				SpellData.SpellType.BUFF, SpellData.SpellType.DEBUFF:
					log_msg(current_character.stats.character_name + " usou " + spell.spell_name + " em " + target.stats.character_name + "!")
			if spell.applies_status and is_instance_valid(target) and "stats" in target and target.stats:
				target.stats.apply_status(spell.status_type, spell.status_duration, spell.status_potency)
				log_msg("Efeito de status aplicado a " + target.stats.character_name + "!")
		"item":
			var item: ItemData = pending_player_action.get("item")
			if GameManager.remove_item(item, 1):
				var msg = item.use(current_character.stats)
				log_msg(msg)
		"flee":
			log_msg(current_character.stats.character_name + " tenta fugir da batalha...")
			await get_tree().create_timer(0.8).timeout
			if randf() < 0.5:
				current_state = BattleState.FLEE
				log_msg("[color=yellow]Fuga bem-sucedida![/color]")
				for player in player_party:
					if "stats" in player and player.stats:
						GameManager.save_stats_to_game_manager(player.stats)
				GameManager.defeated_enemy_id = ""
				await get_tree().create_timer(1.0).timeout
				SceneTransition.fade_to_battle(GameManager.current_map_scene_path)
			else:
				log_msg("[color=red]Não conseguiu escapar![/color]")
				await get_tree().create_timer(0.8).timeout

func execute_enemy_ai() -> void:
	await get_tree().create_timer(1.0).timeout
	var valid_player_targets = player_party.filter(func(p): return p.stats.current_hp > 0)
	if valid_player_targets.is_empty():
		return
	var player_target = valid_player_targets.pick_random()
	var enemy_data := _get_enemy_data(current_character)
	var spells: Array[SpellData] = []
	if enemy_data and not enemy_data.spells.is_empty():
		spells = enemy_data.spells
	var heal_spells = spells.filter(func(s): return s != null and s.type == SpellData.SpellType.HEAL and current_character.stats.current_mp >= s.mp_cost)
	var other_spells = spells.filter(func(s): return s != null and s.type != SpellData.SpellType.HEAL and current_character.stats.current_mp >= s.mp_cost)
	if not heal_spells.is_empty():
		var injured_allies = enemy_party.filter(
			func(e): return e.stats.current_hp > 0 and (float(e.stats.current_hp) / float(e.stats.max_hp)) < 0.5
		)
		if not injured_allies.is_empty():
			injured_allies.sort_custom(
				func(a, b): return (float(a.stats.current_hp) / a.stats.max_hp) < (float(b.stats.current_hp) / b.stats.max_hp)
			)
			var target_to_heal = injured_allies[0]
			var chosen_heal_spell = heal_spells.pick_random()
			await _enemy_cast_spell(chosen_heal_spell, target_to_heal)
			return
	if not other_spells.is_empty() and randf() < 0.5:
		var chosen_spell = other_spells.pick_random()
		var spell_target: Node = current_character if chosen_spell.type == SpellData.SpellType.BUFF else player_target
		await _enemy_cast_spell(chosen_spell, spell_target)
		return
	await execute_attack(current_character, player_target)

func _enemy_cast_spell(spell: SpellData, target: Node) -> void:
	if spell.audio_file:
		AudioManager.play_sfx(spell.audio_file)
	current_character.stats.current_mp -= spell.mp_cost
	var actual_target: Node = current_character if spell.type == SpellData.SpellType.BUFF else target
	match spell.type:
		SpellData.SpellType.HEAL:
			actual_target.stats.heal(spell.base_value)
			log_msg(current_character.stats.character_name + " usou [color=magenta]" + spell.spell_name + "[/color] em " + actual_target.stats.character_name + "!")
		SpellData.SpellType.DAMAGE:
			log_msg(current_character.stats.character_name + " usou [color=magenta]" + spell.spell_name + "[/color] em " + actual_target.stats.character_name + "!")
			await _apply_damage_and_animate(actual_target, spell.base_value)
		SpellData.SpellType.BUFF:
			log_msg(current_character.stats.character_name + " usou [color=magenta]" + spell.spell_name + "[/color]!")
		SpellData.SpellType.DEBUFF:
			log_msg(current_character.stats.character_name + " usou [color=magenta]" + spell.spell_name + "[/color] em " + actual_target.stats.character_name + "!")
	if spell.applies_status and is_instance_valid(actual_target) and "stats" in actual_target and actual_target.stats:
		actual_target.stats.apply_status(spell.status_type, spell.status_duration, spell.status_potency)
		log_msg("Efeito [color=yellow]" + spell.spell_name + "[/color] afetou " + actual_target.stats.character_name + "!")

func _add_back_button(return_target: Button = null) -> void:
	var btn_back = _create_pixel_button("<- Voltar")
	btn_back.pressed.connect(func(): 
		sub_menu_container.hide()
		sub_menu_panel.hide()
		if is_instance_valid(return_target):
			return_target.grab_focus()
		elif main_action_container.visible and main_action_container.get_child_count() > 0:
			main_action_container.get_child(0).grab_focus()
	)
	sub_menu_container.add_child(btn_back)

func _create_pixel_button(btn_text: String) -> Button:
	var btn = Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(0, 16)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 16)
	_style_menu_button(btn, btn_text)
	return btn

func _style_menu_button(btn: Button, base_text: String) -> void:
	var vazio := StyleBoxEmpty.new()
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(estado, vazio)
	btn.add_theme_color_override("font_disabled_color", Color(0.12, 0.12, 0.16))
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_ALL
	var cores := ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			btn.grab_focus()
	)
	btn.focus_entered.connect(func():
		btn.text = "> " + base_text
		for cor in cores:
			btn.add_theme_color_override(cor, Color.YELLOW)
	)
	btn.focus_exited.connect(func():
		btn.text = base_text
		for cor in cores:
			btn.remove_theme_color_override(cor)
	)

func _focus_element(btn: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(btn) and not btn.disabled:
		btn.grab_focus()

func execute_attack(attacker: Node, defender: Node) -> void:
	var atk_value = attacker.stats.get_current_attack()
	var def_value = defender.stats.get_current_defense()
	var damage = max(1, atk_value - def_value)
	log_msg(attacker.stats.character_name + " ataca " + defender.stats.character_name + " causando [color=red]" + str(damage) + " de dano![/color]")
	await _apply_damage_and_animate(defender, damage)
	log_msg(defender.stats.character_name + " ficou com " + str(defender.stats.current_hp) + " de HP.")

func _apply_damage_and_animate(target: Node, damage: int) -> void:
	target.stats.current_hp = max(0, target.stats.current_hp - damage)
	_play_combatant_animation(target, "levou_dano")
	AudioManager.play_sfx(preload("res://audio/sfx/damage.wav"))
	await get_tree().create_timer(0.6).timeout
	if target.stats.current_hp <= 0:
		_play_combatant_animation(target, "levou_dano")
	else:
		_play_combatant_animation(target, "em_batalha")

func _play_combatant_animation(combatant: Node, anim_name: String) -> void:
	if not is_instance_valid(combatant): return
	var sprite: AnimatedSprite2D = combatant.get_node_or_null("AnimatedSprite2D")
	if not sprite:
		for child in combatant.get_children():
			if child is AnimatedSprite2D:
				sprite = child
				break
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)

func end_character_turn() -> void:
	_hide_all_ui()
	if await check_battle_end():
		return
	current_state = BattleState.TURN_CHECK
	process_next_turn()

func check_battle_end() -> bool:
	if player_party.is_empty() or enemy_party.is_empty():
		return false
	var players_alive = player_party.any(func(p): return "stats" in p and p.stats and p.stats.current_hp > 0)
	var enemies_alive = enemy_party.any(func(e): return "stats" in e and e.stats and e.stats.current_hp > 0)
	if not enemies_alive or not players_alive:
		for player in player_party:
			if "stats" in player and player.stats:
				GameManager.save_stats_to_game_manager(player.stats)
		if not enemies_alive:
			current_state = BattleState.WIN
			_hide_all_ui()
			log_msg("\n[b][color=green]=== VITÓRIA! ===[/color][/b]")
			var total_earned_souls: int = 0
			var total_earned_coins: int = 0
			for i in range(enemy_party.size()):
				var enemy = enemy_party[i]
				var data: EnemyData = enemy.get("enemy_data")
				if not data and i < GameManager.current_enemy_party_data.size():
					data = GameManager.current_enemy_party_data[i]
				if not data:
					data = GameManager.current_enemy_data
				if data:
					total_earned_souls += data.souls_reward
					total_earned_coins += data.coins_reward
			if total_earned_souls > 0 or total_earned_coins > 0:
				GameManager.add_souls(total_earned_souls)
				GameManager.add_coins(total_earned_coins)
				AudioManager.play_sfx(preload("res://audio/sfx/win.ogg"))
				log_msg("[color=cyan]+ " + str(total_earned_souls) + " Almas e + " + str(total_earned_coins) + " Moedas![/color]")
			else:
				log_msg("[color=yellow]Nenhuma recompensa obtida.[/color]")
			if GameManager.defeated_enemy_id != "":
				GameManager.register_defeated_enemy(GameManager.defeated_enemy_id)
				var defeated_id: String = GameManager.defeated_enemy_id
				await get_tree().create_timer(1.5).timeout
				if defeated_id == ENDING_ENEMY_ID:
					SceneTransition.fade_to_battle(ENDING_CUTSCENE_PATH)
				else:
					SceneTransition.fade_to_battle(GameManager.current_map_scene_path)
		else:
			current_state = BattleState.LOSE
			_hide_all_ui()
			AudioManager.play_sfx(preload("res://audio/sfx/lose.wav"))
			log_msg("\n[b][color=red]=== DERROTA! ===[/color][/b]")
			AudioManager.stop_bgm(1.0)
			await get_tree().create_timer(1.2).timeout
			_show_game_over_options()
			return true
		AudioManager.stop_bgm(1.0)	
		return true
	return false

func _show_game_over_options() -> void:
	_clear_container(main_action_container)
	_clear_container(sub_menu_container)
	sub_menu_container.hide()
	sub_menu_panel.hide()
	var btn_retry := _create_pixel_button("Recomeçar Fase")
	btn_retry.pressed.connect(func():
		_hide_all_ui()
		GameManager.restore_level_checkpoint()
	)
	main_action_container.add_child(btn_retry)
	var btn_load := _create_pixel_button("Carregar Jogo")
	btn_load.pressed.connect(_open_load_slots_on_defeat)
	main_action_container.add_child(btn_load)
	var btn_menu := _create_pixel_button("Menu Principal")
	btn_menu.pressed.connect(func():
		_hide_all_ui()
		GameManager.disable_all_overworld_enemies()
		SceneTransition.fade_to_battle(MAIN_MENU_PATH)
	)
	main_action_container.add_child(btn_menu)
	main_action_container.show()
	action_panel.show()
	_focus_element(btn_retry)

func _open_load_slots_on_defeat() -> void:
	var slots_panel := SLOTS_PANEL_SCENE.instantiate() as SlotsPanel
	slots_panel.require_confirmation = false
	get_tree().root.add_child(slots_panel)
	slots_panel.slot_selected.connect(func(slot_index: int, _mode: SlotsPanel.SlotMode):
		slots_panel.queue_free()
		GameManager.disable_all_overworld_enemies()
		GameManager.load_game(slot_index)
	)
	slots_panel.closed.connect(func():
		slots_panel.queue_free()
		if main_action_container.get_child_count() > 1:
			_focus_element(main_action_container.get_child(1))
	)
	slots_panel.open(SlotsPanel.SlotMode.LOAD)

func _clear_container(container: Container) -> void:
	for child in container.get_children():
		child.queue_free()

func _hide_all_ui() -> void:
	if main_action_container: main_action_container.hide()
	if sub_menu_container: sub_menu_container.hide()
	if action_panel: action_panel.hide()
	if sub_menu_panel: sub_menu_panel.hide()
	
func _apply_background() -> void:
	var path: String = BATTLE_BACKGROUNDS.get(GameManager.current_map_scene_path, "")
	if path == "" or not ResourceLoader.exists(path):
		return 
	var tex := load(path) as Texture2D
	if tex == null:
		return
	background.texture = tex
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.centered = false
	background.position = Vector2.ZERO
	var view := get_viewport().get_visible_rect().size
	var s := maxf(view.x / tex.get_width(), view.y / tex.get_height())
	background.scale = Vector2(s, s)
