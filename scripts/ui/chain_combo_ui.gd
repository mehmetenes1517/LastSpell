class_name ChainComboUI
extends Control
## Domino zincir kombo sayacı ("x12 CHAIN").
## Assets/HUD/combo_digits_144x16.png (0-9 + x) ve combo_chain_label.png eklendiğinde otomatik piksel sprite kullanır;
## yoksa kalın dış çizgili camgöbeği -> altın piksel kombo yazısı çizer.

const DIGITS_PATH: String = "res://Assets/HUD/combo_digits_132x16.png"
const LABEL_PATH: String = "res://Assets/HUD/combo_chain_label_56x16.png"

var _digits_tex: Texture2D = null
var _label_tex: Texture2D = null

var _count: int = 0
var _is_finale: bool = false
var _hold_timer: float = 0.0
var _pop_t: float = 0.0
var _shake: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -160.0
	offset_top = 74.0
	offset_right = -10.0
	offset_bottom = 132.0
	if ResourceLoader.exists(DIGITS_PATH):
		_digits_tex = load(DIGITS_PATH) as Texture2D
	if ResourceLoader.exists(LABEL_PATH):
		_label_tex = load(LABEL_PATH) as Texture2D


func push_hit(chain_count: int, finale: bool = false) -> void:
	if chain_count < 2:
		return
	_count = chain_count
	_is_finale = finale
	_hold_timer = 1.65 if finale else 1.15
	_pop_t = 1.0
	_shake = 5.5 if finale else minf(1.8 + float(chain_count) * 0.25, 4.5)
	visible = true
	queue_redraw()


func clear_combo() -> void:
	_count = 0
	_hold_timer = 0.0
	visible = false


func _process(delta: float) -> void:
	if _hold_timer <= 0.0:
		if visible:
			visible = false
		return
	_hold_timer = maxf(_hold_timer - delta, 0.0)
	_pop_t = maxf(_pop_t - delta * 4.8, 0.0)
	_shake = maxf(_shake - delta * 18.0, 0.0)
	queue_redraw()


func _draw() -> void:
	if _count < 2 or _hold_timer <= 0.0:
		return
	var alpha: float = clampf(_hold_timer / 0.35, 0.0, 1.0)
	var punch: float = 1.0 + _pop_t * _pop_t * (0.55 if _is_finale else 0.34)
	var jitter: Vector2 = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	var center: Vector2 = Vector2(size.x * 0.56, 22.0) + jitter

	var is_big: bool = _is_finale or _count >= 5
	var main_col: Color = Color(1.0, 0.92, 0.42, alpha) if is_big else Color(0.55, 0.98, 1.0, alpha)
	var out_col: Color = Color(0.04, 0.05, 0.08, alpha)

	draw_set_transform(center, randf_range(-0.04, 0.04) * _pop_t, Vector2.ONE * punch)

	if _digits_tex != null:
		_draw_sprite_combo(alpha, is_big)
	else:
		var font: Font = ThemeDB.fallback_font
		var num_str: String = "x%d" % _count
		var num_sz: int = 20 if is_big else 16
		var tw: float = font.get_string_size(num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, num_sz).x
		var p_num: Vector2 = Vector2(-tw * 0.5, 4.0)
		for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5), Vector2(-1, -1), Vector2(1, 1)]:
			draw_string(font, p_num + off, num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, num_sz, out_col)
		draw_string(font, p_num, num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, num_sz, main_col)

		var lbl: String = "CHAIN!" if _is_finale else "CHAIN"
		var lbl_sz: int = 8
		var lw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz).x
		var p_lbl: Vector2 = Vector2(-lw * 0.5, 16.0)
		var lbl_col: Color = Color(1.0, 1.0, 1.0, alpha) if is_big else Color(0.82, 0.98, 1.0, alpha)
		for off: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_string(font, p_lbl + off, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz, out_col)
		draw_string(font, p_lbl, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz, lbl_col)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sprite_combo(alpha: float, is_big: bool) -> void:
	# combo_digits_132x16.png: 11 karakter ("0123456789x" -> her biri 12x16px)
	var txt: String = "x%d" % _count
	var glyph_w: float = float(_digits_tex.get_width()) / 11.0
	var glyph_h: float = float(_digits_tex.get_height())
	var scale_num: float = 1.25 if is_big else 1.05
	var draw_w: float = glyph_w * scale_num
	var draw_h: float = glyph_h * scale_num
	var total_w: float = draw_w * float(txt.length())
	var x0: float = -total_w * 0.5
	var tint: Color = Color(1.0, 0.95, 0.72, alpha) if is_big else Color(0.95, 1.0, 1.0, alpha)
	for i: int in txt.length():
		var ch: String = txt[i]
		var idx: int = 10 if ch == "x" else int(ch)
		var src: Rect2 = Rect2(float(idx) * glyph_w, 0.0, glyph_w, glyph_h)
		draw_texture_rect_region(_digits_tex, Rect2(x0 + float(i) * draw_w, -draw_h * 0.6, draw_w, draw_h), src, tint)
	if _label_tex != null:
		var lw: float = float(_label_tex.get_width())
		var lh: float = float(_label_tex.get_height())
		draw_texture_rect(_label_tex, Rect2(-lw * 0.5, draw_h * 0.42, lw, lh), false, Color(1, 1, 1, alpha))
