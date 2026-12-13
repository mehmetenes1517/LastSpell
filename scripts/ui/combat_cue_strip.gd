class_name CombatCueStrip
extends Control
## Ultra-compact 1-line top-center micro-guide for first-time dungeon combat.
## Only appears if the player jumped straight into combat without completing the tutorial
## and disappears permanently the moment they pull off their first domino chain detonation.

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

var player: Player = null
var dialogue_ui_ref: DialogueUI = null
var boss_bar_box_ref: Control = null

var _t: float = 0.0
var _vis: float = 0.0
var _celebrate_timer: float = 0.0
var _text: String = ""
var _accent: Color = Color(0.42, 0.96, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func mark_chain_completed() -> void:
	if GameConfig.first_chain_shown:
		return
	GameConfig.first_chain_shown = true
	if not GameConfig.in_tutorial:
		_celebrate_timer = 1.65
		_text = "CHAIN DETONATED!"
		_accent = Color(1.0, 0.90, 0.42)
		visible = true
		queue_redraw()


func _should_show() -> bool:
	if GameConfig.in_tutorial:
		return false
	if _celebrate_timer > 0.0:
		return true
	if GameConfig.first_chain_shown or GameConfig.tutorial_completed:
		return false
	if player == null or not is_instance_valid(player) or player.is_dead:
		return false
	if dialogue_ui_ref != null and dialogue_ui_ref.is_open:
		return false
	if boss_bar_box_ref != null and boss_bar_box_ref.visible:
		return false
	return player.has_enemies_nearby()


func _process(delta: float) -> void:
	_t += delta
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(_celebrate_timer - delta, 0.0)

	var show_now: bool = _should_show()
	var target: float = 1.0 if show_now else 0.0
	_vis = move_toward(_vis, target, delta * 5.5)

	if _vis <= 0.005:
		visible = false
		return

	visible = true
	if _celebrate_timer <= 0.0 and player != null and player.hollow_skills != null and player.hollow_skills.soul_tether != null:
		var chain_n: int = player.hollow_skills.soul_tether.get_chain_count()
		if player.form == Player.Form.WIZARD:
			if chain_n == 0:
				_text = "[LMB] LINK FOES"
				_accent = Color(0.40, 0.95, 1.0)
			elif chain_n == 1:
				_text = "[LMB] LINK ANOTHER"
				_accent = Color(0.40, 0.95, 1.0)
			else:
				_text = "[SPACE] UNLEASH OVERN!"
				_accent = Color(1.0, 0.36, 0.42)
		else:
			if player.get_warrior_time_left() <= 2.4:
				_text = "[SPACE] RECALL!"
				_accent = Color(1.0, 0.32, 0.50)
			elif chain_n >= 2:
				_text = "[LMB] SLASH TO DETONATE!"
				_accent = Color(1.0, 0.88, 0.38)
			else:
				_text = ""
	queue_redraw()


func _draw() -> void:
	if _vis <= 0.005 or _text == "":
		return
	var a: float = _vis * (clampf(_celebrate_timer / 0.35, 0.0, 1.0) if (_celebrate_timer > 0.0 and _celebrate_timer < 0.35) else 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_t * 7.0)
	var tw: float = FONT_MAIN.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var bw: float = roundf(tw + 18.0)
	var bh: float = 16.0
	var bx: float = roundf((size.x - bw) * 0.5)
	var by: float = roundf(6.0 - (1.0 - _vis) * 8.0)
	var rect: Rect2 = Rect2(bx, by, bw, bh)

	draw_rect(Rect2(rect.position + Vector2(1, 2), rect.size), Color(0.0, 0.0, 0.0, 0.48 * a))
	draw_rect(Rect2(rect.position - Vector2(1, 1), rect.size + Vector2(2, 2)), Color(_accent.r, _accent.g, _accent.b, (0.16 + 0.14 * pulse) * a))
	draw_rect(rect, Color(0.05, 0.055, 0.09, 0.90 * a))
	var rim: Color = _accent.lerp(Color.WHITE, 0.25 * pulse)
	draw_rect(rect, Color(rim.r, rim.g, rim.b, a), false, 1.0)
	draw_rect(Rect2(bx + 1.0, by + 1.0, 2.0, bh - 2.0), Color(rim.r, rim.g, rim.b, a))

	var txt_col: Color = _accent.lerp(Color.WHITE, 0.35 + 0.18 * pulse)
	txt_col.a = a
	var pos: Vector2 = Vector2(bx + 9.0, by + 11.5).floor()
	var out: Color = Color(0.02, 0.02, 0.04, a)
	draw_string(FONT_MAIN, pos + Vector2(-1, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, out)
	draw_string(FONT_MAIN, pos + Vector2(1, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, out)
	draw_string(FONT_MAIN, pos + Vector2(0, -1), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, out)
	draw_string(FONT_MAIN, pos + Vector2(0, 1), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, out)
	draw_string(FONT_MAIN, pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, txt_col)
