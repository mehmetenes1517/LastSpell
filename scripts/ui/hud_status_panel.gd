class_name HudStatusPanel
extends Control
## Sol üst minimal HUD:
## - Can Barı her zaman görünür (Büyücüde mavi, Savaşçıda kırmızı çerçeve).
## - Stamina / Enerji barı yalnızca savaşta görünür.
## - Savaş dışındayken Soul sayacı 7/24 görünür (Ruh Küresi [C] için).
## - Altın / Shard / Soul / Core toplandığında (savaşta veya sonrasında) aşağı doğru
##   açılan bildirim şeritleri olarak eklenen miktarı gösterir ve kaybolur.

const ICON_HP: Texture2D = preload("res://Assets/HUD/icon_health_16x16.png")
const ICON_STA: Texture2D = preload("res://Assets/HUD/icon_stamina_16x16.png")
const ICON_GOLD: Texture2D = preload("res://Assets/HUD/icon_gold_16x16.png")
const SHARD_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_shard_sheet_64x16.png")
const SOUL_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_soul_sheet_64x16.png")
const CORE_SHEET: Texture2D = preload("res://Assets/Pickups/unsevered_core_sheet_96x24.png")
const ICON_RELIC_HP: Texture2D = preload("res://Assets/Pickups/relic_vitality_16x16.png")
const ICON_RELIC_STA: Texture2D = preload("res://Assets/Pickups/relic_vigor_16x16.png")
const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

const COL_OUTLINE: Color = Color(0.03, 0.03, 0.05, 0.96)
const COL_BG: Color = Color(0.055, 0.06, 0.09, 0.80)
const COL_IRON_HI: Color = Color(0.32, 0.36, 0.46, 0.92)
const COL_IRON_LO: Color = Color(0.14, 0.16, 0.22, 0.95)
const COL_RIVET: Color = Color(0.76, 0.62, 0.34, 0.95)

const COL_WIZ_BLUE: Color = Color(0.24, 0.72, 1.0, 1.0)
const COL_WIZ_BLUE_HI: Color = Color(0.62, 0.90, 1.0, 1.0)
const COL_WAR_RED: Color = Color(0.95, 0.20, 0.24, 1.0)
const COL_WAR_RED_HI: Color = Color(1.0, 0.56, 0.52, 1.0)

const TOAST_HOLD: float = 2.4
const TOAST_FADE: float = 0.45

var hp: float = 6.0
var max_hp: float = 6.0
var _hp_trail: float = 6.0
var _hp_trail_hold: float = 0.0

var stamina: float = 40.0
var max_stamina: float = 40.0
var _sta_trail: float = 40.0
var _in_combat: bool = false
var _stamina_vis: float = 0.0
var _soul_badge_vis: float = 1.0

var gold: int = 0
var shards: int = 0
var souls: int = 0
var cores: int = 0

var is_warrior: bool = false
var is_overdrive: bool = false
var is_locked: bool = false
var lock_ratio: float = 0.0

var _t: float = 0.0
var _hurt_flash: float = 0.0
var _form_flash: float = 0.0
var _reject_flash: float = 0.0
var _soul_flash: float = 0.0

var has_health_relic: bool = false
var has_stamina_relic: bool = false
var _hp_relic_flash: float = 0.0
var _sta_relic_flash: float = 0.0
var _sta_peek_timer: float = 0.0

## Aşağı doğru sıralanan envanter ekleme bildirimleri:
## { "kind": String, "amount": int, "total": int, "timer": float, "enter": float, "flash": float }
var _toasts: Array[Dictionary] = []

var _shard_tex: AtlasTexture
var _soul_tex: AtlasTexture
var _core_tex: AtlasTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = false
	custom_minimum_size = Vector2(122, 20)
	size = Vector2(122, 20)

	_shard_tex = AtlasTexture.new()
	_shard_tex.atlas = SHARD_SHEET
	_shard_tex.region = Rect2(0, 0, 16, 12)

	_soul_tex = AtlasTexture.new()
	_soul_tex.atlas = SOUL_SHEET
	_soul_tex.region = Rect2(0, 0, 16, 12)

	_core_tex = AtlasTexture.new()
	_core_tex.atlas = CORE_SHEET
	_core_tex.region = Rect2(0, 0, 24, 20)


func set_health(val: int, max_val: int, animate: bool = true) -> void:
	var prev_hp: float = hp
	max_hp = float(maxi(max_val, 1))
	hp = clampf(float(val), 0.0, max_hp)
	if not animate:
		_hp_trail = hp
		_hp_trail_hold = 0.0
	elif hp < prev_hp:
		_hp_trail = maxf(_hp_trail, prev_hp)
		_hp_trail_hold = 0.18
		_hurt_flash = 1.0
	else:
		_hp_trail = maxf(_hp_trail, hp)
	queue_redraw()


func set_stamina(val: float, max_val: float, animate: bool = true) -> void:
	var prev_ratio: float = stamina / maxf(max_stamina, 1.0)
	max_stamina = maxf(max_val, 1.0)
	stamina = clampf(val, 0.0, max_stamina)
	var new_ratio: float = stamina / max_stamina
	if not animate or new_ratio >= prev_ratio:
		_sta_trail = stamina
	else:
		_sta_trail = maxf(minf(_sta_trail, max_stamina), prev_ratio * max_stamina)
	queue_redraw()


func set_combat_state(in_combat: bool, instant: bool = false) -> void:
	_in_combat = in_combat
	if instant:
		_stamina_vis = 1.0 if (_in_combat or _sta_peek_timer > 0.0) else 0.0
		_soul_badge_vis = 0.0 if _in_combat else 1.0
		queue_redraw()


func set_relic_buffs(p_health: bool, p_stamina: bool, animate: bool = true) -> void:
	if p_health and not has_health_relic and animate:
		_hp_relic_flash = 1.0
	if p_stamina and not has_stamina_relic and animate:
		_sta_relic_flash = 1.0
		_sta_peek_timer = 3.5
	has_health_relic = p_health
	has_stamina_relic = p_stamina
	queue_redraw()


func set_gold(val: int, animate_gain: bool = true) -> void:
	var delta: int = val - gold
	gold = maxi(val, 0)
	if animate_gain and delta > 0:
		_push_pickup_toast("gold", delta, gold)
	queue_redraw()


func set_drops(p_shards: int, p_souls: int, p_cores: int, animate_gain: bool = true) -> void:
	var d_shards: int = p_shards - shards
	var d_souls: int = p_souls - souls
	var d_cores: int = p_cores - cores
	shards = maxi(p_shards, 0)
	souls = maxi(p_souls, 0)
	cores = maxi(p_cores, 0)
	if animate_gain:
		if d_shards > 0:
			_push_pickup_toast("shard", d_shards, shards)
		if d_souls > 0:
			_soul_flash = 1.0
			_push_pickup_toast("soul", d_souls, souls)
		elif d_souls < 0:
			_soul_flash = 0.7
		if d_cores > 0:
			_push_pickup_toast("core", d_cores, cores)
	queue_redraw()


func _push_pickup_toast(kind: String, delta: int, total: int) -> void:
	for entry: Dictionary in _toasts:
		if String(entry["kind"]) == kind:
			entry["amount"] = int(entry["amount"]) + delta
			entry["total"] = total
			entry["timer"] = TOAST_HOLD + TOAST_FADE
			entry["flash"] = 1.0
			queue_redraw()
			return
	_toasts.append({
		"kind": kind,
		"amount": delta,
		"total": total,
		"timer": TOAST_HOLD + TOAST_FADE,
		"enter": 0.0,
		"flash": 1.0,
	})
	queue_redraw()


func is_stamina_visible() -> bool:
	return _stamina_vis > 0.02


func is_soul_badge_visible() -> bool:
	return _soul_badge_vis > 0.02


func get_active_toast_count() -> int:
	return _toasts.size()


func set_form(warrior: bool, flash: bool = true) -> void:
	if is_warrior != warrior:
		is_warrior = warrior
		if flash:
			_form_flash = 1.0
		queue_redraw()


func set_lock_state(locked: bool, darkness_ratio: float, overdrive: bool) -> void:
	var changed: bool = (is_locked != locked) or (is_overdrive != overdrive) or absf(lock_ratio - darkness_ratio) > 0.005
	is_locked = locked
	lock_ratio = clampf(darkness_ratio, 0.0, 1.0)
	is_overdrive = overdrive
	if changed:
		queue_redraw()


func trigger_hurt() -> void:
	_hurt_flash = 1.0
	queue_redraw()


func trigger_lock_reject() -> void:
	_reject_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	var dirty: bool = false

	# Stamina yalnızca savaşta (veya Stamina yadigârı yeni alındığında kısa süre) görünür
	if _sta_peek_timer > 0.0:
		_sta_peek_timer = maxf(_sta_peek_timer - delta, 0.0)
		dirty = true
	var show_sta: bool = _in_combat or _sta_peek_timer > 0.0
	var target_sta: float = 1.0 if show_sta else 0.0
	if absf(_stamina_vis - target_sta) > 0.001:
		var spd_s: float = 7.5 if show_sta else 5.5
		_stamina_vis = move_toward(_stamina_vis, target_sta, delta * spd_s)
		dirty = true

	var target_soul: float = 0.0 if _in_combat else 1.0
	if absf(_soul_badge_vis - target_soul) > 0.001:
		var spd_b: float = 5.5 if not _in_combat else 7.5
		_soul_badge_vis = move_toward(_soul_badge_vis, target_soul, delta * spd_b)
		dirty = true

	if _hp_trail > hp:
		if _hp_trail_hold > 0.0:
			_hp_trail_hold = maxf(_hp_trail_hold - delta, 0.0)
		else:
			_hp_trail = maxf(_hp_trail - max_hp * 0.95 * delta, hp)
		dirty = true
	elif _hp_trail < hp:
		_hp_trail = hp
		dirty = true

	if _sta_trail > stamina:
		_sta_trail = maxf(_sta_trail - max_stamina * 1.45 * delta, stamina)
		dirty = true
	elif _sta_trail < stamina:
		_sta_trail = stamina
		dirty = true

	if _hurt_flash > 0.0:
		_hurt_flash = maxf(_hurt_flash - delta * 3.8, 0.0)
		dirty = true
	if _form_flash > 0.0:
		_form_flash = maxf(_form_flash - delta * 3.6, 0.0)
		dirty = true
	if _reject_flash > 0.0:
		_reject_flash = maxf(_reject_flash - delta * 3.4, 0.0)
		dirty = true
	if _soul_flash > 0.0:
		_soul_flash = maxf(_soul_flash - delta * 3.5, 0.0)
		dirty = true
	if _hp_relic_flash > 0.0:
		_hp_relic_flash = maxf(_hp_relic_flash - delta * 2.5, 0.0)
		dirty = true
	if _sta_relic_flash > 0.0:
		_sta_relic_flash = maxf(_sta_relic_flash - delta * 2.5, 0.0)
		dirty = true

	if not _toasts.is_empty():
		var i: int = _toasts.size() - 1
		while i >= 0:
			var e: Dictionary = _toasts[i]
			e["enter"] = minf(float(e["enter"]) + delta * 8.5, 1.0)
			e["flash"] = maxf(float(e["flash"]) - delta * 3.8, 0.0)
			e["timer"] = float(e["timer"]) - delta
			if float(e["timer"]) <= 0.0:
				_toasts.remove_at(i)
			i -= 1
		dirty = true

	if (hp > 0.0 and hp <= 2.0) or is_overdrive:
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	var shake: Vector2 = Vector2.ZERO
	if _hurt_flash > 0.05:
		var mag: float = _hurt_flash * 1.8
		shake = Vector2(roundf(sin(_t * 68.0) * mag), roundf(cos(_t * 53.0) * mag * 0.5))
	elif _reject_flash > 0.05:
		shake = Vector2(roundf(sin(_t * 72.0) * _reject_flash * 1.5), 0.0)

	var ease_sta: float = _stamina_vis * _stamina_vis * (3.0 - 2.0 * _stamina_vis)
	var ease_soul: float = _soul_badge_vis * _soul_badge_vis * (3.0 - 2.0 * _soul_badge_vis)
	var panel_w: float = 122.0
	var panel_h: float = roundf(20.0 + 11.0 * ease_sta)
	var panel_rect: Rect2 = Rect2(0.0, 0.0, panel_w, panel_h)

	# --- 1. KOMPAKT GOTİK ARKA PLAN PANELİ (Can; savaşta Stamina kadar genişler) ---
	draw_rect(Rect2(panel_rect.position + Vector2(1, 2), panel_rect.size), Color(0.0, 0.0, 0.0, 0.44))
	draw_rect(panel_rect, COL_BG)
	_draw_bevel_frame(panel_rect, COL_OUTLINE, COL_IRON_HI, COL_IRON_LO)
	draw_rect(Rect2(2.0, 2.0, 1.0, 1.0), COL_RIVET)
	draw_rect(Rect2(panel_w - 3.0, 2.0, 1.0, 1.0), COL_RIVET)
	draw_rect(Rect2(2.0, panel_h - 3.0, 1.0, 1.0), COL_RIVET)
	draw_rect(Rect2(panel_w - 3.0, panel_h - 3.0, 1.0, 1.0), COL_RIVET)

	# --- 2. CAN BARI (HER ZAMAN GÖRÜNÜR — BÜYÜCÜDE MAVİ, SAVAŞÇIDA KIRMIZI ÇERÇEVE) ---
	var low_hp: bool = hp > 0.0 and hp <= 2.0
	var hp_pulse: float = (0.5 + 0.5 * sin(_t * 8.5)) if low_hp else 0.0
	var heart_tint: Color = Color(1.0 + hp_pulse * 0.35 + _hurt_flash * 0.5, 1.0 - hp_pulse * 0.15, 1.0 - hp_pulse * 0.15, 1.0)
	draw_texture_rect(ICON_HP, Rect2(Vector2(4.0, 4.0) + shake, Vector2(12.0, 12.0)), false, heart_tint)

	var hp_outer: Rect2 = Rect2(Vector2(18.0, 4.0) + shake, Vector2(98.0, 12.0))
	var hp_rim: Rect2 = Rect2(hp_outer.position + Vector2(1.0, 1.0), hp_outer.size - Vector2(2.0, 2.0))
	var hp_inner: Rect2 = Rect2(hp_outer.position + Vector2(2.0, 2.0), hp_outer.size - Vector2(4.0, 4.0))

	var border_col: Color = COL_WAR_RED if is_warrior else COL_WIZ_BLUE
	var border_hi: Color = COL_WAR_RED_HI if is_warrior else COL_WIZ_BLUE_HI
	var glow_alpha: float = 0.24 + _form_flash * 0.32
	if is_warrior and is_overdrive:
		var op: float = 0.5 + 0.5 * sin(_t * 11.0)
		border_col = COL_WAR_RED.lerp(COL_WAR_RED_HI, op * 0.55)
		glow_alpha = 0.30 + 0.16 * op
	elif _reject_flash > 0.01:
		border_col = border_col.lerp(COL_WAR_RED_HI, _reject_flash)
		glow_alpha += _reject_flash * 0.25
	if _form_flash > 0.01:
		border_col = border_col.lerp(border_hi, _form_flash * 0.75)

	draw_rect(Rect2(hp_outer.position - Vector2(1.0, 1.0), hp_outer.size + Vector2(2.0, 2.0)), Color(border_col.r, border_col.g, border_col.b, glow_alpha))
	draw_rect(hp_outer, COL_OUTLINE)
	draw_rect(hp_rim, border_col)
	draw_rect(hp_inner, Color(0.09, 0.04, 0.06, 0.96))

	var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var trail_ratio: float = clampf(_hp_trail / maxf(max_hp, 1.0), 0.0, 1.0)
	var hp_w: float = roundf(hp_inner.size.x * hp_ratio)
	var trail_w: float = roundf(hp_inner.size.x * trail_ratio)

	if trail_w > hp_w:
		draw_rect(Rect2(hp_inner.position.x + hp_w, hp_inner.position.y, trail_w - hp_w, hp_inner.size.y), Color(0.98, 0.84, 0.54, 0.92))

	if hp_w > 0.0:
		var hx: float = hp_inner.position.x
		var hy: float = hp_inner.position.y
		var lift: float = hp_pulse * 0.18 + _hurt_flash * 0.35
		draw_rect(Rect2(hx, hy, hp_w, 1.0), Color(minf(0.96 + lift, 1.0), 0.38 + lift * 0.5, 0.44 + lift * 0.4, 1.0))
		draw_rect(Rect2(hx, hy + 1.0, hp_w, 4.0), Color(minf(0.80 + lift, 1.0), 0.14 + lift * 0.2, 0.22 + lift * 0.2, 1.0))
		draw_rect(Rect2(hx, hy + 5.0, hp_w, 2.0), Color(0.60, 0.09, 0.16, 1.0))
		draw_rect(Rect2(hx, hy + 7.0, hp_w, 1.0), Color(0.38, 0.05, 0.10, 1.0))
		if hp_w < hp_inner.size.x:
			draw_rect(Rect2(hx + hp_w - 1.0, hy, 1.0, hp_inner.size.y), Color(1.0, 0.74, 0.74, 0.85))

	var units: int = int(roundf(max_hp))
	if units >= 2 and units <= 12:
		for i: int in range(1, units):
			var tx: float = hp_inner.position.x + roundf(hp_inner.size.x * float(i) / float(units))
			draw_rect(Rect2(tx, hp_inner.position.y, 1.0, hp_inner.size.y), Color(0.05, 0.02, 0.03, 0.55))

	draw_rect(Rect2(hp_rim.position, Vector2(2.0, 1.0)), border_hi)
	draw_rect(Rect2(hp_rim.end - Vector2(2.0, 1.0), Vector2(2.0, 1.0)), border_hi)
	draw_rect(Rect2(hp_rim.position.x, hp_rim.end.y - 1.0, 2.0, 1.0), border_hi)
	draw_rect(Rect2(hp_rim.end.x - 2.0, hp_rim.position.y, 2.0, 1.0), border_hi)

	# --- 3. STAMİNA / ENERJİ BARI (YALNIZCA SAVAŞTA GÖRÜNÜR) ---
	if ease_sta > 0.02:
		var sa: float = ease_sta
		var sta_slide: float = roundf((1.0 - ease_sta) * -4.0)
		draw_texture_rect(ICON_STA, Rect2(5.0, 18.0 + sta_slide, 10.0, 10.0), false, Color(1.0, 1.0, 1.0, sa))

		var sta_outer: Rect2 = Rect2(19.0, 19.0 + sta_slide, 86.0, 7.0)
		var sta_inner: Rect2 = Rect2(20.0, 20.0 + sta_slide, 84.0, 5.0)
		draw_rect(sta_outer, Color(COL_OUTLINE.r, COL_OUTLINE.g, COL_OUTLINE.b, COL_OUTLINE.a * sa))
		draw_rect(sta_inner, Color(0.09, 0.08, 0.05, 0.96 * sa))

		var sta_ratio: float = clampf(stamina / maxf(max_stamina, 1.0), 0.0, 1.0)
		var sta_trail_ratio: float = clampf(_sta_trail / maxf(max_stamina, 1.0), 0.0, 1.0)
		var sta_w: float = roundf(sta_inner.size.x * sta_ratio)
		var sta_tw: float = roundf(sta_inner.size.x * sta_trail_ratio)

		if sta_tw > sta_w:
			draw_rect(Rect2(sta_inner.position.x + sta_w, sta_inner.position.y, sta_tw - sta_w, sta_inner.size.y), Color(1.0, 0.96, 0.74, 0.75 * sa))

		if sta_w > 0.0:
			var sx: float = sta_inner.position.x
			var sy: float = sta_inner.position.y
			var low_sta: bool = sta_ratio < 0.25
			var c_hi: Color = Color(0.92, 0.68, 0.34, sa) if low_sta else Color(1.0, 0.91, 0.50, sa)
			var c_mid: Color = Color(0.72, 0.45, 0.16, sa) if low_sta else Color(0.84, 0.63, 0.20, sa)
			var c_lo: Color = Color(0.45, 0.26, 0.08, sa) if low_sta else Color(0.54, 0.37, 0.10, sa)
			draw_rect(Rect2(sx, sy, sta_w, 1.0), c_hi)
			draw_rect(Rect2(sx, sy + 1.0, sta_w, 3.0), c_mid)
			draw_rect(Rect2(sx, sy + 4.0, sta_w, 1.0), c_lo)
			if sta_w < sta_inner.size.x:
				draw_rect(Rect2(sx + sta_w - 1.0, sy, 1.0, sta_inner.size.y), Color(1.0, 0.96, 0.76, 0.85 * sa))

		_draw_bar_rim(sta_outer, Color(0.38, 0.42, 0.52, 0.88 * sa), Color(0.15, 0.17, 0.22, 0.95 * sa))

		if has_stamina_relic:
			_draw_relic_socket(Vector2(panel_w + 3.0, 18.0 + sta_slide), 10.0, ICON_RELIC_STA, Color(1.0, 0.84, 0.34, sa), _sta_relic_flash, sa)

	if has_health_relic:
		_draw_relic_socket(Vector2(panel_w + 3.0, 4.0) + shake, 12.0, ICON_RELIC_HP, Color(0.96, 0.28, 0.34, 1.0), _hp_relic_flash, 1.0)

	# --- 4. SAVAŞ DIŞI 7/24 SOUL SAYACI (yalnızca savaş dışındayken sürekli görünür) ---
	var ty: float = panel_h + 3.0
	if ease_soul > 0.02:
		var ba: float = ease_soul
		var badge_slide: float = roundf((1.0 - ease_soul) * -4.0)
		var by: float = ty + badge_slide
		var soul_str: String = str(souls)
		var sw: float = FONT_MAIN.get_string_size(soul_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var bw: float = roundf(18.0 + sw + 6.0)
		var b_rect: Rect2 = Rect2(0.0, by, bw, 13.0)

		draw_rect(Rect2(b_rect.position + Vector2(1, 1), b_rect.size), Color(0.0, 0.0, 0.0, 0.36 * ba))
		draw_rect(b_rect, Color(0.055, 0.06, 0.09, 0.82 * ba))
		draw_rect(b_rect, Color(0.03, 0.03, 0.05, 0.95 * ba), false, 1.0)
		draw_rect(Rect2(1.0, by + 1.0, 2.0, 11.0), Color(0.66, 0.82, 0.98, 0.92 * ba))
		draw_texture_rect(_soul_tex, Rect2(5.0, by + 2.0, 9.0, 9.0), false, Color(1.0, 1.0, 1.0, ba))
		var scol: Color = Color(0.90, 0.96, 1.0, ba).lerp(Color(1.0, 1.0, 1.0, ba), _soul_flash * 0.7)
		_draw_outlined_text(soul_str, Vector2(17.0, by + 10.0), 9, scol)
		ty += roundf(15.0 * ease_soul)

	# --- 5. AŞAĞI DOĞRU ENVANTER EKLEME BİLDİRİMLERİ (Gold / Shard / Soul / Core) ---
	for entry: Dictionary in _toasts:
		var kind: String = String(entry["kind"])
		var amt: int = int(entry["amount"])
		var tot: int = int(entry["total"])
		var t_left: float = float(entry["timer"])
		var ent: float = float(entry["enter"])
		var fl: float = float(entry["flash"])

		var alpha: float = clampf(t_left / TOAST_FADE, 0.0, 1.0) * clampf(ent * 1.4, 0.0, 1.0)
		var ease_ent: float = 1.0 - (1.0 - ent) * (1.0 - ent)
		var slide_y: float = roundf((1.0 - ease_ent) * -5.0)
		var row_y: float = ty + slide_y

		var icon_tex: Texture2D = ICON_GOLD
		var delta_txt: String = "+%dG" % amt
		var tot_txt: String = "(%dG)" % tot
		var main_col: Color = Color(1.0, 0.86, 0.36, alpha)
		var accent_col: Color = Color(0.84, 0.66, 0.24, alpha * 0.92)
		var sub_col: Color = Color(0.76, 0.72, 0.58, alpha * 0.85)

		match kind:
			"shard":
				icon_tex = _shard_tex
				delta_txt = "+%d" % amt
				tot_txt = "(%d)" % tot
				main_col = Color(0.58, 0.96, 1.0, alpha)
				accent_col = Color(0.32, 0.78, 0.90, alpha * 0.92)
				sub_col = Color(0.64, 0.82, 0.88, alpha * 0.85)
			"soul":
				icon_tex = _soul_tex
				delta_txt = "+%d" % amt
				tot_txt = "(%d)" % tot
				main_col = Color(0.90, 0.96, 1.0, alpha)
				accent_col = Color(0.66, 0.80, 0.96, alpha * 0.92)
				sub_col = Color(0.72, 0.78, 0.88, alpha * 0.85)
			"core":
				icon_tex = _core_tex
				delta_txt = "+%d CORE" % amt
				tot_txt = ""
				main_col = Color(0.78, 0.92, 1.0, alpha)
				accent_col = Color(0.46, 0.72, 1.0, alpha * 0.95)

		if fl > 0.01:
			main_col = main_col.lerp(Color(1.0, 1.0, 1.0, alpha), fl * 0.65)

		var dw: float = FONT_MAIN.get_string_size(delta_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var tw: float = FONT_MAIN.get_string_size(tot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x if tot_txt != "" else 0.0
		var pill_w: float = roundf(18.0 + dw + (tw + 4.0 if tot_txt != "" else 0.0) + 6.0)
		var pill_rect: Rect2 = Rect2(0.0, row_y, pill_w, 13.0)

		draw_rect(Rect2(pill_rect.position + Vector2(1, 1), pill_rect.size), Color(0.0, 0.0, 0.0, 0.36 * alpha))
		draw_rect(pill_rect, Color(0.055, 0.06, 0.09, 0.82 * alpha))
		draw_rect(pill_rect, Color(0.03, 0.03, 0.05, 0.95 * alpha), false, 1.0)
		draw_rect(Rect2(1.0, row_y + 1.0, 2.0, 11.0), accent_col)

		draw_texture_rect(icon_tex, Rect2(5.0, row_y + 2.0, 9.0, 9.0), false, Color(1.0, 1.0, 1.0, alpha))
		_draw_outlined_text(delta_txt, Vector2(17.0, row_y + 10.0), 9, main_col)
		if tot_txt != "":
			_draw_outlined_text(tot_txt, Vector2(17.0 + dw + 4.0, row_y + 9.5), 7, sub_col)

		ty += 15.0


func _draw_relic_socket(pos: Vector2, box_sz: float, tex: Texture2D, accent: Color, flash: float, alpha: float) -> void:
	var r: Rect2 = Rect2(pos.floor(), Vector2(box_sz, box_sz))
	draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0.0, 0.0, 0.0, 0.45 * alpha))
	draw_rect(r, Color(0.055, 0.06, 0.09, 0.92 * alpha))
	var rim: Color = accent.lerp(Color(1.0, 1.0, 1.0, alpha), flash * 0.7)
	draw_rect(r, rim, false, 1.0)
	if flash > 0.02:
		draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), Color(accent.r, accent.g, accent.b, flash * 0.45 * alpha))
	var ic_sz: float = box_sz - 2.0
	draw_texture_rect(tex, Rect2(r.position + Vector2(1.0, 1.0), Vector2(ic_sz, ic_sz)), false, Color(1.0, 1.0, 1.0, alpha))


func _draw_bevel_frame(rect: Rect2, outer: Color, hi: Color, lo: Color) -> void:
	draw_rect(rect, outer, false, 1.0)
	var x0: float = rect.position.x + 1.0
	var y0: float = rect.position.y + 1.0
	var w: float = rect.size.x - 2.0
	var h: float = rect.size.y - 2.0
	draw_rect(Rect2(x0, y0, w, 1.0), hi)
	draw_rect(Rect2(x0, y0, 1.0, h), hi)
	draw_rect(Rect2(x0, y0 + h - 1.0, w, 1.0), lo)
	draw_rect(Rect2(x0 + w - 1.0, y0, 1.0, h), lo)


func _draw_bar_rim(rect: Rect2, hi: Color, lo: Color) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), hi)
	draw_rect(Rect2(rect.position.x, rect.position.y, 1.0, rect.size.y), hi)
	draw_rect(Rect2(rect.position.x, rect.end.y - 1.0, rect.size.x, 1.0), lo)
	draw_rect(Rect2(rect.end.x - 1.0, rect.position.y, 1.0, rect.size.y), lo)


func _draw_outlined_text(txt: String, pos: Vector2, sz: int, col: Color) -> void:
	var p: Vector2 = pos.floor()
	var out: Color = Color(0.02, 0.02, 0.04, col.a)
	draw_string(FONT_MAIN, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
