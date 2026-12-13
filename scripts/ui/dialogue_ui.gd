class_name DialogueUI
extends Control
## Ekranın altında yer alan, sol tarafta detaylı pixel-art karakter portresi ve
## sağ tarafta daktilo efektli + harf başına bip sesli metin paneli sunan diyalog sistemi.

signal dialogue_started()
signal line_started(index: int)
signal dialogue_finished()

const PORTRAITS: Dictionary = {
	"wizard": preload("res://Assets/Portraits/portrait_wizard.png"),
	"mage": preload("res://Assets/Portraits/portrait_wizard.png"),
	"warrior": preload("res://Assets/Portraits/portrait_warrior.png"),
	"overn": preload("res://Assets/Portraits/portrait_warrior.png"),
	"merchant": preload("res://Assets/Portraits/portrait_merchant.png"),
	"town_merchant": preload("res://Assets/Portraits/portrait_town_merchant.png"),
	"villager": preload("res://Assets/Portraits/portrait_villager.png"),
	"elder": preload("res://Assets/Portraits/portrait_villager.png"),
}

const VOICE_BLIPS: Dictionary = {
	"wizard": preload("res://Assets/SFX/Dialogue/blip_wizard.wav"),
	"mage": preload("res://Assets/SFX/Dialogue/blip_wizard.wav"),
	"warrior": preload("res://Assets/SFX/Dialogue/blip_warrior.wav"),
	"overn": preload("res://Assets/SFX/Dialogue/blip_warrior.wav"),
	"merchant": preload("res://Assets/SFX/Dialogue/blip_merchant.wav"),
	"town_merchant": preload("res://Assets/SFX/Dialogue/blip_merchant.wav"),
	"villager": preload("res://Assets/SFX/Dialogue/blip_default.wav"),
	"default": preload("res://Assets/SFX/Dialogue/blip_default.wav"),
}

const SPEAKER_THEMES: Dictionary = {
	"wizard": {"name": Color(0.62, 0.90, 1.0), "border": Color(0.36, 0.62, 0.80)},
	"mage": {"name": Color(0.62, 0.90, 1.0), "border": Color(0.36, 0.62, 0.80)},
	"warrior": {"name": Color(1.0, 0.44, 0.38), "border": Color(0.76, 0.28, 0.26)},
	"overn": {"name": Color(1.0, 0.44, 0.38), "border": Color(0.76, 0.28, 0.26)},
	"merchant": {"name": Color(0.56, 0.96, 0.92), "border": Color(0.38, 0.68, 0.68)},
	"town_merchant": {"name": Color(0.98, 0.80, 0.42), "border": Color(0.74, 0.52, 0.26)},
	"villager": {"name": Color(0.95, 0.80, 0.48), "border": Color(0.68, 0.54, 0.32)},
	"default": {"name": Color(0.92, 0.84, 0.62), "border": Color(0.56, 0.48, 0.34)},
}

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")
const DEFAULT_CHARS_PER_SEC: float = 34.0
const DEFAULT_WALK_AWAY_DIST: float = 56.0

var player: Player
var skill_bar_ref: Control = null
var is_open: bool = false
var was_dismissed: bool = false

var _lines: Array[Dictionary] = []
var _line_index: int = 0
var _plain_text: String = ""
var _char_accum: float = 0.0
var _visible_count: int = 0
var _pause_timer: float = 0.0
var _chars_per_sec: float = DEFAULT_CHARS_PER_SEC
var _typing: bool = false
var _open_guard: float = 0.0
var _close_guard: float = 0.0
var _has_anchor: bool = false
var _anchor_pos: Vector2 = Vector2.ZERO
var _walk_away_dist: float = DEFAULT_WALK_AWAY_DIST
var _prev_skill_bar_visible: bool = true
var _voice_key: String = "default"
var _voice_pitch: float = 1.0
var _prompt_t: float = 0.0
var _talk_bounce: float = 0.0
var _slide_tween: Tween

var _bar_container: Control
var _portrait_frame: PanelContainer
var _portrait_style: StyleBoxFlat
var _portrait_rect: TextureRect
var _text_panel: PanelContainer
var _text_style: StyleBoxFlat
var _name_label: Label
var _page_label: Label
var _divider: ColorRect
var _text_label: RichTextLabel
var _continue_label: Label
var _blip_player: AudioStreamPlayer


## Herhangi bir sahneden tek satırla çok satırlı diyalog başlatmak için statik yardımcı.
static func start(from: Node, lines: Array) -> DialogueUI:
	var ui: DialogueUI = _find_in_tree(from)
	if ui != null:
		ui.start_dialogue(lines)
	return ui


## Tek satırlık hızlı diyalog göstermek için statik yardımcı.
static func say(from: Node, speaker: String, text: String, portrait_id: String = "wizard", voice_id: String = "") -> DialogueUI:
	var v: String = voice_id if voice_id != "" else (portrait_id if portrait_id != "" else "default")
	return start(from, [{
		"speaker": speaker,
		"text": text,
		"portrait": portrait_id,
		"voice": v,
	}])


static func _find_in_tree(from: Node) -> DialogueUI:
	if from == null or from.get_tree() == null:
		return null
	var hud_node: Node = from.get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		return (hud_node as HUD).dialogue_ui
	return null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	if not is_open:
		visible = false


func _ensure_built() -> void:
	if _bar_container != null:
		return
	_blip_player = AudioStreamPlayer.new()
	_blip_player.volume_db = -7.5
	add_child(_blip_player)
	_build_layout()


func bind_player(p: Player, p_skill_bar: Control = null) -> void:
	player = p
	skill_bar_ref = p_skill_bar


func _build_layout() -> void:
	# Ekranın alt ortasına hizalı diyalog şeridi (480x270 viewport'ta 444x70)
	_bar_container = Control.new()
	_bar_container.name = "DialogueBar"
	_bar_container.anchor_left = 0.0
	_bar_container.anchor_right = 1.0
	_bar_container.anchor_top = 1.0
	_bar_container.anchor_bottom = 1.0
	_bar_container.offset_left = 18.0
	_bar_container.offset_right = -18.0
	_bar_container.offset_top = -78.0
	_bar_container.offset_bottom = -8.0
	_bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_container)

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 6)
	_bar_container.add_child(row)

	# --- SOL: Detaylı Pixel-Art Karakter Portresi Çerçevesi ---
	_portrait_frame = PanelContainer.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.custom_minimum_size = Vector2(70, 70)
	_portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.size_flags_vertical = Control.SIZE_FILL
	_portrait_style = _make_gothic_box(Color(0.05, 0.055, 0.08, 0.96), Color(0.56, 0.48, 0.34, 0.96))
	_portrait_frame.add_theme_stylebox_override("panel", _portrait_style)
	row.add_child(_portrait_frame)

	var portrait_margin: MarginContainer = MarginContainer.new()
	portrait_margin.add_theme_constant_override("margin_left", 3)
	portrait_margin.add_theme_constant_override("margin_right", 3)
	portrait_margin.add_theme_constant_override("margin_top", 3)
	portrait_margin.add_theme_constant_override("margin_bottom", 3)
	_portrait_frame.add_child(portrait_margin)

	var portrait_clip: Control = Control.new()
	portrait_clip.clip_contents = true
	portrait_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_margin.add_child(portrait_clip)

	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "Portrait"
	_portrait_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_clip.add_child(_portrait_rect)

	# --- SAĞ: Gotik Font / Metin Paneli ---
	_text_panel = PanelContainer.new()
	_text_panel.name = "TextPanel"
	_text_panel.clip_contents = true
	_text_panel.custom_minimum_size = Vector2(0, 70)
	_text_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_panel.size_flags_vertical = Control.SIZE_FILL
	_text_style = _make_gothic_box(Color(0.058, 0.064, 0.094, 0.95), Color(0.56, 0.48, 0.34, 0.95))
	_text_panel.add_theme_stylebox_override("panel", _text_style)
	row.add_child(_text_panel)

	var text_overlay: Control = Control.new()
	text_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_overlay.clip_contents = true
	_text_panel.add_child(text_overlay)

	var text_margin: MarginContainer = MarginContainer.new()
	text_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_margin.add_theme_constant_override("margin_left", 9)
	text_margin.add_theme_constant_override("margin_right", 9)
	text_margin.add_theme_constant_override("margin_top", 4)
	text_margin.add_theme_constant_override("margin_bottom", 4)
	text_overlay.add_child(text_margin)

	var text_vbox: VBoxContainer = VBoxContainer.new()
	text_vbox.add_theme_constant_override("separation", 2)
	text_margin.add_child(text_vbox)

	# Üst başlık: Konuşmacı adı + sayfa sayacı
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	text_vbox.add_child(header)

	_name_label = Label.new()
	_name_label.name = "SpeakerName"
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_override("font", FONT_MAIN)
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.62))
	_name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 1.0))
	_name_label.add_theme_constant_override("outline_size", 2)
	header.add_child(_name_label)

	_page_label = Label.new()
	_page_label.name = "PageCounter"
	_page_label.add_theme_font_override("font", FONT_MAIN)
	_page_label.add_theme_font_size_override("font_size", 8)
	_page_label.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74, 0.85))
	_page_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_page_label.add_theme_constant_override("outline_size", 2)
	header.add_child(_page_label)

	# İnce gotik ayırıcı çizgi
	_divider = ColorRect.new()
	_divider.custom_minimum_size = Vector2(0, 1)
	_divider.color = Color(0.56, 0.48, 0.34, 0.45)
	text_vbox.add_child(_divider)

	# Daktilo metni (BBCode destekli, Evil Empire fontu, aşağı taşmaz)
	_text_label = RichTextLabel.new()
	_text_label.name = "DialogueText"
	_text_label.bbcode_enabled = true
	_text_label.scroll_active = false
	_text_label.fit_content = false
	_text_label.clip_contents = true
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_label.add_theme_font_override("normal_font", FONT_MAIN)
	_text_label.add_theme_font_override("bold_font", FONT_MAIN)
	_text_label.add_theme_font_override("italics_font", FONT_MAIN)
	_text_label.add_theme_font_size_override("normal_font_size", 10)
	_text_label.add_theme_font_size_override("bold_font_size", 10)
	_text_label.add_theme_font_size_override("italics_font_size", 10)
	_text_label.add_theme_color_override("default_color", Color(0.93, 0.90, 0.82))
	_text_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 1.0))
	_text_label.add_theme_constant_override("outline_size", 2)
	_text_label.add_theme_constant_override("line_separation", 1)
	text_vbox.add_child(_text_label)

	# Sağ alt köşeye sabit devam göstergesi (metin akışını aşağı itmez)
	_continue_label = Label.new()
	_continue_label.name = "ContinueHint"
	_continue_label.anchor_left = 1.0
	_continue_label.anchor_right = 1.0
	_continue_label.anchor_top = 1.0
	_continue_label.anchor_bottom = 1.0
	_continue_label.offset_left = -36.0
	_continue_label.offset_right = -6.0
	_continue_label.offset_top = -12.0
	_continue_label.offset_bottom = -2.0
	_continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_continue_label.add_theme_font_override("font", FONT_MAIN)
	_continue_label.add_theme_font_size_override("font_size", 8)
	_continue_label.add_theme_color_override("font_color", Color(0.86, 0.78, 0.56, 0.95))
	_continue_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_continue_label.add_theme_constant_override("outline_size", 2)
	_continue_label.text = "[E] ▼"
	_continue_label.modulate.a = 0.0
	text_overlay.add_child(_continue_label)


func _make_gothic_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	return sb


func blocks_interact() -> bool:
	return is_open or _close_guard > 0.0


## Diyalog dizisini başlatır.
## Her öğe: {"speaker": String, "text": String, "portrait": String|Texture2D, "voice": String, "name_color": Color, "speed": float}
func start_dialogue(lines: Array) -> void:
	if lines.is_empty():
		return
	_ensure_built()
	_lines.clear()
	for entry: Variant in lines:
		if entry is Dictionary:
			_lines.append(entry as Dictionary)
		elif entry is String:
			_lines.append({"speaker": "", "text": String(entry), "portrait": "wizard", "voice": "wizard"})
	if _lines.is_empty():
		return

	if not is_open:
		if skill_bar_ref != null and is_instance_valid(skill_bar_ref):
			_prev_skill_bar_visible = skill_bar_ref.visible
			skill_bar_ref.visible = false

	was_dismissed = false
	_walk_away_dist = float(_lines[0].get("walk_away_dist", DEFAULT_WALK_AWAY_DIST))
	if player != null and is_instance_valid(player) and _walk_away_dist > 0.0:
		_has_anchor = true
		_anchor_pos = player.global_position
	else:
		_has_anchor = false

	is_open = true
	visible = true
	_open_guard = 0.14
	_line_index = 0
	dialogue_started.emit()
	_show_line(_line_index)

	# Yumuşak alttan kayarak açılış
	if _slide_tween != null:
		_slide_tween.kill()
	_bar_container.modulate.a = 0.0
	_bar_container.offset_top = -72.0
	_bar_container.offset_bottom = -2.0
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.tween_property(_bar_container, "modulate:a", 1.0, 0.14)
	_slide_tween.tween_property(_bar_container, "offset_top", -78.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_bar_container, "offset_bottom", -8.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_dialogue(dismissed: bool = false) -> void:
	if not is_open:
		return
	is_open = false
	was_dismissed = dismissed
	_typing = false
	_has_anchor = false
	_close_guard = 0.15
	if skill_bar_ref != null and is_instance_valid(skill_bar_ref):
		skill_bar_ref.visible = _prev_skill_bar_visible

	if _slide_tween != null:
		_slide_tween.kill()
	# The merchant opens its shop (pausing the tree) right as this closes: the fade must keep
	# running while paused, otherwise the dialogue bar stays stuck on screen behind the shop.
	_slide_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tween.tween_property(_bar_container, "modulate:a", 0.0, 0.11)
	_slide_tween.tween_callback(func() -> void:
		if not is_open:
			visible = false)
	dialogue_finished.emit()


func _show_line(index: int) -> void:
	var item: Dictionary = _lines[index]
	var speaker: String = String(item.get("speaker", ""))
	var raw_text: String = String(item.get("text", ""))
	var portrait_val: Variant = item.get("portrait", "")
	var voice_id: String = String(item.get("voice", "")).to_lower()
	_chars_per_sec = float(item.get("speed", DEFAULT_CHARS_PER_SEC))

	# Portre çözümle (Texture2D veya string kimlik)
	var tex: Texture2D = null
	var theme_key: String = "default"
	if portrait_val is Texture2D:
		tex = portrait_val as Texture2D
	elif portrait_val is String:
		var pid: String = String(portrait_val).to_lower()
		if pid != "" and PORTRAITS.has(pid):
			tex = PORTRAITS[pid] as Texture2D
			theme_key = pid

	if voice_id == "":
		voice_id = theme_key if VOICE_BLIPS.has(theme_key) else "default"
	_voice_key = voice_id if VOICE_BLIPS.has(voice_id) else "default"
	_voice_pitch = float(item.get("pitch", 1.0))

	_portrait_frame.visible = tex != null
	if tex != null:
		_portrait_rect.texture = tex
		_portrait_rect.position = Vector2.ZERO

	# Konuşmacı renk teması
	var theme: Dictionary = SPEAKER_THEMES.get(theme_key, SPEAKER_THEMES["default"]) as Dictionary
	var name_col: Color = item.get("name_color", theme["name"]) as Color
	var border_col: Color = item.get("border_color", theme["border"]) as Color
	_portrait_style.border_color = border_col
	_text_style.border_color = border_col
	_divider.color = Color(border_col.r, border_col.g, border_col.b, 0.45)

	_name_label.visible = speaker != ""
	_divider.visible = speaker != ""
	_name_label.text = speaker
	_name_label.add_theme_color_override("font_color", name_col)

	if _lines.size() > 1:
		_page_label.visible = true
		_page_label.text = "%d/%d" % [index + 1, _lines.size()]
	else:
		_page_label.visible = false

	_text_label.text = raw_text
	_plain_text = _text_label.get_parsed_text()
	_visible_count = 0
	_char_accum = 0.0
	_pause_timer = 0.0
	_text_label.visible_characters = 0
	_typing = _plain_text.length() > 0
	_continue_label.modulate.a = 0.0
	_continue_label.text = "[E] ▼" if index < _lines.size() - 1 else "[E] ■"
	line_started.emit(index)


func _process(delta: float) -> void:
	if _close_guard > 0.0:
		_close_guard = maxf(_close_guard - delta, 0.0)
	if not is_open:
		return
	_open_guard = maxf(_open_guard - delta, 0.0)
	_prompt_t += delta

	# Oyuncu yürüyerek uzaklaşınca diyalog kendiliğinden kapanır
	if _has_anchor and _walk_away_dist > 0.0 and player != null and is_instance_valid(player):
		if player.global_position.distance_to(_anchor_pos) > _walk_away_dist:
			close_dialogue(true)
			return

	# Portre konuşma zıplaması yumuşakça sıfırlanır
	if _talk_bounce > 0.0:
		_talk_bounce = maxf(_talk_bounce - delta * 14.0, 0.0)
		_portrait_rect.position.y = -roundf(_talk_bounce)
	else:
		_portrait_rect.position.y = 0.0

	if _typing:
		if _pause_timer > 0.0:
			_pause_timer -= delta
			return
		_char_accum += delta * _chars_per_sec
		while _char_accum >= 1.0 and _typing:
			_char_accum -= 1.0
			_reveal_next_char()
	else:
		_continue_label.modulate.a = 0.55 + 0.45 * sin(_prompt_t * 6.5)


func _reveal_next_char() -> void:
	if _visible_count >= _plain_text.length():
		_finish_current_line()
		return
	var ch: String = _plain_text.substr(_visible_count, 1)
	_visible_count += 1
	_text_label.visible_characters = _visible_count

	# Boşluk dışındaki harflerde bip sesi çal + portreyi hafifçe kıpırdat
	if ch != " " and ch != "\n" and ch != "\t":
		if ch != "." and ch != "," and ch != ";" and ch != ":" and ch != "-":
			_play_voice_blip()
			_talk_bounce = 1.2
		if ch == "." or ch == "!" or ch == "?":
			_pause_timer = 0.16
		elif ch == "," or ch == ";" or ch == ":":
			_pause_timer = 0.08

	if _visible_count >= _plain_text.length():
		_finish_current_line()


func _finish_current_line() -> void:
	_typing = false
	_visible_count = _plain_text.length()
	_text_label.visible_characters = -1
	_prompt_t = 0.0


func _play_voice_blip() -> void:
	if _blip_player == null:
		return
	var stream: AudioStream = VOICE_BLIPS.get(_voice_key, VOICE_BLIPS["default"]) as AudioStream
	if stream == null:
		return
	_blip_player.stream = stream
	_blip_player.pitch_scale = _voice_pitch * randf_range(0.94, 1.07)
	_blip_player.play()


func _advance_or_skip() -> void:
	if _open_guard > 0.0:
		return
	if _typing:
		_finish_current_line()
		return
	_line_index += 1
	if _line_index < _lines.size():
		_show_line(_line_index)
	else:
		close_dialogue()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				close_dialogue(true)
				return
			if kev.keycode == KEY_E or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				_advance_or_skip()
				return
	elif event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			if _bar_container != null and _bar_container.get_global_rect().has_point(mev.position):
				get_viewport().set_input_as_handled()
				_advance_or_skip()
				return
