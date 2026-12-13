class_name PauseMenuUI
extends Control
## Oyun içi Duraklatma Menüsü ([ESC]): FreeHorrorUi.png çerçeve, kurukafa ve butonlarıyla.

const TITLE_SCENE: String = "res://scenes/title_screen.tscn"
const TUTORIAL_SCENE: String = "res://scenes/tutorial.tscn"

var hud_ref: HUD = null
var is_open: bool = false

var _in_settings: bool = false
var _panel: PanelContainer
var _main_box: VBoxContainer
var _settings_box: VBoxContainer
var _resume_btn: Button
var _tutorial_btn: Button
var _exit_btn: Button
var _vol_slider: HSlider
var _vol_value_lbl: Label
var _music_slider: HSlider
var _music_value_lbl: Label
var _fs_btn: Button
var _back_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_layout()


func _build_layout() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.015, 0.03, 0.74)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "PausePanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(188, 214)
	_panel.add_theme_stylebox_override("panel", HorrorUI.make_panel_style(false))
	center.add_child(_panel)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	root_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(root_v)

	# Üst süsleme: FreeHorrorUi kırmızı gözlü kurukafa + PAUSED başlığı
	var skull: TextureRect = TextureRect.new()
	skull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	skull.texture = HorrorUI.make_atlas(HorrorUI.REG_SKULL)
	skull.custom_minimum_size = Vector2(24, 25)
	skull.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root_v.add_child(skull)

	var title: Label = Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HorrorUI.style_title_label(title, 14, Color(0.92, 0.24, 0.24))
	root_v.add_child(title)

	# --- ANA DURAKLATMA BUTONLARI ---
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 5)
	_main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_child(_main_box)

	_resume_btn = _make_menu_btn("RESUME", Color(0.94, 0.90, 0.86))
	_resume_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 1.05)
		close_pause())
	_main_box.add_child(_resume_btn)

	_tutorial_btn = _make_menu_btn("TUTORIAL", Color(0.56, 0.96, 0.94))
	_tutorial_btn.pressed.connect(_on_tutorial_pressed)
	_main_box.add_child(_tutorial_btn)

	var settings_btn: Button = _make_menu_btn("SETTINGS", Color(0.88, 0.84, 0.78))
	settings_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.95)
		_show_settings(true))
	_main_box.add_child(settings_btn)

	var menu_btn: Button = _make_menu_btn("MAIN MENU", Color(0.88, 0.78, 0.72))
	menu_btn.pressed.connect(_on_main_menu_pressed)
	_main_box.add_child(menu_btn)

	_exit_btn = _make_menu_btn("EXIT", Color(0.96, 0.45, 0.42))
	_exit_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.8)
		get_tree().quit())
	_main_box.add_child(_exit_btn)

	# --- AYARLAR ALT MENÜSÜ ---
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 4)
	_settings_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_settings_box.visible = false
	root_v.add_child(_settings_box)

	var vol_row: HBoxContainer = HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 4)
	_settings_box.add_child(vol_row)

	var vol_lbl: Label = Label.new()
	vol_lbl.text = "MASTER"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	vol_lbl.add_theme_font_size_override("font_size", 8)
	vol_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.78))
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
	_vol_slider.custom_minimum_size = Vector2(138, 12)
	HorrorUI.style_slider(_vol_slider)
	_vol_slider.value_changed.connect(_on_volume_changed)
	_settings_box.add_child(_vol_slider)

	var mus_row: HBoxContainer = HBoxContainer.new()
	mus_row.add_theme_constant_override("separation", 4)
	_settings_box.add_child(mus_row)

	var mus_lbl: Label = Label.new()
	mus_lbl.text = "MUSIC"
	mus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	mus_lbl.add_theme_font_size_override("font_size", 8)
	mus_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.78))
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
	_music_slider.custom_minimum_size = Vector2(138, 12)
	HorrorUI.style_slider(_music_slider)
	_music_slider.value_changed.connect(_on_music_volume_changed)
	_settings_box.add_child(_music_slider)

	_fs_btn = _make_menu_btn("FULLSCREEN: OFF", Color(0.88, 0.84, 0.78))
	_fs_btn.pressed.connect(_on_fullscreen_pressed)
	_settings_box.add_child(_fs_btn)

	_back_btn = _make_menu_btn("BACK", Color(0.92, 0.86, 0.82))
	_back_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.9)
		_show_settings(false))
	_settings_box.add_child(_back_btn)


func _make_menu_btn(label_text: String, col: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(136, 22)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	HorrorUI.style_text_button(btn, 10, col)
	return btn


func _has_blocking_overlay() -> bool:
	if hud_ref == null:
		return false
	if hud_ref.dialogue_ui != null and hud_ref.dialogue_ui.is_open:
		return true
	if hud_ref.grimoire_ui != null and hud_ref.grimoire_ui.is_open:
		return true
	if hud_ref.merchant_ui != null and hud_ref.merchant_ui.is_open:
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if is_open and kev.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		return
	if is_open:
		var vp: Viewport = get_viewport()
		if vp != null and vp.gui_get_focus_owner() == null:
			var is_down: bool = event.is_action_pressed("ui_down") or kev.keycode == KEY_DOWN or kev.keycode == KEY_S
			var is_up: bool = event.is_action_pressed("ui_up") or kev.keycode == KEY_UP or kev.keycode == KEY_W
			if is_down or is_up:
				var target: Control = (_back_btn if is_up else _vol_slider) if _in_settings else (_exit_btn if is_up else _resume_btn)
				if target != null:
					target.grab_focus()
					vp.set_input_as_handled()
					return
	if kev.keycode != KEY_ESCAPE:
		return
	if is_open:
		get_viewport().set_input_as_handled()
		HorrorUI.play_ui_click(self, 0.9)
		if _in_settings:
			_show_settings(false)
		else:
			close_pause()
	elif not _has_blocking_overlay():
		get_viewport().set_input_as_handled()
		HorrorUI.play_ui_click(self, 0.85)
		open_pause()


func open_pause() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	if _tutorial_btn != null:
		_tutorial_btn.visible = not GameConfig.in_tutorial
	_show_settings(false)
	get_tree().paused = true


func close_pause() -> void:
	if not is_open:
		return
	is_open = false
	_in_settings = false
	visible = false
	get_tree().paused = false


func _show_settings(show_flag: bool) -> void:
	_in_settings = show_flag
	_main_box.visible = not show_flag
	_settings_box.visible = show_flag
	var vp: Viewport = get_viewport()
	if vp != null:
		var fo: Control = vp.gui_get_focus_owner()
		if fo != null:
			fo.release_focus()
	if show_flag:
		_refresh_settings_ui()


func _refresh_settings_ui() -> void:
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
	HorrorUI.play_ui_click(self, 1.0)
	is_open = false
	visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(TUTORIAL_SCENE)


func _on_main_menu_pressed() -> void:
	HorrorUI.play_ui_click(self, 0.85)
	is_open = false
	visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)
