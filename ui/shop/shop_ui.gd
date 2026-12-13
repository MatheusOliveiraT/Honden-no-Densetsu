extends CanvasLayer
class_name ShopUI

@export_group("Visual da Loja vs Santuário")
@export var hifumi_sprite_frames: SpriteFrames
@export var luz_sprite_frames: SpriteFrames

@onready var dialogue_label: RichTextLabel = $VBoxContainer/embaixo/esquerda/MarginContainer/RichTextLabel
@onready var items_scroll: ScrollContainer = $VBoxContainer/embaixo/esquerda/MarginContainer/ScrollContainer
@onready var items_list: VBoxContainer = $VBoxContainer/embaixo/esquerda/MarginContainer/ScrollContainer/itens
@onready var btn_comprar: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/comprar
@onready var btn_vender: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/vender
@onready var btn_conversar: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/Conversar
@onready var btn_sair: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/Sair
@onready var scene_area: Control = $VBoxContainer/TextureRect
@onready var background: TextureRect = $VBoxContainer/TextureRect/fundo
@onready var merchant: AnimatedSprite2D = $VBoxContainer/TextureRect/mercante

const COIN_ICON: Texture2D = preload("res://ui/textures/moedas.png")
const SOUL_ICON: Texture2D = preload("res://ui/textures/almas.png") 

enum Mode { COINS, SOULS }
enum State { MAIN_MENU, BUY_LIST, SELL_LIST, TALKING }
var current_mode: Mode = Mode.COINS
var current_state: State = State.MAIN_MENU
var current_tab: int = 0
var shop_title: String = "Hifumi - Mercadora"

var stock_items: Array[ItemData] = []
var stock_equipments: Array[EquipmentData] = []
var stock_spells: Array[SpellData] = []
var stage_greeting: String = ""
var stage_questions: Array[String] = []
var stage_answers: Array[String] = []

var empty_style := StyleBoxEmpty.new()
var original_texts: Dictionary = {}

const MERCHANT_OFFSET: float = 47.5 
const TYPE_SPEED: float = 40.0 # caracteres por segundo na fala
var _talking: bool = false
var _blinking: bool = false
var _type_tween: Tween
var _blink_timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	dialogue_label.bbcode_enabled = true
	_style_button(btn_comprar)
	_style_button(btn_vender)
	_style_button(btn_conversar)
	_style_button(btn_sair)
	items_scroll.follow_focus = true
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	btn_comprar.pressed.connect(_on_comprar_pressed)
	btn_vender.pressed.connect(_on_vender_pressed)
	btn_conversar.pressed.connect(_on_conversar_pressed)
	btn_sair.pressed.connect(_close_shop)
	_setup_merchant()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if current_state != State.MAIN_MENU:
			_return_to_main_menu()
		else:
			_close_shop()

func _set_btn_base_text(btn: Button, text_str: String) -> void:
	original_texts[btn] = text_str
	btn.text = ("> " + text_str) if btn.has_focus() else text_str

func open_coins_shop(title: String, items: Array[ItemData], equips: Array[EquipmentData]) -> void:
	current_mode = Mode.COINS
	shop_title = title
	stock_items = items
	stock_equipments = equips
	background.visible = true
	btn_conversar.visible = true
	btn_conversar.focus_mode = Control.FOCUS_ALL
	if hifumi_sprite_frames:
		merchant.sprite_frames = hifumi_sprite_frames
		_update_merchant_anim(true)
	_set_btn_base_text(btn_comprar, "Comprar")
	_set_btn_base_text(btn_vender, "Vender")
	_return_to_main_menu()

func open_souls_shop(title: String, spells: Array[SpellData]) -> void:
	current_mode = Mode.SOULS
	shop_title = title
	stock_spells = spells
	background.visible = false
	btn_conversar.visible = false
	btn_conversar.focus_mode = Control.FOCUS_NONE
	if luz_sprite_frames:
		merchant.sprite_frames = luz_sprite_frames
		_update_merchant_anim(true)
	_set_btn_base_text(btn_comprar, "Magias")
	_set_btn_base_text(btn_vender, "Melhorar")
	_return_to_main_menu()

func _return_to_main_menu() -> void:
	current_state = State.MAIN_MENU
	items_scroll.visible = false
	dialogue_label.visible = true
	if stage_greeting != "":
		var currency_str := ("Moedas: " + str(GameManager.total_coins)) if current_mode == Mode.COINS else ("Almas: " + str(GameManager.total_souls))
		_say("* %s\n\n[color=yellow]%s[/color]" % [stage_greeting, currency_str])
	else:
		_refresh_currency()
	await get_tree().process_frame
	btn_comprar.grab_focus()

func _switch_tab(tab_idx: int) -> void:
	current_tab = tab_idx
	_populate_list()
	await _focus_first_available_entry()

func _populate_list() -> void:
	for child in items_list.get_children():
		child.queue_free()
	if current_mode == Mode.COINS:
		if current_state == State.BUY_LIST:
			_build_coins_items_list()
			_build_coins_equipments_list()
		elif current_state == State.SELL_LIST:
			_build_coins_sell_list()
	else:
		if current_state == State.BUY_LIST:
			_build_souls_spells_list()
		elif current_state == State.SELL_LIST:
			_build_souls_upgrade_list()
	var back_btn := _create_entry_button("Voltar", "")
	back_btn.pressed.connect(_return_to_main_menu)
	_wire_list_focus()

func _on_comprar_pressed() -> void:
	_stop_speaking()
	current_state = State.BUY_LIST
	dialogue_label.visible = false
	items_scroll.visible = true
	items_scroll.scroll_vertical = 0
	_switch_tab(0)

func _on_vender_pressed() -> void:
	_stop_speaking()
	current_state = State.SELL_LIST
	dialogue_label.visible = false
	items_scroll.visible = true
	items_scroll.scroll_vertical = 0
	_switch_tab(1)

func _on_conversar_pressed() -> void:
	_stop_speaking()
	current_state = State.TALKING
	if stage_questions.is_empty():
		items_scroll.visible = false
		dialogue_label.visible = true
		scroll_container.visible = false
		_say("* Não há muito o que conversar por aqui agora.")
		btn_conversar.grab_focus()
		return
	dialogue_label.visible = false
	items_scroll.visible = true
	items_scroll.scroll_vertical = 0
	for child in items_list.get_children():
		child.queue_free()
	for i in range(stage_questions.size()):
		var question: String = stage_questions[i]
		var answer: String = stage_answers[i] if i < stage_answers.size() else "..."
		var btn := _create_entry_button(question, "")
		btn.pressed.connect(func():
			items_scroll.visible = false
			dialogue_label.visible = true
			scroll_container.visible = false
			_say("* " + answer)
			btn_conversar.grab_focus()
		)
	var back_btn := _create_entry_button("Voltar", "")
	back_btn.pressed.connect(_return_to_main_menu)
	_wire_list_focus()
	await _focus_first_available_entry()
		
func _refresh_currency() -> void:
	if current_state == State.MAIN_MENU:
		var currency_str := ("Moedas: " + str(GameManager.total_coins)) if current_mode == Mode.COINS else ("Almas: " + str(GameManager.total_souls))
		_say("* %s\n* O que deseja fazer?\n\n[color=yellow]%s[/color]" % [shop_title, currency_str])

func _create_entry_button(left_text: String, desc_str: String, right_text: String = "", currency_icon: Texture2D = null) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_ALL
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 24)
	btn.clip_contents = true
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(estado, empty_style)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	btn.add_child(row)
	var lbl_left := Label.new()
	lbl_left.text = left_text
	lbl_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl_left.add_theme_font_size_override("font_size", 16)
	row.add_child(lbl_left)
	var lbl_right: Label = null
	if right_text != "":
		lbl_right = Label.new()
		lbl_right.text = right_text
		lbl_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lbl_right.add_theme_font_size_override("font_size", 16)
		row.add_child(lbl_right)
	if currency_icon != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = currency_icon
		icon_rect.custom_minimum_size = Vector2(14, 14)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon_rect)
	if btn.disabled:
		lbl_left.modulate = Color(0.6, 0.6, 0.6)
		if lbl_right:
			lbl_right.modulate = Color(0.6, 0.6, 0.6)
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			btn.grab_focus()
	)
	btn.focus_entered.connect(func():
		lbl_left.text = "> " + left_text
		lbl_left.add_theme_color_override("font_color", Color.YELLOW)
		if lbl_right:
			lbl_right.add_theme_color_override("font_color", Color.YELLOW)
		if desc_str != "":
			pass
	)
	btn.focus_exited.connect(func():
		lbl_left.text = left_text
		lbl_left.remove_theme_color_override("font_color")
		if lbl_right:
			lbl_right.remove_theme_color_override("font_color")
	)
	
	items_list.add_child(btn)
	return btn

func _build_coins_items_list() -> void:
	for item in stock_items:
		var price: int = item.buy_price if "buy_price" in item else 25
		var owned_qty: int = GameManager.inventory.get(item, 0)
		var left_label := "%s (x%d)" % [item.item_name, owned_qty]
		var desc: String = item.description if "description" in item else ""
		var btn := _create_entry_button(left_label, desc, str(price), COIN_ICON)
		btn.pressed.connect(func():
			if GameManager.spend_coins(price):
				GameManager.add_item(item, 1)
				_populate_list()
			else:
				GameManager.show_message_box("[color=red]Moedas insuficientes![/color]")
		)

func _build_coins_equipments_list() -> void:
	for equip in stock_equipments:
		var price: int = equip.cost_in_coins if "cost_in_coins" in equip else (equip.buy_price if "buy_price" in equip else 100)
		var already_owned := false
		for owned in GameManager.owned_equipments:
			if owned.get_source_path() == equip.resource_path:
				already_owned = true
				break
		var right_text := "[Comprado]" if already_owned else str(price)
		var right_icon := null if already_owned else COIN_ICON
		var desc: String = equip.description if "description" in equip else ""
		var btn := _create_entry_button(equip.get_display_name(), desc, right_text, right_icon)
		btn.disabled = already_owned
		btn.pressed.connect(func():
			if GameManager.spend_coins(price):
				var instance := equip.duplicate() as EquipmentData
				instance.source_path = equip.resource_path
				GameManager.add_equipment(instance)
				_populate_list()
			else:
				GameManager.show_message_box("[color=red]Moedas insuficientes![/color]")
		)

func _build_souls_upgrade_list() -> void:
	for equip in GameManager.owned_equipments:
		var can_up: bool = equip.can_upgrade()
		var cost: int = equip.get_upgrade_cost() if can_up else 0
		var left_label := "%s (LV %d)" % [equip.get_display_name(), equip.level]
		var right_text := str(cost) if can_up else "LV MAX"
		var right_icon := SOUL_ICON if can_up else null
		var desc := "Nível atual: %d" % equip.level
		var btn := _create_entry_button(left_label, desc, right_text, right_icon)
		btn.disabled = not can_up
		btn.pressed.connect(func():
			if GameManager.upgrade_equipment(equip):
				_populate_list()
		)
		
func _build_coins_sell_list() -> void:
	for item in GameManager.inventory.keys():
		var qty: int = GameManager.inventory[item]
		if qty <= 0:
			continue
		var base_price: int = item.buy_price if "buy_price" in item else 20
		var sell_price: int = maxi(1, int(base_price * 0.5))
		var left_label := "%s (x%d)" % [item.item_name, qty]
		var desc: String = item.description if "description" in item else ""
		var btn := _create_entry_button(left_label, desc, "+" + str(sell_price), COIN_ICON)
		btn.pressed.connect(func():
			GameManager.remove_item(item, 1)
			GameManager.add_coins(sell_price)
			_populate_list()
		)

	for equip in GameManager.owned_equipments:
		if GameManager.is_equipment_equipped(equip):
			continue
		var base_price: int = equip.cost_in_coins if "cost_in_coins" in equip else (equip.buy_price if "buy_price" in equip else 50)
		var sell_price: int = maxi(1, int(base_price * 0.5))
		var left_label := "%s (LV %d)" % [equip.get_display_name(), equip.level]
		var desc: String = equip.description if "description" in equip else ""
		var btn := _create_entry_button(left_label, desc, "+" + str(sell_price), COIN_ICON)
		btn.pressed.connect(func():
			GameManager.owned_equipments.erase(equip)
			GameManager.add_coins(sell_price)
			_populate_list()
		)
		
func _build_souls_spells_list() -> void:
	for spell in stock_spells:
		var cost: int = spell.soul_cost if "soul_cost" in spell else 100
		var unlocked: bool = GameManager.unlocked_spells.has(spell)
		var right_text := "[Aprendida]" if unlocked else str(cost)
		var right_icon := null if unlocked else SOUL_ICON
		var desc: String = spell.description if "description" in spell else ""
		var btn := _create_entry_button(spell.spell_name, desc, right_text, right_icon)
		btn.disabled = unlocked
		btn.pressed.connect(func():
			if GameManager.spend_souls(cost):
				GameManager.unlock_spell(spell, true)
				_populate_list()
			else:
				GameManager.show_message_box("[color=red]Almas insuficientes![/color]")
		)

func _style_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 16)
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(estado, empty_style)
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			btn.grab_focus()
	)
	btn.focus_entered.connect(func():
		if not original_texts.has(btn):
			original_texts[btn] = btn.text
		btn.text = "> " + original_texts[btn]
		btn.add_theme_color_override("font_color", Color.YELLOW)
		btn.add_theme_color_override("font_focus_color", Color.YELLOW)
		btn.add_theme_color_override("font_hover_color", Color.YELLOW)
	)
	btn.focus_exited.connect(func():
		if original_texts.has(btn):
			btn.text = original_texts[btn]
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_focus_color")
		btn.remove_theme_color_override("font_hover_color")
	)
	
func _close_shop() -> void:
	get_tree().paused = false
	queue_free()
	
func _setup_merchant() -> void:
	merchant.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scene_area.resized.connect(_position_merchant)
	_position_merchant.call_deferred()
	_update_merchant_anim()
	_blink_timer = Timer.new() 	# piscadas em intervalos aleatórios
	_blink_timer.one_shot = true
	add_child(_blink_timer)
	_blink_timer.timeout.connect(_on_blink_timer)
	_blink_timer.start(randf_range(1.5, 4.0))
 
func _position_merchant() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	merchant.position = Vector2(viewport_size.x * 0.5, viewport_size.y * 0.35)
	
func _say(text: String) -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	dialogue_label.text = text
	dialogue_label.visible_ratio = 0.0
	_set_talking(true)
	var duration: float = maxf(0.3, dialogue_label.get_parsed_text().length() / TYPE_SPEED)
	_type_tween = create_tween()
	_type_tween.tween_property(dialogue_label, "visible_ratio", 1.0, duration)
	_type_tween.finished.connect(_set_talking.bind(false))
 
func _stop_speaking() -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	dialogue_label.visible_ratio = 1.0
	_set_talking(false)
 
func _set_talking(value: bool) -> void:
	_talking = value
	_update_merchant_anim()
 
func _on_blink_timer() -> void:
	if _blinking:
		_blinking = false
		_update_merchant_anim()
		_blink_timer.start(randf_range(2.0, 5.0)) # próxima piscada
	else:
		_blinking = true
		_update_merchant_anim()
		_blink_timer.start(0.14) # duracao
 
func _update_merchant_anim(force_restart: bool = false) -> void:
	if merchant.sprite_frames == null:
		return
	var anim: StringName
	if _talking:
		anim = &"talk_blink" if _blinking else &"talk"
	else:
		anim = &"blink" if _blinking else &"idle"
	if not merchant.sprite_frames.has_animation(anim):
		if merchant.sprite_frames.has_animation(&"idle"):
			anim = &"idle"
		elif merchant.sprite_frames.has_animation(&"default"):
			anim = &"default"
		else:
			var anims := merchant.sprite_frames.get_animation_names()
			if anims.is_empty():
				return
			anim = anims[0]
	if not force_restart and merchant.animation == anim and merchant.is_playing():
		return
	var both_talk: bool = (merchant.animation == &"talk" or merchant.animation == &"talk_blink") \
			and (anim == &"talk" or anim == &"talk_blink")
	var frame_now: int = merchant.frame
	merchant.play(anim)
	if both_talk and not force_restart:
		merchant.set_frame_and_progress(frame_now, 0.0)
		
func setup_dialogues(greeting: String, questions: Array[String], answers: Array[String]) -> void:
	stage_greeting = greeting
	stage_questions = questions
	stage_answers = answers
	
func _wire_list_focus() -> void:
	var focusable_buttons: Array[Button] = []
	for child in items_list.get_children():
		if child is Button and child.visible and not child.disabled:
			focusable_buttons.append(child)
	var count := focusable_buttons.size()
	for i in range(count):
		var btn := focusable_buttons[i]
		var prev_btn := focusable_buttons[(i - 1 + count) % count]
		var next_btn := focusable_buttons[(i + 1) % count]
		btn.focus_neighbor_top = prev_btn.get_path()
		btn.focus_neighbor_bottom = next_btn.get_path()
		btn.focus_neighbor_left = btn.get_path()
		btn.focus_neighbor_right = btn.get_path()

func _focus_first_available_entry() -> void:
	await get_tree().process_frame
	for child in items_list.get_children():
		if child is Button and child.visible and not child.disabled:
			child.grab_focus()
			items_scroll.ensure_control_visible(child)
			return
	btn_comprar.grab_focus()
