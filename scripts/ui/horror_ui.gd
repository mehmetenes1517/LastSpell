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


static func _bus_idx(bus_name: String) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	return idx if idx >= 0 else 0


static func get_bus_volume_percent(bus_name: String) -> float:
	var idx: int = _bus_idx(bus_name)
	var db: float = AudioServer.get_bus_volume_db(idx)
	if AudioServer.is_bus_mute(idx) or db <= -40.0:
		return 0.0
	return clampf(db_to_linear(db) * 100.0, 0.0, 100.0)


static func set_bus_volume_percent(bus_name: String, pct: float) -> void:
	var idx: int = _bus_idx(bus_name)
	var c: float = clampf(pct, 0.0, 100.0)
	if c <= 0.5:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(c / 100.0))


static func get_master_volume_percent() -> float:
	return get_bus_volume_percent("Master")


static func set_master_volume_percent(pct: float) -> void:
	set_bus_volume_percent("Master", pct)


static func get_music_volume_percent() -> float:
	return get_bus_volume_percent("Music")


static func set_music_volume_percent(pct: float) -> void:
	set_bus_volume_percent("Music", pct)


static func is_music_muted() -> bool:
	var idx: int = _bus_idx("Music")
	return AudioServer.is_bus_mute(idx) or AudioServer.get_bus_volume_db(idx) <= -40.0


static func toggle_music_mute() -> bool:
	var idx: int = _bus_idx("Music")
	var now_muted: bool = not is_music_muted()
	if now_muted:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		if AudioServer.get_bus_volume_db(idx) <= -40.0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(0.75))
	return now_muted


static func _make_slider_grabber(fill_col: Color, rim_col: Color) -> ImageTexture:
	var img: Image = Image.create(7, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in 11:
		for x: int in 7:
			var edge: bool = (x == 0 or x == 6 or y == 0 or y == 10)
			if edge:
				img.set_pixel(x, y, Color(0.05, 0.03, 0.04, 1.0))
			elif x == 1 or x == 5 or y == 1 or y == 9:
				img.set_pixel(x, y, rim_col)
			else:
				img.set_pixel(x, y, fill_col)
	return ImageTexture.create_from_image(img)


static func style_slider(slider: HSlider) -> void:
	slider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = Color(0.08, 0.05, 0.07, 0.96)
	rail.border_color = Color(0.32, 0.22, 0.24, 0.95)
	rail.set_border_width_all(1)
	rail.set_corner_radius_all(1)
	rail.content_margin_top = 3
	rail.content_margin_bottom = 3
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(0.76, 0.20, 0.24, 0.96)
	fill.border_color = Color(0.95, 0.42, 0.38, 0.95)
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(1)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	var fill_hl: StyleBoxFlat = fill.duplicate() as StyleBoxFlat
	fill_hl.bg_color = Color(0.92, 0.28, 0.30, 1.0)
	slider.add_theme_stylebox_override("slider", rail)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hl)
	var g_norm: ImageTexture = _make_slider_grabber(Color(0.88, 0.78, 0.62), Color(0.55, 0.42, 0.30))
	var g_hl: ImageTexture = _make_slider_grabber(Color(1.0, 0.92, 0.74), Color(0.92, 0.32, 0.32))
	slider.add_theme_icon_override("grabber", g_norm)
	slider.add_theme_icon_override("grabber_highlight", g_hl)
	slider.add_theme_icon_override("grabber_disabled", g_norm)


static func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func toggle_fullscreen() -> bool:
	var now_fs: bool = not is_fullscreen()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if now_fs else DisplayServer.WINDOW_MODE_WINDOWED)
	return now_fs
