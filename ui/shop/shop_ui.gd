extends CanvasLayer
class_name ShopUI

@onready var dialogue_label: RichTextLabel = $VBoxContainer/embaixo/esquerda/MarginContainer/RichTextLabel
@onready var items_list: VBoxContainer = $VBoxContainer/embaixo/esquerda/MarginContainer/itens
@onready var btn_comprar: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/comprar
@onready var btn_vender: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/vender
@onready var btn_conversar: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/Conversar
@onready var btn_sair: Button = $VBoxContainer/embaixo/direita/VBoxContainer/botoes/Sair

enum Mode { COINS, SOULS }
enum State { MAIN_MENU, BUY_LIST, SELL_LIST, TALKING }
var current_mode: Mode = Mode.COINS
var current_state: State = State.MAIN_MENU
var current_tab: int = 0
var shop_title: String = "Mercador"

var stock_items: Array[ItemData] = []
var stock_equipments: Array[EquipmentData] = []
var stock_spells: Array[SpellData] = []

var empty_style := StyleBoxEmpty.new()
var original_texts: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	dialogue_label.bbcode_enabled = true
	
	_style_button(btn_comprar)
	_style_button(btn_vender)
	_style_button(btn_conversar)
	_style_button(btn_sair)
	
	btn_comprar.pressed.connect(_on_comprar_pressed)
	btn_vender.pressed.connect(_on_vender_pressed)
	btn_conversar.pressed.connect(_on_conversar_pressed)
	btn_sair.pressed.connect(_close_shop)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if current_state != State.MAIN_MENU:
			_return_to_main_menu()
		else:
			_close_shop()

func open_coins_shop(title: String, items: Array[ItemData], equips: Array[EquipmentData]) -> void:
	current_mode = Mode.COINS
	shop_title = title
	stock_items = items
	stock_equipments = equips
	_set_btn_base_text(btn_comprar, "Comprar")
	_set_btn_base_text(btn_vender, "Vender")
	_return_to_main_menu()

func open_souls_shop(title: String, spells: Array[SpellData]) -> void:
	current_mode = Mode.SOULS
	shop_title = title
	stock_spells = spells
	_set_btn_base_text(btn_comprar, "Magias")
	_set_btn_base_text(btn_vender, "Melhorar")
	_return_to_main_menu()

func _return_to_main_menu() -> void:
	current_state = State.MAIN_MENU
	items_list.visible = false
	dialogue_label.visible = true
	_refresh_currency()
	await get_tree().process_frame
	btn_comprar.grab_focus()

func _on_comprar_pressed() -> void:
	current_state = State.BUY_LIST
	dialogue_label.visible = false
	items_list.visible = true
	_switch_tab(0)

func _on_vender_pressed() -> void:
	current_state = State.SELL_LIST
	dialogue_label.visible = false
	items_list.visible = true
	_switch_tab(1)

func _on_conversar_pressed() -> void:
	current_state = State.TALKING
	items_list.visible = false
	dialogue_label.visible = true
	dialogue_label.text = "teste testando"

func _switch_tab(tab_idx: int) -> void:
	current_tab = tab_idx
	_populate_list()
	await get_tree().process_frame
	if items_list.get_child_count() > 0:
		var first_btn := items_list.get_child(0) as Control
		if is_instance_valid(first_btn):
			first_btn.grab_focus()
	else:
		btn_comprar.grab_focus()

func _refresh_currency() -> void:
	if current_state == State.MAIN_MENU:
		var currency_str := ("Moedas: " + str(GameManager.total_coins)) if current_mode == Mode.COINS else ("Almas: " + str(GameManager.total_souls))
		dialogue_label.text = "* %s\n* O que deseja fazer?\n\n[color=yellow]%s[/color]" % [shop_title, currency_str]

func _populate_list() -> void:
	for child in items_list.get_children():
		child.queue_free()
	
	if current_mode == Mode.COINS:
		if current_state == State.BUY_LIST:
			# Mostra itens e equipamentos na aba de compra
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

func _build_coins_items_list() -> void:
	for item in stock_items:
		var price: int = item.buy_price if "buy_price" in item else 25
		var owned_qty: int = GameManager.inventory.get(item, 0)
		var label := "%s - %d Moedas (Possui: %d)" % [item.item_name, price, owned_qty]
		var desc: String = item.description if "description" in item else ""
		var btn := _create_entry_button(label, desc)
		btn.pressed.connect(func():
			if GameManager.spend_coins(price):
				GameManager.add_item(item, 1)
				_populate_list()
			else:
				GameManager.show_message_box("[color=red]Moedas insuficientes![/color]")
		)

func _build_coins_equipments_list() -> void:
	for equip in stock_equipments:
		var price: int = equip.buy_price if "buy_price" in equip else 100
		var already_owned := false
		for owned in GameManager.owned_equipments:
			if owned.get_source_path() == equip.resource_path:
				already_owned = true
				break
		var label := "%s - %s" % [equip.get_display_name(), "[Comprado]" if already_owned else str(price) + " Moedas"]
		var desc: String = equip.description if "description" in equip else ""
		var btn := _create_entry_button(label, desc)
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
		var status := ("LV %d -> %d Almas" % [equip.level, cost]) if can_up else "LV MAX"
		var label := "%s [%s]" % [equip.item_name, status]
		var desc := "Nível atual: %d" % equip.level
		var btn := _create_entry_button(label, desc)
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
		var sell_price: int = int((item.buy_price if "buy_price" in item else 20) * 0.5)
		var label := "%s (x%d) - Vender por %d Moedas" % [item.item_name, qty, sell_price]
		var desc: String = item.description if "description" in item else ""
		var btn := _create_entry_button(label, desc)
		btn.pressed.connect(func():
			GameManager.inventory[item] -= 1
			if GameManager.inventory[item] <= 0:
				GameManager.inventory.erase(item)
			GameManager.total_coins += sell_price
			_populate_list()
		)
		
func _build_souls_spells_list() -> void:
	for spell in stock_spells:
		var cost: int = spell.soul_cost if "soul_cost" in spell else 100
		var unlocked: bool = GameManager.unlocked_spells.has(spell)
		var label := "%s - %s" % [spell.spell_name, "[Aprendida]" if unlocked else str(cost) + " Almas"]
		var desc: String = spell.description if "description" in spell else ""
		var btn := _create_entry_button(label, desc)
		btn.disabled = unlocked
		btn.pressed.connect(func():
			if GameManager.spend_souls(cost):
				GameManager.unlock_spell(spell, true)
				_populate_list()
			else:
				GameManager.show_message_box("[color=red]Almas insuficientes![/color]")
		)

func _create_entry_button(text_str: String, desc_str: String) -> Button:
	var btn := Button.new()
	btn.text = text_str
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn)
	btn.focus_entered.connect(func():
		if desc_str != "":
			pass 
	)
	items_list.add_child(btn)
	return btn

func _set_btn_base_text(btn: Button, text_str: String) -> void:
	original_texts[btn] = text_str
	btn.text = ("> " + text_str) if btn.has_focus() else text_str

func _style_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 16)
	
		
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
