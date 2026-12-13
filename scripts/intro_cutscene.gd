class_name IntroCutscene
extends Control
## Dark-gothic 4-panel intro cutscene with character portraits, natural dialogue, and voice blips.
## Auto-advances smoothly; SPACE / E / Click finishes or advances, ESC / SKIP jumps straight to WizardHouse.

const NEXT_SCENE: String = "res://scenes/wizard_house.tscn"

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")
const BGM_INTRO: AudioStream = preload("res://Assets/Music/Levels/01_BLUE_PALE_ABYSS.ogg")
const SFX_SOULS_COLLIDE: AudioStream = preload("res://Assets/SFX/Switch/SFX_03_Two_Souls_Collide_C.wav")
const SFX_POSSESSION: AudioStream = preload("res://Assets/SFX/Switch/SFX_01_Dark_Possession_A.wav")

const PORTRAIT_WIZARD: Texture2D = preload("res://Assets/Portraits/portrait_wizard.png")
const PORTRAIT_WARRIOR: Texture2D = preload("res://Assets/Portraits/portrait_warrior.png")

const BLIPS: Dictionary = {
	"wizard": preload("res://Assets/SFX/Dialogue/blip_wizard.wav"),
	"warrior": preload("res://Assets/SFX/Dialogue/blip_warrior.wav"),
	"king": preload("res://Assets/SFX/Dialogue/blip_default.wav"),
}

const TEX_SPIRE: Texture2D = preload("res://Assets/Intro/intro_00_spire.png")
const TEX_THRONE: Texture2D = preload("res://Assets/Intro/intro_01_throne.png")
const TEX_VILLAGE: Texture2D = preload("res://Assets/Intro/intro_02_village.png")
const TEX_BASEMENT: Texture2D = preload("res://Assets/Intro/intro_03_basement.png")

const SPEAKERS: Dictionary = {
	"wizard": {
		"name": "OLD WIZARD",
		"col": Color(0.56, 0.90, 1.0),
		"border": Color(0.36, 0.64, 0.82),
		"pitch": 0.92,
		"cps": 28.0,
	},
	"king": {
		"name": "THE KING",
		"col": Color(0.96, 0.78, 0.42),
		"border": Color(0.76, 0.56, 0.28),
		"pitch": 0.76,
		"cps": 27.0,
	},
	"warrior": {
		"name": "OVERN",
		"col": Color(1.0, 0.38, 0.34),
		"border": Color(0.84, 0.24, 0.24),
		"pitch": 0.82,
		"cps": 25.0,
	},
}

var _beats: Array[Dictionary] = []
var _king_portrait: AtlasTexture

var _art_clip: Control
var _art_prev: TextureRect
var _art_curr: TextureRect
var _flash_rect: ColorRect
var _fade_rect: ColorRect
var _vignette: Control
var _portrait_panel: PanelContainer
var _portrait_style: StyleBoxFlat
var _portrait_rect: TextureRect
var _box_panel: PanelContainer
var _box_style: StyleBoxFlat
var _speaker_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
var _progress_fill: ColorRect
var _skip_btn: Button

var _bgm: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _blip: AudioStreamPlayer

var _idx: int = -1
var _lead_timer: float = 0.0
var _pause_timer: float = 0.0
var _hold_timer: float = 0.0
var _hold_total: float = 2.0
var _beat_elapsed: float = 0.0
var _full_text: String = ""
var _shown_chars: int = 0
var _char_accum: float = 0.0
var _cur_cps: float = 28.0
var _typing: bool = false
var _blip_cd: float = 0.0
var _cur_speaker: String = "wizard"
var _cur_tex: Texture2D = null
var _base_y: float = 0.0
var _pan_dir: float = 0.0
var _shake: float = 0.0
var _t: float = 0.0
var _leaving: bool = false
var _panel_tween: Tween


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Crop The King's golden crowned bust directly from the throne room artwork for his dialogue portrait
	_king_portrait = AtlasTexture.new()
	_king_portrait.atlas = TEX_THRONE
	_king_portrait.region = Rect2(338.0, 44.0, 56.0, 56.0)

	_beats = [
		{
			"tex": TEX_SPIRE,
			"y_off": 0.0,
			"pan": -1.0,
			"speaker": "wizard",
			"lead_in": 0.55,
			"hold_after": 2.0,
			"text": "For centuries I have served the Royal Crown. Plagues, broken aqueducts, sewer drakes... no matter the chore, the King always calls for the Old Wizard.",
		},
		{
			"tex": TEX_THRONE,
			"y_off": -32.0,
			"pan": 0.6,
			"speaker": "king",
			"lead_in": 0.50,
			"hold_after": 2.1,
			"text": "Ah, Old Wizard - I have a grand new honor for you. A forgotten border town in the north needs a caretaker. Leave at once, and do not return.",
		},
		{
			"tex": TEX_VILLAGE,
			"y_off": 0.0,
			"pan": -0.8,
			"speaker": "wizard",
			"lead_in": 0.50,
			"hold_after": 1.9,
			"text": "I thought I would finally have a quiet basement to practice magic in peace. Instead, the whole town lined up at my door from dawn until dusk.",
		},
		{
			"tex": TEX_VILLAGE,
			"y_off": 0.0,
			"pan": -0.6,
			"speaker": "wizard",
			"lead_in": 0.20,
			"hold_after": 1.9,
			"text": "Broken pots, sick goats, torn trousers... I slammed the door shut and went below. Tired as I was, I drew one last spell circle in the dark.",
		},
		{
			"tex": TEX_BASEMENT,
			"y_off": -12.0,
			"pan": 0.0,
			"speaker": "wizard",
			"lead_in": 0.65,
			"hold_after": 1.9,
			"flash": true,
			"shake": 6.5,
			"sfx": SFX_SOULS_COLLIDE,
			"text": "My weary hand slipped. Cold white mist poured down my throat until I collapsed... and when I woke, my body refused to move.",
		},
		{
			"tex": TEX_BASEMENT,
			"y_off": -12.0,
			"pan": 0.0,
			"speaker": "warrior",
			"lead_in": 0.25,
			"hold_after": 2.4,
			"shake": 2.8,
			"sfx": SFX_POSSESSION,
			"text": "Don't bother trying, old man. Your botched spell chained my soul to yours. Open a Hollow rift - gather what we need, or rot bound to me forever.",
		},
	]

	_build_ui()
	_setup_audio()
	_advance_beat()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.075, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Top artwork viewport (480x212 above the 58px portrait dialogue bar)
	_art_clip = Control.new()
	_art_clip.clip_contents = true
	_art_clip.position = Vector2.ZERO
	_art_clip.size = Vector2(480.0, 212.0)
	_art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art_clip)

	_art_prev = _make_art_rect()
	_art_prev.modulate.a = 0.0
	_art_clip.add_child(_art_prev)

	_art_curr = _make_art_rect()
	_art_clip.add_child(_art_curr)

	# Stepped gothic dread vignette over artwork
	_vignette = Control.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.draw.connect(_draw_vignette)
	_art_clip.add_child(_vignette)

	# Bottom gothic bar backdrop (y = 212..270)
	var bar_bg: ColorRect = ColorRect.new()
	bar_bg.color = Color(0.035, 0.038, 0.06, 0.98)
	bar_bg.position = Vector2(0.0, 212.0)
	bar_bg.size = Vector2(480.0, 58.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_bg)

	# Left speaker portrait box (50x50) so who is speaking is unmistakable at a glance
	_portrait_panel = PanelContainer.new()
	_portrait_panel.position = Vector2(8.0, 215.0)
	_portrait_panel.size = Vector2(50.0, 50.0)
	_portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_style = StyleBoxFlat.new()
	_portrait_style.bg_color = Color(0.05, 0.055, 0.085, 1.0)
	_portrait_style.border_color = Color(0.36, 0.64, 0.82, 0.95)
	_portrait_style.set_border_width_all(1)
	_portrait_style.set_corner_radius_all(1)
	_portrait_style.content_margin_left = 1.0
	_portrait_style.content_margin_right = 1.0
	_portrait_style.content_margin_top = 1.0
	_portrait_style.content_margin_bottom = 1.0
	_portrait_panel.add_theme_stylebox_override("panel", _portrait_style)
	add_child(_portrait_panel)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_panel.add_child(_portrait_rect)

	# Right text box (410x50)
	_box_panel = PanelContainer.new()
	_box_panel.position = Vector2(62.0, 215.0)
	_box_panel.size = Vector2(410.0, 50.0)
	_box_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_style = StyleBoxFlat.new()
	_box_style.bg_color = Color(0.06, 0.065, 0.095, 0.96)
	_box_style.border_color = Color(0.36, 0.64, 0.82, 0.95)
	_box_style.set_border_width_all(1)
	_box_style.set_corner_radius_all(1)
	_box_style.content_margin_left = 7.0
	_box_style.content_margin_right = 7.0
	_box_style.content_margin_top = 3.0
	_box_style.content_margin_bottom = 5.0
	_box_panel.add_theme_stylebox_override("panel", _box_style)
	add_child(_box_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_panel.add_child(vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", FONT_MAIN)
	_speaker_lbl.add_theme_font_size_override("font_size", 9)
	_speaker_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_speaker_lbl.add_theme_constant_override("outline_size", 2)
	header.add_child(_speaker_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.text = "[SPACE] NEXT"
	_hint_lbl.add_theme_font_override("font", FONT_MAIN)
	_hint_lbl.add_theme_font_size_override("font_size", 7)
	_hint_lbl.add_theme_color_override("font_color", Color(0.70, 0.74, 0.82, 0.85))
	_hint_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint_lbl.add_theme_constant_override("outline_size", 2)
	header.add_child(_hint_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", FONT_MAIN)
	_body_lbl.add_theme_font_size_override("font_size", 9)
	_body_lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
	_body_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 1.0))
	_body_lbl.add_theme_constant_override("outline_size", 2)
	_body_lbl.add_theme_constant_override("line_spacing", -1)
	vbox.add_child(_body_lbl)

	# Thin hold-progress bar along bottom edge of text box (fills calmly AFTER text finishes)
	var prog_bg: ColorRect = ColorRect.new()
	prog_bg.color = Color(0.14, 0.16, 0.22, 0.80)
	prog_bg.position = Vector2(63.0, 263.0)
	prog_bg.size = Vector2(408.0, 2.0)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prog_bg)

	_progress_fill = ColorRect.new()
	_progress_fill.color = Color(0.56, 0.90, 1.0, 0.85)
	_progress_fill.position = Vector2(63.0, 263.0)
	_progress_fill.size = Vector2(0.0, 2.0)
	_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_progress_fill)

	# Discreet top-right SKIP button
	_skip_btn = Button.new()
	_skip_btn.text = "SKIP [ESC]"
	_skip_btn.position = Vector2(416.0, 6.0)
	_skip_btn.size = Vector2(58.0, 15.0)
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb_n: StyleBoxFlat = StyleBoxFlat.new()
	sb_n.bg_color = Color(0.05, 0.055, 0.09, 0.78)
	sb_n.border_color = Color(0.38, 0.44, 0.56, 0.85)
	sb_n.set_border_width_all(1)
	sb_n.set_corner_radius_all(1)
	var sb_h: StyleBoxFlat = sb_n.duplicate() as StyleBoxFlat
	sb_h.border_color = Color(0.70, 0.94, 1.0, 0.98)
	sb_h.bg_color = Color(0.10, 0.12, 0.18, 0.92)
	_skip_btn.add_theme_stylebox_override("normal", sb_n)
	_skip_btn.add_theme_stylebox_override("hover", sb_h)
	_skip_btn.add_theme_stylebox_override("pressed", sb_h)
	_skip_btn.add_theme_font_override("font", FONT_MAIN)
	_skip_btn.add_theme_font_size_override("font_size", 7)
	_skip_btn.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	_skip_btn.pressed.connect(_finish_intro)
	add_child(_skip_btn)

	# White Hollow mist flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(0.90, 0.97, 1.0, 0.0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# Black fade in/out overlay
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.02, 0.04, 1.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.70)


func _make_art_rect() -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP
	tr.position = Vector2.ZERO
	tr.size = Vector2(480.0, 270.0)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _setup_audio() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_bgm.stream = BGM_INTRO
	_bgm.volume_db = -26.0
	add_child(_bgm)
	_bgm.play()
	var tw: Tween = create_tween()
	tw.tween_property(_bgm, "volume_db", -7.0, 1.4)

	_sfx = AudioStreamPlayer.new()
	_sfx.bus = &"Master"
	_sfx.volume_db = -2.5
	add_child(_sfx)

	_blip = AudioStreamPlayer.new()
	_blip.bus = &"Master"
	_blip.volume_db = -10.0
	add_child(_blip)


func _portrait_for(speaker_id: String) -> Texture2D:
	match speaker_id:
		"king":
			return _king_portrait
		"warrior":
			return PORTRAIT_WARRIOR
		_:
			return PORTRAIT_WIZARD


func _draw_vignette() -> void:
	var w: float = _vignette.size.x
	var h: float = _vignette.size.y
	var dread: float = 1.0 if _idx >= 4 else 0.58
	var rim_col: Color = Color(0.10, 0.02, 0.04, 0.26 * dread) if _cur_speaker == "warrior" else Color(0.02, 0.02, 0.04, 0.24 * dread)
	_vignette.draw_rect(Rect2(0.0, 0.0, w, 6.0), Color(0.02, 0.02, 0.04, 0.50 * dread))
	_vignette.draw_rect(Rect2(0.0, h - 10.0, w, 10.0), Color(0.02, 0.02, 0.04, 0.58))
	_vignette.draw_rect(Rect2(0.0, 0.0, 8.0, h), rim_col)
	_vignette.draw_rect(Rect2(w - 8.0, 0.0, 8.0, h), rim_col)


func _advance_beat() -> void:
	_idx += 1
	if _idx >= _beats.size():
		_finish_intro()
		return

	var b: Dictionary = _beats[_idx]
	_beat_elapsed = 0.0
	_lead_timer = float(b.get("lead_in", 0.5))
	_hold_total = float(b.get("hold_after", 2.0))
	_hold_timer = 0.0
	_pause_timer = 0.0
	_full_text = String(b["text"])
	_shown_chars = 0
	_char_accum = 0.0
	_typing = true
	_cur_speaker = String(b["speaker"])
	_body_lbl.text = ""
	_progress_fill.size.x = 0.0

	var sp: Dictionary = SPEAKERS.get(_cur_speaker, SPEAKERS["wizard"]) as Dictionary
	var sp_col: Color = sp["col"] as Color
	var br_col: Color = sp["border"] as Color
	_cur_cps = float(sp.get("cps", 28.0))
	_speaker_lbl.text = String(sp["name"])
	_speaker_lbl.add_theme_color_override("font_color", sp_col)
	_box_style.border_color = br_col
	_portrait_style.border_color = br_col
	_portrait_rect.texture = _portrait_for(_cur_speaker)
	_progress_fill.color = sp_col

	var next_tex: Texture2D = b["tex"] as Texture2D
	var next_y: float = float(b.get("y_off", 0.0))
	_pan_dir = float(b.get("pan", 0.0))
	if next_tex != _cur_tex:
		_art_prev.texture = _cur_tex
		_art_prev.position = _art_curr.position
		_art_prev.modulate.a = 1.0 if _cur_tex != null else 0.0

		_cur_tex = next_tex
		_base_y = next_y
		_art_curr.texture = _cur_tex
		_art_curr.position = Vector2(0.0, _base_y)
		_art_curr.modulate.a = 0.0 if _art_prev.modulate.a > 0.0 else 1.0

		if _panel_tween != null:
			_panel_tween.kill()
		if _art_prev.modulate.a > 0.0:
			var is_flash: bool = bool(b.get("flash", false))
			var xfade: float = 0.16 if is_flash else 0.65
			_panel_tween = create_tween().set_parallel(true)
			_panel_tween.tween_property(_art_curr, "modulate:a", 1.0, xfade)
			_panel_tween.tween_property(_art_prev, "modulate:a", 0.0, xfade)

	if bool(b.get("flash", false)):
		_flash_rect.color.a = 0.94
		var ftw: Tween = create_tween()
		ftw.tween_property(_flash_rect, "color:a", 0.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var sh: float = float(b.get("shake", 0.0))
	if sh > 0.0:
		_shake = maxf(_shake, sh)

	var sfx_stream: AudioStream = b.get("sfx", null) as AudioStream
	if sfx_stream != null and _sfx != null:
		_sfx.stream = sfx_stream
		_sfx.play()

	_vignette.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _leaving:
		return

	_beat_elapsed += delta
	_blip_cd = maxf(_blip_cd - delta, 0.0)

	if _lead_timer > 0.0:
		_lead_timer = maxf(_lead_timer - delta, 0.0)
	elif _typing:
		if _pause_timer > 0.0:
			_pause_timer = maxf(_pause_timer - delta, 0.0)
		else:
			_char_accum += delta * _cur_cps
			while _char_accum >= 1.0 and _shown_chars < _full_text.length():
				_char_accum -= 1.0
				var ch: String = _full_text[_shown_chars]
				_shown_chars += 1
				_body_lbl.text = _full_text.substr(0, _shown_chars)
				if _blip_cd <= 0.0 and ch != " " and ch != "." and ch != "," and ch != "-":
					_play_voice_blip()
					_blip_cd = 0.070
				if ch == "." or ch == "!" or ch == "?" or ch == "-":
					var next_is_dot: bool = ch == "." and _shown_chars < _full_text.length() and _full_text[_shown_chars] == "."
					_pause_timer = 0.09 if next_is_dot else 0.22
					_char_accum = 0.0
					break
				elif ch == ",":
					_pause_timer = 0.11
					_char_accum = 0.0
					break
			if _shown_chars >= _full_text.length():
				_typing = false
	else:
		_hold_timer += delta
		var ratio: float = clampf(_hold_timer / maxf(_hold_total, 0.1), 0.0, 1.0)
		_progress_fill.size.x = roundf(408.0 * ratio)
		if _hold_timer >= _hold_total:
			_advance_beat()
			return

	_hint_lbl.modulate.a = (0.55 + 0.40 * (0.5 + 0.5 * sin(_t * 4.2))) if not _typing else 0.30

	var drift_y: float = roundf(clampf(_beat_elapsed * _pan_dir, -4.0, 4.0))
	if _shake > 0.01:
		_shake = maxf(_shake - delta * 12.0, 0.0)
		var ox: float = roundf(randf_range(-_shake, _shake))
		var oy: float = roundf(randf_range(-_shake, _shake))
		_art_curr.position = Vector2(ox, _base_y + drift_y + oy)
	else:
		_art_curr.position = Vector2(0.0, _base_y + drift_y)


func _play_voice_blip() -> void:
	if _blip == null:
		return
	var stream: AudioStream = BLIPS.get(_cur_speaker, BLIPS["wizard"]) as AudioStream
	if stream == null:
		return
	var sp: Dictionary = SPEAKERS.get(_cur_speaker, SPEAKERS["wizard"]) as Dictionary
	var base_p: float = float(sp.get("pitch", 1.0))
	_blip.stream = stream
	_blip.pitch_scale = base_p + randf_range(-0.05, 0.05)
	_blip.play()


func _input(event: InputEvent) -> void:
	if _leaving:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish_intro()
			return
		if ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_E:
			get_viewport().set_input_as_handled()
			_on_advance_input()
			return
	elif event is InputEventMouseButton:
		var me: InputEventMouseButton = event as InputEventMouseButton
		if me.pressed and me.button_index == MOUSE_BUTTON_LEFT:
			if _skip_btn != null and _skip_btn.get_global_rect().has_point(me.position):
				return
			get_viewport().set_input_as_handled()
			_on_advance_input()


func _on_advance_input() -> void:
	if _lead_timer > 0.0 or _typing:
		_lead_timer = 0.0
		_pause_timer = 0.0
		_shown_chars = _full_text.length()
		_body_lbl.text = _full_text
		_typing = false
	else:
		_advance_beat()


func _finish_intro() -> void:
	if _leaving:
		return
	_leaving = true
	GameConfig.intro_seen = true
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.55)
	if _bgm != null and _bgm.playing:
		tw.tween_property(_bgm, "volume_db", -34.0, 0.55)
	tw.chain().tween_callback(func() -> void:
		if is_inside_tree():
			get_tree().change_scene_to_file(NEXT_SCENE))
