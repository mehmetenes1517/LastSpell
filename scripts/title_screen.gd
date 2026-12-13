class_name TitleScreen
extends Control
## LastSpell Ana Menü: FreeHorrorUi.png panel/butonları + Evil Empire fontu ile
## PLAY (Mod Seçimi), SETTINGS ve EXIT ekranları.

const START_SCENE: String = "res://scenes/wizard_house.tscn"
const INTRO_SCENE: String = "res://scenes/intro_cutscene.tscn"
const DUNGEON_SCENE: String = "res://scenes/dungeon.tscn"
const TUTORIAL_SCENE: String = "res://scenes/tutorial.tscn"
const MENU_MUSIC: AudioStream = preload("res://Assets/Music/Menu.mp3")

@onready var menu_slot: CenterContainer = $Center/VBox/MenuSlot
@onready var backdrop: Node2D = $Backdrop
@onready var mage_anim: AnimatedSprite2D = $Backdrop/MagePreview
@onready var warrior_anim: AnimatedSprite2D = $Backdrop/WarriorPreview

var _t: float = 0.0
var _page: String = "main"   ## "main" | "play" | "settings"

var _main_view: VBoxContainer
var _play_view: VBoxContainer
var _settings_view: VBoxContainer
var _play_btn: TextureButton
var _exit_btn: TextureButton
var _tutorial_btn: Button
var _full_btn: Button
var _play_back_btn: Button
var _vol_slider: HSlider
var _vol_value_lbl: Label
var _music_slider: HSlider
var _music_value_lbl: Label
var _fs_btn: Button
var _settings_back_btn: Button
var _bgm_player: AudioStreamPlayer


func _ready() -> void:
	get_tree().paused = false
	_setup_menu_music()
	_build_horror_menu()
	if backdrop != null:
		backdrop.draw.connect(_draw_backdrop)
	if mage_anim != null:
		mage_anim.play("idle_right")
	if warrior_anim != null:
		warrior_anim.play("idle_left")
	_switch_page("main")


func _setup_menu_music() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MenuMusic"
	_bgm_player.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_bgm_player.stream = MENU_MUSIC
	if _bgm_player.stream is AudioStreamMP3:
		(_bgm_player.stream as AudioStreamMP3).loop = true
	_bgm_player.volume_db = -24.0
	add_child(_bgm_player)
	_bgm_player.play()
	var tw: Tween = create_tween()
	tw.tween_property(_bgm_player, "volume_db", -4.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if backdrop != null:
		backdrop.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE and _page != "main":
		get_viewport().set_input_as_handled()
		HorrorUI.play_ui_click(self, 0.9)
		_switch_page("main")
		return
	# Hiçbir buton odakta değilken yukarı/aşağı tuşuna basılınca klavye seçimini başlat
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() == null:
		var is_down: bool = event.is_action_pressed("ui_down") or kev.keycode == KEY_DOWN or kev.keycode == KEY_S
		var is_up: bool = event.is_action_pressed("ui_up") or kev.keycode == KEY_UP or kev.keycode == KEY_W
		if is_down or is_up:
			var target: Control = _get_page_edge_focus(is_up)
			if target != null:
				target.grab_focus()
				vp.set_input_as_handled()


func _get_page_edge_focus(pick_last: bool) -> Control:
	match _page:
		"main":
			return _exit_btn if pick_last else _play_btn
		"play":
			return _play_back_btn if pick_last else _tutorial_btn
		"settings":
			return _settings_back_btn if pick_last else _vol_slider
	return null


func _build_horror_menu() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HorrorMenuPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.custom_minimum_size = Vector2(204, 158)
	panel.add_theme_stylebox_override("panel", HorrorUI.make_panel_style(false))
	menu_slot.add_child(panel)

	var stack: CenterContainer = CenterContainer.new()
	panel.add_child(stack)

	# --- 1) ANA MENÜ (FreeHorrorUi PLAY / SETTINGS / EXIT sprite butonları) ---
	_main_view = VBoxContainer.new()
	_main_view.add_theme_constant_override("separation", 6)
	_main_view.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(_main_view)

	_play_btn = HorrorUI.make_sprite_button(HorrorUI.REG_BTN_PLAY_NORMAL, HorrorUI.REG_BTN_PLAY_HOVER, Vector2(104, 30))
	_play_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 1.05)
		_switch_page("play"))
	_main_view.add_child(_play_btn)

	var settings_btn: TextureButton = HorrorUI.make_sprite_button(HorrorUI.REG_BTN_SETTINGS_NORMAL, HorrorUI.REG_BTN_SETTINGS_HOVER, Vector2(104, 30))
	settings_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.95)
		_switch_page("settings"))
	_main_view.add_child(settings_btn)

	_exit_btn = HorrorUI.make_sprite_button(HorrorUI.REG_BTN_EXIT_NORMAL, HorrorUI.REG_BTN_EXIT_HOVER, Vector2(104, 30))
	_exit_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.8)
		get_tree().quit())
	_main_view.add_child(_exit_btn)

	# --- 2) MOD SEÇİMİ ---
	_play_view = VBoxContainer.new()
	_play_view.add_theme_constant_override("separation", 3)
	_play_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_play_view.visible = false
	stack.add_child(_play_view)

	var play_header: HBoxContainer = HBoxContainer.new()
	play_header.alignment = BoxContainer.ALIGNMENT_CENTER
	play_header.add_theme_constant_override("separation", 4)
	_play_view.add_child(play_header)

	var mini_skull: TextureRect = TextureRect.new()
	mini_skull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mini_skull.texture = HorrorUI.make_atlas(HorrorUI.REG_SKULL)
	mini_skull.custom_minimum_size = Vector2(14, 15)
	mini_skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	play_header.add_child(mini_skull)

	var mode_title: Label = Label.new()
	mode_title.text = "SELECT MODE"
	HorrorUI.style_title_label(mode_title, 12, Color(0.92, 0.26, 0.26))
	play_header.add_child(mode_title)

	_tutorial_btn = _make_btn("TUTORIAL  (1 MIN)", Color(0.55, 0.98, 0.96), 19)
	_tutorial_btn.pressed.connect(_on_tutorial_pressed)
	_play_view.add_child(_tutorial_btn)

	_full_btn = _make_btn("FULL DUNGEON", Color(0.95, 0.92, 0.88), 19)
	_full_btn.pressed.connect(_on_full_pressed)
	_play_view.add_child(_full_btn)

	var rush_btn: Button = _make_btn("RUSH MODE  (1 ROOM)", Color(0.68, 0.96, 0.90), 19)
	rush_btn.pressed.connect(_on_rush_pressed)
	_play_view.add_child(rush_btn)

	var boss_row: HBoxContainer = HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 4)
	boss_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_play_view.add_child(boss_row)

	var boss_btn: Button = _make_btn("BOSS ARENA", Color(1.0, 0.48, 0.44), 19)
	boss_btn.custom_minimum_size = Vector2(90, 19)
	boss_btn.pressed.connect(_on_boss_debug_pressed)
	boss_row.add_child(boss_btn)

	var boss_pick_btn: Button = _make_btn("RANDOM", Color(0.95, 0.78, 0.52), 19)
	boss_pick_btn.custom_minimum_size = Vector2(58, 19)
	boss_pick_btn.pressed.connect(_on_boss_pick_pressed.bind(boss_pick_btn))
	boss_row.add_child(boss_pick_btn)

	_play_back_btn = _make_btn("BACK", Color(0.76, 0.72, 0.72), 17)
	_play_back_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.9)
		_switch_page("main"))
	_play_view.add_child(_play_back_btn)

	# --- 3) AYARLAR ---
	_settings_view = VBoxContainer.new()
	_settings_view.add_theme_constant_override("separation", 3)
	_settings_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_settings_view.visible = false
	stack.add_child(_settings_view)

	var set_title: Label = Label.new()
	set_title.text = "SETTINGS"
	set_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HorrorUI.style_title_label(set_title, 12, Color(0.92, 0.26, 0.26))
	_settings_view.add_child(set_title)

	var vol_row: HBoxContainer = HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 4)
	_settings_view.add_child(vol_row)

	var vol_lbl: Label = Label.new()
	vol_lbl.text = "MASTER VOLUME"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	vol_lbl.add_theme_font_size_override("font_size", 8)
	vol_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.80))
	vol_row.add_child(vol_lbl)

	_vol_value_lbl = Label.new()
	_vol_value_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	_vol_value_lbl.add_theme_font_size_override("font_size", 8)
	_vol_value_lbl.add_theme_color_override("font_color", Color(0.94, 0.76, 0.62))
	vol_row.add_child(_vol_value_lbl)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.step = 5.0
	_vol_slider.custom_minimum_size = Vector2(150, 12)
	HorrorUI.style_slider(_vol_slider)
	_vol_slider.value_changed.connect(_on_volume_changed)
	_settings_view.add_child(_vol_slider)

	var mus_row: HBoxContainer = HBoxContainer.new()
	mus_row.add_theme_constant_override("separation", 4)
	_settings_view.add_child(mus_row)

	var mus_lbl: Label = Label.new()
	mus_lbl.text = "MUSIC VOLUME"
	mus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	mus_lbl.add_theme_font_size_override("font_size", 8)
	mus_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.80))
	mus_row.add_child(mus_lbl)

	_music_value_lbl = Label.new()
	_music_value_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	_music_value_lbl.add_theme_font_size_override("font_size", 8)
	_music_value_lbl.add_theme_color_override("font_color", Color(0.94, 0.76, 0.62))
	mus_row.add_child(_music_value_lbl)

	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 100.0
	_music_slider.step = 5.0
	_music_slider.custom_minimum_size = Vector2(150, 12)
	HorrorUI.style_slider(_music_slider)
	_music_slider.value_changed.connect(_on_music_volume_changed)
	_settings_view.add_child(_music_slider)

	_fs_btn = _make_btn("FULLSCREEN: OFF", Color(0.88, 0.84, 0.78), 19)
	_fs_btn.pressed.connect(_on_fullscreen_pressed)
	_settings_view.add_child(_fs_btn)

	_settings_back_btn = _make_btn("BACK", Color(0.86, 0.82, 0.78), 18)
	_settings_back_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.9)
		_switch_page("main"))
	_settings_view.add_child(_settings_back_btn)


func _make_btn(label_text: String, col: Color, height: int = 21) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(152, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	HorrorUI.style_text_button(btn, 9, col)
	return btn


func _switch_page(target: String) -> void:
	_page = target
	_main_view.visible = target == "main"
	_play_view.visible = target == "play"
	_settings_view.visible = target == "settings"
	var vp: Viewport = get_viewport()
	if vp != null:
		var fo: Control = vp.gui_get_focus_owner()
		if fo != null:
			fo.release_focus()
	if target == "settings":
		var pct: float = HorrorUI.get_master_volume_percent()
		_vol_slider.set_value_no_signal(pct)
		_vol_value_lbl.text = "%d%%" % int(roundf(pct))
		var mpct: float = HorrorUI.get_music_volume_percent()
		_music_slider.set_value_no_signal(mpct)
		_music_value_lbl.text = "%d%%" % int(roundf(mpct))
		_fs_btn.text = "FULLSCREEN: ON" if HorrorUI.is_fullscreen() else "FULLSCREEN: OFF"


func _on_volume_changed(val: float) -> void:
	HorrorUI.set_master_volume_percent(val)
	_vol_value_lbl.text = "%d%%" % int(roundf(val))


func _on_music_volume_changed(val: float) -> void:
	HorrorUI.set_music_volume_percent(val)
	_music_value_lbl.text = "%d%%" % int(roundf(val))


func _on_fullscreen_pressed() -> void:
	HorrorUI.play_ui_click(self, 1.0)
	var fs: bool = HorrorUI.toggle_fullscreen()
	_fs_btn.text = "FULLSCREEN: ON" if fs else "FULLSCREEN: OFF"


func _on_tutorial_pressed() -> void:
	HorrorUI.play_ui_click(self, 1.08)
	GameConfig.dungeon_mode = GameConfig.DungeonMode.FULL
	GameConfig.boss_choice = GameConfig.BossChoice.RANDOM
	get_tree().change_scene_to_file(TUTORIAL_SCENE)


func _on_full_pressed() -> void:
	HorrorUI.play_ui_click(self, 1.05)
	GameConfig.dungeon_mode = GameConfig.DungeonMode.FULL
	GameConfig.boss_choice = GameConfig.BossChoice.RANDOM
	get_tree().change_scene_to_file(START_SCENE if GameConfig.intro_seen else INTRO_SCENE)


func _on_rush_pressed() -> void:
	HorrorUI.play_ui_click(self, 1.05)
	GameConfig.dungeon_mode = GameConfig.DungeonMode.RUSH
	GameConfig.boss_choice = GameConfig.BossChoice.RANDOM
	get_tree().change_scene_to_file(START_SCENE if GameConfig.intro_seen else INTRO_SCENE)


func _on_boss_debug_pressed() -> void:
	HorrorUI.play_ui_click(self, 0.9)
	GameConfig.dungeon_mode = GameConfig.DungeonMode.BOSS_DEBUG
	get_tree().change_scene_to_file(DUNGEON_SCENE)


func _on_boss_pick_pressed(btn: Button) -> void:
	HorrorUI.play_ui_click(self, 1.0)
	var next_idx: int = (int(GameConfig.boss_choice) + 1) % 3
	GameConfig.boss_choice = next_idx as GameConfig.BossChoice
	if GameConfig.boss_choice == GameConfig.BossChoice.UNSEVERED:
		btn.text = "UNSEVERED"
	elif GameConfig.boss_choice == GameConfig.BossChoice.ARDOR:
		btn.text = "ARDOR"
	else:
		btn.text = "RANDOM"


func _draw_backdrop() -> void:
	# Arka planda karanlık korku vinyeti + Büyücü ile Overn arasında titreşen Ruh Bağı şeridi
	if mage_anim == null or warrior_anim == null:
		return
	var pa: Vector2 = mage_anim.position + Vector2(18, -4)
	var pb: Vector2 = warrior_anim.position + Vector2(-18, -4)
	var pulse: float = 0.72 + 0.28 * sin(_t * 4.0)
	ChainDrawer.draw_chain(backdrop, ChainDrawer.WIZARD_OVERN_BOND, pa, pb, Color(1.0, 0.85, 0.85, 0.72 * pulse), 26.0, 8.5, 4.5, _t * 3.2)

	# Instant 3-second premise labels directly beneath Wizard & Overn
	_draw_role_caption(mage_anim.position + Vector2(0, 44), "OLD WIZARD", "[LMB] Links Souls", Color(0.45, 0.94, 1.0), Color(0.80, 0.92, 0.96))
	_draw_role_caption(warrior_anim.position + Vector2(0, 44), "OVERN  (CURSE)", "[SPACE] Detonates", Color(1.0, 0.38, 0.40), Color(0.96, 0.80, 0.80))


func _draw_role_caption(center_pos: Vector2, title_txt: String, sub_txt: String, title_col: Color, sub_col: Color) -> void:
	var f: Font = HorrorUI.FONT_TITLE
	var tw: float = f.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var sw: float = f.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	_draw_outlined_caption(title_txt, Vector2(center_pos.x - tw * 0.5, center_pos.y), 9, title_col)
	_draw_outlined_caption(sub_txt, Vector2(center_pos.x - sw * 0.5, center_pos.y + 10.0), 7, sub_col)


func _draw_outlined_caption(txt: String, pos: Vector2, sz: int, col: Color) -> void:
	var f: Font = HorrorUI.FONT_TITLE
	var p: Vector2 = pos.floor()
	var out: Color = Color(0.02, 0.015, 0.03, col.a)
	backdrop.draw_string(f, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	backdrop.draw_string(f, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	backdrop.draw_string(f, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	backdrop.draw_string(f, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	backdrop.draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
