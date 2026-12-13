class_name TutorialHUD
extends CanvasLayer
## Zero-clutter Single-Spotlight tutorial HUD:
## - Discreet top-right SKIP button (no progress dots, no top whisper bars competing with world cues)
## - Optional pointer aimed strictly at the purple Overn timer bar during Recall
## - Brief celebratory stamp ONLY during empty register beats.

signal skip_requested()
signal paused_tick(delta: float)

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

var _canvas: _SpotlightCanvas
var _skip_btn: Button

var show_timer_callout: bool = false
var timer_callout_text: String = "[SPACE] RECALL BEFORE 0.0s"
var _timer_vis: float = 0.0

var screen_note_text: String = ""
var screen_note_col: Color = Color(0.45, 0.96, 1.0)
var _note_vis: float = 0.0

var show_grimoire_callout: bool = false
var grimoire_callout_text: String = "[TAB] OPEN GRIMOIRE"
var _grimoire_vis: float = 0.0

var _stamp_text: String = ""
var _stamp_col: Color = Color(1.0, 0.92, 0.48)
var _stamp_timer: float = 0.0
var _stamp_max: float = 1.4


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _SpotlightCanvas.new()
	_canvas.hud = self
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP"
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 0.0
	_skip_btn.anchor_bottom = 0.0
	_skip_btn.offset_left = -44.0
	_skip_btn.offset_top = 6.0
	_skip_btn.offset_right = -6.0
	_skip_btn.offset_bottom = 21.0
	_skip_btn.modulate.a = 0.65
	HorrorUI.style_text_button(_skip_btn, 8, Color(0.84, 0.80, 0.78))
	_skip_btn.mouse_entered.connect(func() -> void: _skip_btn.modulate.a = 1.0)
	_skip_btn.mouse_exited.connect(func() -> void: _skip_btn.modulate.a = 0.65)
	_skip_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.95)
		skip_requested.emit())
	add_child(_skip_btn)


func set_timer_callout(active: bool, txt: String = "[SPACE] RECALL BEFORE 0.0s") -> void:
	show_timer_callout = active
	timer_callout_text = txt


func set_screen_note(txt: String, col: Color = Color(0.45, 0.96, 1.0)) -> void:
	screen_note_text = txt
	screen_note_col = col


func clear_screen_note() -> void:
	screen_note_text = ""


func set_grimoire_callout(active: bool, txt: String = "[TAB] OPEN GRIMOIRE") -> void:
	show_grimoire_callout = active
	grimoire_callout_text = txt


func show_stamp(title: String, col: Color, duration: float = 1.35) -> void:
	_stamp_text = title
	_stamp_col = col
	_stamp_max = maxf(duration, 0.35)
	_stamp_timer = _stamp_max


func _process(delta: float) -> void:
	var target_t: float = 1.0 if show_timer_callout else 0.0
	_timer_vis = move_toward(_timer_vis, target_t, delta * 5.0)
	var target_n: float = 1.0 if screen_note_text != "" else 0.0
	_note_vis = move_toward(_note_vis, target_n, delta * 6.0)
	var target_g: float = 1.0 if show_grimoire_callout else 0.0
	_grimoire_vis = move_toward(_grimoire_vis, target_g, delta * 5.5)
	if _stamp_timer > 0.0:
		_stamp_timer = maxf(_stamp_timer - delta, 0.0)
	if get_tree() != null and get_tree().paused:
		paused_tick.emit(delta)
	if _canvas != null:
		_canvas.queue_redraw()


class _SpotlightCanvas extends Control:
	var hud: TutorialHUD
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta

	func _draw() -> void:
		if hud == null:
			return
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var vw: float = size.x
		var vh: float = size.y
		if vw <= 0.0 or vh <= 0.0:
			return
		if hud._note_vis > 0.01 and hud.screen_note_text != "":
			_draw_screen_note(vw)
		if hud._grimoire_vis > 0.01:
			_draw_grimoire_callout(vw, vh)
		if hud._timer_vis > 0.01:
			_draw_timer_callout(vw, vh)
		if hud._stamp_timer > 0.0 and hud._stamp_text != "":
			_draw_stamp(vw)

	func _draw_screen_note(vw: float) -> void:
		var a: float = hud._note_vis
		var txt: String = hud.screen_note_text
		var tw: float = TutorialHUD.FONT_MAIN.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var bw: float = roundf(tw + 16.0)
		var bh: float = 15.0
		var bx: float = roundf((vw - bw) * 0.5)
		var by: float = 5.0 if (get_tree() != null and get_tree().paused) else 10.0
		var rect: Rect2 = Rect2(bx, by, bw, bh)
		var col: Color = Color(hud.screen_note_col.r, hud.screen_note_col.g, hud.screen_note_col.b, a)
		draw_rect(Rect2(rect.position + Vector2(1, 2), rect.size), Color(0.0, 0.0, 0.0, 0.48 * a))
		draw_rect(rect, Color(0.055, 0.06, 0.095, 0.94 * a))
		draw_rect(rect, col, false, 1.0)
		_draw_outlined(txt, Vector2(bx + 8.0, by + 11.0), 9, Color(0.96, 0.99, 1.0, a))

	func _draw_grimoire_callout(vw: float, vh: float) -> void:
		var a: float = hud._grimoire_vis
		var bounce: float = roundf(sin(_t * 7.5) * 2.2)
		var pulse: float = 0.5 + 0.5 * sin(_t * 8.5)
		var txt: String = hud.grimoire_callout_text
		var tw: float = TutorialHUD.FONT_MAIN.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var bw: float = roundf(tw + 14.0)
		var bh: float = 15.0
		var bx: float = roundf(vw - bw - 6.0)
		var by: float = roundf(vh - 44.0 + bounce)
		var rect: Rect2 = Rect2(bx, by, bw, bh)

		var col: Color = Color(1.0, 0.84 + 0.14 * pulse, 0.40, a)
		draw_rect(Rect2(rect.position + Vector2(1, 2), rect.size), Color(0.0, 0.0, 0.0, 0.48 * a))
		draw_rect(rect, Color(0.08, 0.07, 0.04, 0.94 * a))
		draw_rect(rect, col, false, 1.0)
		_draw_outlined(txt, Vector2(bx + 7.0, by + 11.0), 9, Color(1.0, 0.95, 0.78, a))

		var cx: float = roundf(vw - 40.0)
		var ty: float = by + bh + 1.0
		var tri: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 3.5, ty),
			Vector2(cx + 3.5, ty),
			Vector2(cx, ty + 4.0),
		])
		draw_colored_polygon(tri, col)

	func _draw_timer_callout(vw: float, vh: float) -> void:
		var a: float = hud._timer_vis
		var bounce: float = roundf(sin(_t * 7.5) * 2.2)
		var pulse: float = 0.5 + 0.5 * sin(_t * 8.5)
		var txt: String = hud.timer_callout_text
		var tw: float = TutorialHUD.FONT_MAIN.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var bw: float = roundf(tw + 14.0)
		var bh: float = 15.0
		var bx: float = roundf((vw - bw) * 0.5)
		var by: float = roundf(vh - 54.0 + bounce)
		var rect: Rect2 = Rect2(bx, by, bw, bh)

		var col: Color = Color(1.0, 0.42 + 0.24 * pulse, 0.68, a)
		draw_rect(Rect2(rect.position + Vector2(1, 2), rect.size), Color(0.0, 0.0, 0.0, 0.48 * a))
		draw_rect(rect, Color(0.08, 0.04, 0.11, 0.92 * a))
		draw_rect(rect, col, false, 1.0)
		_draw_outlined(txt, Vector2(bx + 7.0, by + 11.0), 9, Color(1.0, 0.90, 0.96, a))

		var cx: float = roundf(vw * 0.5)
		var ty: float = by + bh + 1.0
		var tri: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 3.5, ty),
			Vector2(cx + 3.5, ty),
			Vector2(cx, ty + 4.0),
		])
		draw_colored_polygon(tri, col)

	func _draw_stamp(vw: float) -> void:
		var prog: float = 1.0 - (hud._stamp_timer / maxf(hud._stamp_max, 0.01))
		var alpha: float = clampf(hud._stamp_timer / 0.35, 0.0, 1.0) * clampf(prog * 8.0, 0.0, 1.0)
		var pop: float = 1.0 + maxf(0.0, 1.0 - prog * 5.5) * 0.28
		var y_rise: float = prog * 8.0
		var center: Vector2 = Vector2(vw * 0.5, 34.0 - y_rise)

		draw_set_transform(center, 0.0, Vector2.ONE * pop)
		var tw: float = TutorialHUD.FONT_MAIN.get_string_size(hud._stamp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var c_main: Color = Color(hud._stamp_col.r, hud._stamp_col.g, hud._stamp_col.b, alpha)
		_draw_outlined(hud._stamp_text, Vector2(-tw * 0.5, 0.0), 13, c_main)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_outlined(txt: String, pos: Vector2, sz: int, col: Color) -> void:
		var p: Vector2 = pos.floor()
		var out: Color = Color(0.02, 0.02, 0.04, col.a)
		draw_string(TutorialHUD.FONT_MAIN, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
		draw_string(TutorialHUD.FONT_MAIN, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
		draw_string(TutorialHUD.FONT_MAIN, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
		draw_string(TutorialHUD.FONT_MAIN, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
		draw_string(TutorialHUD.FONT_MAIN, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
