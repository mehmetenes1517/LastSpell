class_name WarriorTimerBar
extends Control
## Ekranın orta altındaki mor Yozlaşma / Savaşçı (Overn) süre barı.
## Yalnızca Savaşçı dışarıdayken VEYA yozlaşma (karanlık) Büyücüde azalırken görünür;
## yozlaşma 0'a indiğinde Büyücü formunda tamamen gizlenir.

const ICON_CORRUPTION: Texture2D = preload("res://Assets/HUD/icon_corruption_16x16.png")
const ICON_RELIC_WARD: Texture2D = preload("res://Assets/Pickups/relic_ward_16x16.png")
const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

const COL_OUTLINE: Color = Color(0.03, 0.015, 0.05, 0.98)
const COL_TRACK: Color = Color(0.075, 0.03, 0.115, 0.94)
const COL_IRON_HI: Color = Color(0.36, 0.31, 0.48, 0.95)
const COL_IRON_LO: Color = Color(0.16, 0.12, 0.24, 0.96)

## Overdrive başlangıç eşiği: darkness >= 0.55 => kalan oran <= 0.45
const OVERDRIVE_REMAIN_MARK: float = 0.45

var remaining_ratio: float = 1.0
var seconds_left: float = 8.0
var is_overdrive: bool = false
var is_recovering: bool = false
var is_locked: bool = false

var _active: bool = false
var _vis: float = 0.0
var _enter_flash: float = 0.0
var _t: float = 0.0
var has_corruption_relic: bool = false
var _relic_flash: float = 0.0
var _relic_peek_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = false
	custom_minimum_size = Vector2(168, 28)
	visible = false
	modulate.a = 0.0


func set_corruption_relic(active: bool, animate: bool = true) -> void:
	if active and not has_corruption_relic and animate:
		_relic_flash = 1.0
		_relic_peek_timer = 3.5
		visible = true
	has_corruption_relic = active
	queue_redraw()


func is_peeking() -> bool:
	return _relic_peek_timer > 0.0


func set_warrior_active(active: bool, instant: bool = false) -> void:
	if _active == active and not instant:
		return
	var was_active: bool = _active
	_active = active
	if instant:
		_vis = 1.0 if active else 0.0
		visible = active
		modulate.a = _vis
		queue_redraw()
		return
	if active:
		visible = true
		if not was_active:
			_enter_flash = 1.0
		queue_redraw()


func set_time_state(p_remaining_ratio: float, p_seconds_left: float, p_overdrive: bool, p_recovering: bool = false, p_locked: bool = false) -> void:
	remaining_ratio = clampf(p_remaining_ratio, 0.0, 1.0)
	seconds_left = maxf(p_seconds_left, 0.0)
	is_overdrive = p_overdrive
	is_recovering = p_recovering
	is_locked = p_locked
	if visible:
		queue_redraw()


func _process(delta: float) -> void:
	if _relic_peek_timer > 0.0:
		_relic_peek_timer = maxf(_relic_peek_timer - delta, 0.0)
	if _relic_flash > 0.0:
		_relic_flash = maxf(_relic_flash - delta * 2.5, 0.0)
	if not _active and _relic_peek_timer <= 0.0 and _vis <= 0.001:
		if visible:
			visible = false
			modulate.a = 0.0
		return

	_t += delta
	if _active or _relic_peek_timer > 0.0:
		_vis = minf(_vis + delta * 7.5, 1.0)
	else:
		_vis = maxf(_vis - delta * 7.0, 0.0)
		if _vis <= 0.001:
			_vis = 0.0
			visible = false
			modulate.a = 0.0
			return

	if _enter_flash > 0.0:
		_enter_flash = maxf(_enter_flash - delta * 4.2, 0.0)

	modulate.a = _vis
	queue_redraw()


func _draw() -> void:
	if _vis <= 0.001:
		return

	var ease_vis: float = 1.0 - (1.0 - _vis) * (1.0 - _vis)
	var slide_y: float = roundf((1.0 - ease_vis) * 8.0)

	var critical: bool = (not is_recovering) and remaining_ratio <= 0.24
	var shake: Vector2 = Vector2.ZERO
	if critical and _active:
		var amp: float = lerpf(0.6, 1.5, clampf((0.24 - remaining_ratio) / 0.24, 0.0, 1.0))
		shake = Vector2(roundf(sin(_t * 58.0) * amp), roundf(cos(_t * 47.0) * amp * 0.5))

	var base: Vector2 = Vector2(0.0, slide_y) + shake
	var pulse_speed: float = 14.0 if critical else (9.0 if (is_overdrive or is_locked) else 4.0)
	var pulse: float = 0.5 + 0.5 * sin(_t * pulse_speed)

	# --- 1. ÜST MİNİ BAŞLIK ---
	var title_txt: String = "OVERN"
	var title_col: Color = Color(0.84, 0.68, 1.0, 0.95)
	if is_recovering:
		if is_locked:
			title_txt = "LOCKED"
			title_col = Color(1.0, 0.42 + 0.20 * pulse, 0.60, 0.98)
		else:
			title_txt = "RECOVERING"
			title_col = Color(0.72, 0.64, 0.96, 0.90)
	elif critical:
		title_txt = "RETURN!"
		title_col = Color(1.0, 0.38 + 0.24 * pulse, 0.56 + 0.18 * pulse, 1.0)
	elif is_overdrive:
		title_txt = "OVERDRIVE"
		title_col = Color(0.98, 0.48 + 0.22 * pulse, 0.94, 1.0)

	_draw_outlined_text(title_txt, base + Vector2(21.0, 9.0), 8, title_col)

	var sec_txt: String = "%.1fs" % seconds_left
	var sec_w: float = FONT_MAIN.get_string_size(sec_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var sec_col: Color = Color(0.94, 0.84, 1.0, 0.98)
	if is_recovering:
		sec_col = Color(1.0, 0.62, 0.74, 0.95) if is_locked else Color(0.82, 0.76, 0.98, 0.90)
	elif critical:
		sec_col = Color(1.0, 0.42 + 0.25 * pulse, 0.54, 1.0)
	elif is_overdrive:
		sec_col = Color(1.0, 0.72, 0.96, 1.0)
	_draw_outlined_text(sec_txt, base + Vector2(162.0 - sec_w, 9.0), 9, sec_col)

	# --- 2. BAR ARKA PARILTISI VE DEMİR ÇERÇEVE ---
	var bar_outer: Rect2 = Rect2(base + Vector2(19.0, 12.0), Vector2(145.0, 12.0))
	var bar_inner: Rect2 = Rect2(base + Vector2(21.0, 14.0), Vector2(141.0, 8.0))

	var glow_col: Color = Color(0.68, 0.18, 0.95, 0.20 + 0.12 * pulse + _enter_flash * 0.28)
	if is_recovering:
		glow_col = Color(0.86, 0.20, 0.46, 0.22 + 0.12 * pulse) if is_locked else Color(0.46, 0.24, 0.82, 0.14 + 0.06 * pulse)
	elif critical:
		glow_col = Color(0.95, 0.16, 0.48, 0.28 + 0.20 * pulse)
	elif is_overdrive:
		glow_col = Color(0.86, 0.20, 0.88, 0.26 + 0.14 * pulse)
	draw_rect(Rect2(bar_outer.position - Vector2(2, 1), bar_outer.size + Vector2(4, 3)), glow_col)
	draw_rect(Rect2(bar_outer.position + Vector2(0, 2), bar_outer.size), Color(0.0, 0.0, 0.0, 0.52))

	draw_rect(bar_outer, Color(0.11, 0.08, 0.16, 0.96))
	draw_rect(bar_inner, COL_TRACK)

	# --- 3. MOR SÜRE / İYİLEŞME DOLGUSU ---
	var fill_w: float = roundf(bar_inner.size.x * remaining_ratio)
	if fill_w > 0.0:
		var fx: float = bar_inner.position.x
		var fy: float = bar_inner.position.y

		var c_hi: Color = Color(0.86, 0.58, 1.0, 1.0)
		var c_up: Color = Color(0.62, 0.23, 0.94, 1.0)
		var c_mid: Color = Color(0.46, 0.13, 0.78, 1.0)
		var c_lo: Color = Color(0.27, 0.06, 0.48, 1.0)

		if is_recovering:
			if is_locked:
				c_hi = Color(0.96, 0.48, 0.72, 1.0)
				c_up = Color(0.76, 0.18, 0.46, 1.0)
				c_mid = Color(0.54, 0.10, 0.34, 1.0)
				c_lo = Color(0.32, 0.05, 0.20, 1.0)
			else:
				c_hi = Color(0.74, 0.62, 0.98, 1.0)
				c_up = Color(0.48, 0.28, 0.82, 1.0)
				c_mid = Color(0.34, 0.18, 0.64, 1.0)
				c_lo = Color(0.20, 0.09, 0.40, 1.0)
		elif critical:
			c_hi = Color(1.0, 0.58 + 0.22 * pulse, 0.84, 1.0)
			c_up = Color(0.92, 0.18 + 0.12 * pulse, 0.56, 1.0)
			c_mid = Color(0.72, 0.10, 0.42, 1.0)
			c_lo = Color(0.42, 0.04, 0.24, 1.0)
		elif is_overdrive:
			c_hi = Color(1.0, 0.62, 0.96, 1.0)
			c_up = Color(0.82, 0.20, 0.84, 1.0)
			c_mid = Color(0.62, 0.11, 0.68, 1.0)
			c_lo = Color(0.36, 0.05, 0.42, 1.0)

		draw_rect(Rect2(fx, fy, fill_w, 1.0), c_hi)
		draw_rect(Rect2(fx, fy + 1.0, fill_w, 3.0), c_up)
		draw_rect(Rect2(fx, fy + 4.0, fill_w, 3.0), c_mid)
		draw_rect(Rect2(fx, fy + 7.0, fill_w, 1.0), c_lo)

		var scroll_dir: float = -14.0 if is_recovering else 22.0
		var scroll: float = fposmod(_t * scroll_dir, 10.0)
		var sx: float = fx - scroll
		while sx < fx + fill_w:
			var band_x: float = maxf(sx, fx)
			var band_r: float = minf(sx + 3.0, fx + fill_w)
			if band_r > band_x:
				draw_rect(Rect2(band_x, fy + 1.0, band_r - band_x, 2.0), Color(1.0, 0.85, 1.0, 0.14))
			var band_x2: float = maxf(sx - 2.0, fx)
			var band_r2: float = minf(sx + 1.0, fx + fill_w)
			if band_r2 > band_x2:
				draw_rect(Rect2(band_x2, fy + 3.0, band_r2 - band_x2, 3.0), Color(1.0, 0.80, 1.0, 0.10))
			sx += 10.0

		if fill_w >= 2.0 and fill_w < bar_inner.size.x:
			draw_rect(Rect2(fx + fill_w - 2.0, fy, 1.0, bar_inner.size.y), Color(0.95, 0.72, 1.0, 0.70))
			draw_rect(Rect2(fx + fill_w - 1.0, fy, 1.0, bar_inner.size.y), Color(1.0, 0.94, 1.0, 0.94))

	var mark_x: float = bar_inner.position.x + roundf(bar_inner.size.x * OVERDRIVE_REMAIN_MARK)
	draw_rect(Rect2(mark_x, bar_inner.position.y - 1.0, 1.0, bar_inner.size.y + 2.0), Color(0.96, 0.68, 1.0, 0.55))

	if _enter_flash > 0.01:
		draw_rect(bar_inner, Color(0.95, 0.76, 1.0, _enter_flash * 0.50))

	draw_rect(bar_outer, COL_OUTLINE, false, 1.0)
	draw_rect(Rect2(bar_outer.position + Vector2(1, 1), Vector2(bar_outer.size.x - 2, 1)), COL_IRON_HI)
	draw_rect(Rect2(bar_outer.position + Vector2(1, bar_outer.size.y - 2), Vector2(bar_outer.size.x - 2, 1)), COL_IRON_LO)
	var gem_col: Color = Color(1.0, 0.45, 0.78, 1.0) if (is_overdrive or critical or is_locked) else Color(0.80, 0.40, 1.0, 1.0)
	draw_rect(Rect2(bar_outer.position + Vector2(1.0, 4.0), Vector2(1.0, 4.0)), gem_col)
	draw_rect(Rect2(bar_outer.end - Vector2(2.0, 8.0), Vector2(1.0, 4.0)), gem_col)

	var icon_tint: Color = Color(1.0 + 0.3 * pulse + _enter_flash * 0.4, 0.85 + 0.15 * pulse, 1.0 + 0.2 * pulse, 1.0)
	if is_recovering and not is_locked:
		icon_tint = Color(0.82, 0.78, 1.0, 0.92)
	elif critical or is_locked:
		icon_tint = Color(1.3, 0.55 + 0.25 * pulse, 0.82, 1.0)
	draw_texture_rect(ICON_CORRUPTION, Rect2(base + Vector2(2.0, 11.0), Vector2(14.0, 14.0)), false, icon_tint)

	if has_corruption_relic:
		var sr: Rect2 = Rect2((base + Vector2(167.0, 12.0)).floor(), Vector2(12.0, 12.0))
		draw_rect(Rect2(sr.position + Vector2(1, 1), sr.size), Color(0.0, 0.0, 0.0, 0.45))
		draw_rect(sr, Color(0.055, 0.04, 0.095, 0.94))
		var rim_col: Color = Color(0.76, 0.48, 1.0, 1.0).lerp(Color.WHITE, _relic_flash * 0.7)
		draw_rect(sr, rim_col, false, 1.0)
		if _relic_flash > 0.02:
			draw_rect(Rect2(sr.position + Vector2(1, 1), sr.size - Vector2(2, 2)), Color(0.76, 0.48, 1.0, _relic_flash * 0.45))
		draw_texture_rect(ICON_RELIC_WARD, Rect2(sr.position + Vector2(1.0, 1.0), Vector2(10.0, 10.0)), false, Color.WHITE)


func _draw_outlined_text(txt: String, pos: Vector2, sz: int, col: Color) -> void:
	var p: Vector2 = pos.floor()
	var out: Color = Color(0.03, 0.015, 0.05, col.a)
	draw_string(FONT_MAIN, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
