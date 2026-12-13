class_name HorrorUI
extends RefCounted
## FreeHorrorUi.png (256x256) ve Evil Empire.otf için ortak karanlık-korku UI stilleri.

const SHEET_TEX: Texture2D = preload("res://Assets/UI/FreeHorrorUi.png")
const FONT_TITLE: Font = preload("res://Assets/Font/Evil Empire.otf")
const SFX_CLICK: AudioStream = preload("res://Assets/SFX/Dialogue/blip_default.wav")

# FreeHorrorUi.png üzerindeki piksel bölgeleri
const REG_PANEL_TALL: Rect2 = Rect2(128, 131, 64, 76)
const REG_PANEL_WIDE: Rect2 = Rect2(136, 3, 96, 60)
const REG_SKULL: Rect2 = Rect2(130, 66, 28, 29)

const REG_BTN_BLANK_NORMAL: Rect2 = Rect2(6, 234, 52, 15)
const REG_BTN_BLANK_HOVER: Rect2 = Rect2(70, 234, 52, 15)

const REG_BTN_PLAY_NORMAL: Rect2 = Rect2(6, 138, 52, 15)
const REG_BTN_PLAY_HOVER: Rect2 = Rect2(70, 138, 52, 15)
const REG_BTN_SETTINGS_NORMAL: Rect2 = Rect2(6, 170, 52, 15)
const REG_BTN_SETTINGS_HOVER: Rect2 = Rect2(70, 170, 52, 15)
const REG_BTN_EXIT_NORMAL: Rect2 = Rect2(6, 202, 52, 15)
const REG_BTN_EXIT_HOVER: Rect2 = Rect2(70, 202, 52, 15)


static func make_atlas(region: Rect2) -> AtlasTexture:
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = SHEET_TEX
	at.region = region
	return at


static func make_panel_style(wide: bool = false) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = SHEET_TEX
	sb.region_rect = REG_PANEL_WIDE if wide else REG_PANEL_TALL
	sb.texture_margin_left = 10.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_top = 14.0
	sb.texture_margin_bottom = 10.0
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 10.0
	return sb


static func make_button_style(hover: bool = false, pressed: bool = false) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = SHEET_TEX
	sb.region_rect = REG_BTN_BLANK_HOVER if hover else REG_BTN_BLANK_NORMAL
	sb.texture_margin_left = 5.0
	sb.texture_margin_right = 5.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_bottom = 4.0
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 4.0
	if pressed:
		sb.modulate_color = Color(0.82, 0.62, 0.62, 1.0)
	return sb


static func _bind_hover_focus_cleanup(ctrl: BaseButton) -> void:
	ctrl.focus_mode = Control.FOCUS_ALL
	ctrl.mouse_entered.connect(func() -> void:
		var vp: Viewport = ctrl.get_viewport()
		if vp != null:
			var fo: Control = vp.gui_get_focus_owner()
			if fo != null:
				fo.release_focus())
	ctrl.mouse_exited.connect(func() -> void:
		if ctrl.has_focus():
			ctrl.release_focus())


static func style_text_button(btn: Button, font_size: int = 10, text_color: Color = Color(0.92, 0.87, 0.84)) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bind_hover_focus_cleanup(btn)
	btn.add_theme_font_override("font", FONT_TITLE)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.90))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.90))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.65, 0.60))
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.03, 1.0))
	btn.add_theme_constant_override("outline_size", 2)
	var normal: StyleBoxTexture = make_button_style(false, false)
	var hover: StyleBoxTexture = make_button_style(true, false)
	var pressed: StyleBoxTexture = make_button_style(false, true)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)


static func make_sprite_button(region_normal: Rect2, region_hover: Rect2, min_size: Vector2 = Vector2(104, 30)) -> TextureButton:
	var tb: TextureButton = TextureButton.new()
	tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bind_hover_focus_cleanup(tb)
	tb.ignore_texture_size = true
	tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	tb.custom_minimum_size = min_size
	tb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tex_n: AtlasTexture = make_atlas(region_normal)
	var tex_h: AtlasTexture = make_atlas(region_hover)
	tb.texture_normal = tex_n
	tb.texture_hover = tex_h
	tb.texture_focused = tex_h
	tb.texture_pressed = tex_n
	return tb


static func style_title_label(lbl: Label, font_size: int = 16, color: Color = Color(0.90, 0.24, 0.24)) -> void:
	lbl.add_theme_font_override("font", FONT_TITLE)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.03, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)


static func play_ui_click(from: Node, pitch: float = 1.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.stream = SFX_CLICK
	p.volume_db = -10.0
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	from.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func get_master_volume_percent() -> float:
	var db: float = AudioServer.get_bus_volume_db(0)
	if AudioServer.is_bus_mute(0) or db <= -40.0:
		return 0.0
	return clampf(db_to_linear(db) * 100.0, 0.0, 100.0)


static func set_master_volume_percent(pct: float) -> void:
	var c: float = clampf(pct, 0.0, 100.0)
	if c <= 0.5:
		AudioServer.set_bus_mute(0, true)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(c / 100.0))


static func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func toggle_fullscreen() -> bool:
	var now_fs: bool = not is_fullscreen()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if now_fs else DisplayServer.WINDOW_MODE_WINDOWED)
	return now_fs
