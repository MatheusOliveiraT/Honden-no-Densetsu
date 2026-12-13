extends Control
class_name MainMenu

@onready var btn_new_game: Button = $CenterContainer/VBoxContainer/MenuBox/ButtonsContainer/BtnNewGame
@onready var btn_continue: Button = $CenterContainer/VBoxContainer/MenuBox/ButtonsContainer/BtnContinue
@onready var btn_config: Button = $CenterContainer/VBoxContainer/MenuBox/ButtonsContainer/BtnConfig
@onready var btn_credits: Button = $CenterContainer/VBoxContainer/MenuBox/ButtonsContainer/BtnCredits
@onready var btn_quit: Button = $CenterContainer/VBoxContainer/MenuBox/BtnQuit
@onready var slots_panel: SlotsPanel = $SlotsPanel

var original_button_texts: Dictionary = {}
var credits_overlay: ColorRect = null
var credits_scroll: ScrollContainer = null

const SETTINGS_MENU: PackedScene = preload("res://ui/components/settings_menu/settings_menu.tscn")
const INTRO_CUTSCENE_PATH: String = "res://cutscenes/intro_cutscene/intro_cutscene.tscn"

const CREDITS_TEXT: String = """[center][color=yellow][b]CRÉDITOS[/b][/color]

[color=cyan]Programador Principal[/color]
Anniel

[color=cyan]Artista Principal[/color]
haru_wa

[color=cyan]Trilha Sonora (BGM)[/color]
Megumi Ryu (itch.io)
HydroGene - 16-Bit Music
PeriTune - Konohana

[color=cyan]Efeitos Sonoros (SFX)[/color]
Helton Yan - Pixel Combat
SFBGames - ChipTone
Clutch Assets - Free RPG Sounds
Kedamahaku - Retro RPG SFX

[color=cyan]Fonte[/color]
m5x7 por Daniel Linssen (Managore)

[color=gray]Desenvolvido com Godot Engine[/color][/center]"""

func _ready() -> void:
	AudioManager.play_bgm(preload("res://audio/bgm/sakura_chiptune.mp3"))
	get_tree().paused = false
	if slots_panel:
		slots_panel.require_confirmation = false
		slots_panel.slot_selected.connect(_on_slot_selected)
		slots_panel.closed.connect(_on_slots_panel_closed)
	_setup_button_focus_effects()
	_connect_buttons()
	_update_continue_button_state()
	await get_tree().process_frame
	if is_instance_valid(btn_new_game):
		btn_new_game.grab_focus()
	if OS.has_feature("web") and is_instance_valid(btn_quit):
		btn_quit.disabled = true
		btn_quit.focus_mode = Control.FOCUS_NONE

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(credits_overlay) and credits_overlay.get_parent().visible:
		if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_credits()
		elif is_instance_valid(credits_scroll):
			if event.is_action_pressed("ui_down", true):
				credits_scroll.scroll_vertical += 16
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("ui_up", true):
				credits_scroll.scroll_vertical -= 16
				get_viewport().set_input_as_handled()

func _update_continue_button_state() -> void:
	var any_save_exists := false
	for i in range(1, 4):
		if GameManager.get_slot_info(i).get("exists", false):
			any_save_exists = true
			break
	if is_instance_valid(btn_continue):
		btn_continue.disabled = not any_save_exists

func _setup_button_focus_effects() -> void:
	var button_style = load("res://ui/button_theme.tres") as StyleBox
	var buttons = [btn_new_game, btn_continue, btn_config, btn_quit, btn_credits]
	for btn in buttons:
		if is_instance_valid(btn):
			btn.focus_mode = Control.FOCUS_ALL
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			btn.add_theme_font_size_override("font_size", 16)
			if button_style:
				for state in ["normal", "pressed", "hover", "disabled", "focus"]:
					btn.add_theme_stylebox_override(state, button_style)
			btn.mouse_entered.connect(func():
				if not btn.disabled:
					btn.grab_focus()
			)
			btn.focus_entered.connect(func():
				if not original_button_texts.has(btn):
					original_button_texts[btn] = btn.text
				btn.text = "> " + original_button_texts[btn]
				btn.add_theme_color_override("font_color", Color.YELLOW)
				btn.add_theme_color_override("font_focus_color", Color.YELLOW)
				btn.add_theme_color_override("font_hover_color", Color.YELLOW)
				btn.add_theme_color_override("font_hover_pressed_color", Color.YELLOW)
			)
			btn.focus_exited.connect(func():
				if original_button_texts.has(btn):
					btn.text = original_button_texts[btn]
				btn.remove_theme_color_override("font_color")
				btn.remove_theme_color_override("font_focus_color")
				btn.remove_theme_color_override("font_hover_color")
				btn.remove_theme_color_override("font_hover_pressed_color")
			)

func _connect_buttons() -> void:
	if btn_new_game: btn_new_game.pressed.connect(_on_new_game_pressed)
	if btn_continue: btn_continue.pressed.connect(func(): slots_panel.open(SlotsPanel.SlotMode.LOAD))
	if btn_config: btn_config.pressed.connect(_on_config_pressed)
	if btn_credits: btn_credits.pressed.connect(_on_credits_pressed)
	if btn_quit: btn_quit.pressed.connect(_on_quit_pressed)
	
func _on_credits_pressed() -> void:
	if is_instance_valid(credits_overlay):
		credits_overlay.get_parent().show()
		var close_btn := credits_overlay.find_child("BtnCloseCredits", true, false) as Button
		if close_btn:
			close_btn.grab_focus()
		return
	var canvas := CanvasLayer.new()
	canvas.layer = 50
	add_child(canvas)
	var view_size := get_viewport_rect().size
	credits_overlay = ColorRect.new()
	credits_overlay.color = Color(0, 0, 0, 0.72)
	credits_overlay.position = Vector2.ZERO
	credits_overlay.size = view_size
	credits_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(credits_overlay)
	var center := CenterContainer.new()
	center.position = Vector2.ZERO
	center.size = view_size
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_overlay.add_child(center)
	var panel := NinePatchRect.new()
	panel.texture = load("res://ui/textures/menu-5.png")
	panel.patch_margin_left = 8
	panel.patch_margin_top = 8
	panel.patch_margin_right = 8
	panel.patch_margin_bottom = 8
	panel.custom_minimum_size = Vector2(280, 180)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	credits_scroll = scroll
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rich.add_theme_font_size_override("normal_font_size", 16)
	rich.add_theme_font_size_override("bold_font_size", 16)
	rich.text = CREDITS_TEXT
	scroll.add_child(rich)
	var btn_close := Button.new()
	btn_close.name = "BtnCloseCredits"
	btn_close.text = "Voltar"
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn_close.add_theme_font_size_override("font_size", 16)
	var button_style = load("res://ui/button_theme.tres") as StyleBox
	if button_style:
		for state in ["normal", "pressed", "hover", "disabled", "focus"]:
			btn_close.add_theme_stylebox_override(state, button_style)
	btn_close.mouse_entered.connect(func(): btn_close.grab_focus())
	btn_close.focus_entered.connect(func():
		btn_close.text = "> Voltar"
		btn_close.add_theme_color_override("font_color", Color.YELLOW)
		btn_close.add_theme_color_override("font_focus_color", Color.YELLOW)
	)
	btn_close.focus_exited.connect(func():
		btn_close.text = "Voltar"
		btn_close.remove_theme_color_override("font_color")
		btn_close.remove_theme_color_override("font_focus_color")
	)
	btn_close.pressed.connect(_close_credits)
	vbox.add_child(btn_close)
	await get_tree().process_frame
	btn_close.grab_focus()

func _close_credits() -> void:
	if is_instance_valid(credits_overlay):
		credits_overlay.get_parent().hide()
	if is_instance_valid(btn_credits):
		btn_credits.grab_focus()

func _on_new_game_pressed() -> void:
	AudioManager.stop_bgm(1.0)
	GameManager.current_enemy_data = null
	GameManager.current_enemy_party_data.clear()
	GameManager.total_souls = 0
	GameManager.total_coins = 0
	GameManager.current_hp = -1
	GameManager.current_mp = -1
	GameManager.inventory.clear()
	GameManager.owned_equipments.clear()
	GameManager.equipped_weapon = null
	GameManager.equipped_helmet = null
	GameManager.equipped_chestplate = null
	GameManager.equipped_leggings = null
	GameManager.defeated_enemy_id = ""
	GameManager.defeated_enemies.clear()
	GameManager.returning_from_battle = false
	GameManager.player_map_position = Vector2.ZERO
	GameManager.current_map_scene_path = "res://levels/floresta/floresta.tscn"
	GameManager.current_level_name = "Floresta"
	GameManager.current_level = 1
	SceneTransition.fade_to_battle(INTRO_CUTSCENE_PATH)

func _on_config_pressed() -> void:
	var popup := SETTINGS_MENU.instantiate()
	get_tree().root.add_child(popup)
	popup.tree_exited.connect(func():
		if is_instance_valid(btn_config):
			btn_config.grab_focus()
	)

func _on_quit_pressed() -> void:
	if OS.has_feature("web"):
		return
	get_tree().quit()

func _on_slots_panel_closed() -> void:
	await get_tree().process_frame
	if is_instance_valid(btn_continue) and not btn_continue.disabled:
		btn_continue.grab_focus()
	elif is_instance_valid(btn_new_game):
		btn_new_game.grab_focus()

func _on_slot_selected(slot_index: int, _mode: SlotsPanel.SlotMode) -> void:
	GameManager.load_game(slot_index)
