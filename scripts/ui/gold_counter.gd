class_name GoldCounter
extends Control
## Demir çerçeveli, piksel sanatlı altın sayacı (gold_digits_sheet.png).
## Sayıyı virgüllü ve "G" son ekiyle çizer (ör. 1,480G), artışta hafif parlama ve +G efekti verir.

const DIGITS_TEX: Texture2D = preload("res://Assets/HUD/gold_digits_sheet.png")
const UNDER_TEX: Texture2D = preload("res://Assets/HUD/bar_under_stamina_96x16.png")
const OVER_TEX: Texture2D = preload("res://Assets/HUD/bar_over_stamina_96x16.png")
const GLYPHS: String = "0123456789,+-G"
const GLYPH_WIDTHS: Array[int] = [6, 4, 6, 6, 6, 6, 6, 6, 6, 6, 3, 6, 6, 6]

var gold: int = 0
var _flash: float = 0.0
var _gain_text: String = ""
var _gain_alpha: float = 0.0
var _gain_y: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(72, 14)


func set_gold(value: int, animate_gain: bool = true) -> void:
	var delta: int = value - gold
	gold = maxi(value, 0)
	if animate_gain and delta > 0:
		_flash = 1.0
		_gain_text = "+%dG" % delta
		_gain_alpha = 1.0
		_gain_y = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 3.5, 0.0)
		dirty = true
	if _gain_alpha > 0.0:
		_gain_alpha = maxf(_gain_alpha - delta * 1.4, 0.0)
		_gain_y -= delta * 12.0
		dirty = true
	if dirty:
		queue_redraw()


func _format_gold(val: int) -> String:
	var s: String = str(val)
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out + "G"


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_texture_rect(UNDER_TEX, rect, false)
	draw_texture_rect(OVER_TEX, rect, false)

	var text: String = _format_gold(gold)
	var tint: Color = Color(1.0 + 0.5 * _flash, 1.0 + 0.45 * _flash, 1.0 + 0.15 * _flash, 1.0)
	var x: float = 8.0
	var y: float = floorf((size.y - 8.0) * 0.5)
	_draw_pixel_text(text, Vector2(x, y), tint)

	if _gain_alpha > 0.0 and _gain_text != "":
		var ga: float = clampf(_gain_alpha, 0.0, 1.0)
		_draw_pixel_text(_gain_text, Vector2(size.x + 4.0, y + _gain_y), Color(1.0, 0.95, 0.7, ga))


func _draw_pixel_text(text: String, pos: Vector2, tint: Color) -> void:
	var cx: float = pos.x
	for i: int in text.length():
		var idx: int = GLYPHS.find(text[i])
		if idx < 0:
			cx += 4.0
			continue
		var w: int = GLYPH_WIDTHS[idx]
		var src: Rect2 = Rect2(idx * 8, 0, w, 8)
		draw_texture_rect_region(DIGITS_TEX, Rect2(cx, pos.y, w, 8), src, tint)
		cx += float(w) + 1.0
