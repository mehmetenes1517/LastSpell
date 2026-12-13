class_name TutorialWorldCue
extends Node2D
## Diegetic pixel-art world-space cues for the Single-Spotlight tutorial:
## pulsing target rings, bobbing keycap badges (with optional fill bar), and animated flow arrows.

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

var _t: float = 0.0
var _rings: Array[Dictionary] = []
var _badges: Array[Dictionary] = []
var _arrows: Array[Dictionary] = []


func _ready() -> void:
	z_index = 26
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func clear_cues() -> void:
	_rings.clear()
	_badges.clear()
	_arrows.clear()


func add_ring(world_pos: Vector2, radius: float, col: Color, pulse_speed: float = 5.5) -> void:
	_rings.append({
		"pos": world_pos,
		"radius": radius,
		"color": col,
		"speed": pulse_speed,
	})


## point_dir: 1 = down chevron below badge, -1 = up chevron above badge, 0 = none
## fill_ratio: >= 0.0 draws a filling progress bar along the bottom inside the badge (0.0..1.0)
func add_badge(
	world_pos: Vector2,
	key_txt: String,
	action_txt: String,
	accent: Color,
	bob: bool = true,
	point_dir: int = 1,
	fill_ratio: float = -1.0
) -> void:
	_badges.append({
		"pos": world_pos,
		"key": key_txt,
		"action": action_txt,
		"accent": accent,
		"bob": bob,
		"point_dir": point_dir,
		"fill": fill_ratio,
	})


func add_flow_arrow(from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	_arrows.append({
		"from": from_pos,
		"to": to_pos,
		"color": col,
	})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for arr: Dictionary in _arrows:
		_draw_flow_arrow(arr["from"] as Vector2, arr["to"] as Vector2, arr["color"] as Color)
	for ring: Dictionary in _rings:
		_draw_ring(
			ring["pos"] as Vector2,
			float(ring["radius"]),
			ring["color"] as Color,
			float(ring["speed"])
		)
	for badge: Dictionary in _badges:
		_draw_badge(
			badge["pos"] as Vector2,
			String(badge["key"]),
			String(badge["action"]),
			badge["accent"] as Color,
			bool(badge["bob"]),
			int(badge.get("point_dir", 1)),
			float(badge.get("fill", -1.0))
		)


func _draw_ring(world_pos: Vector2, radius: float, col: Color, speed: float) -> void:
	var p: Vector2 = to_local(world_pos)
	var wave: float = 0.5 + 0.5 * sin(_t * speed)
	var r: float = radius + wave * 2.0
	draw_arc(p, r + 1.5, 0.0, TAU, 24, Color(col.r, col.g, col.b, col.a * 0.24), 2.0)
	draw_arc(p, r, 0.0, TAU, 24, Color(col.r, col.g, col.b, col.a * (0.65 + 0.35 * wave)), 1.3)
	var rot: float = _t * 1.5
	for i: int in 4:
		var ang: float = rot + float(i) * PI * 0.5
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		draw_line(p + d * (r - 2.0), p + d * (r + 2.4), Color(1.0, 1.0, 1.0, col.a * 0.85), 1.2)


func _draw_flow_arrow(from_w: Vector2, to_w: Vector2, col: Color) -> void:
	var a: Vector2 = to_local(from_w)
	var b: Vector2 = to_local(to_w)
	var delta: Vector2 = b - a
	var dist: float = delta.length()
	if dist < 12.0:
		return
	var dir: Vector2 = delta / dist
	var ortho: Vector2 = dir.orthogonal()
	var spacing: float = 9.0
	var offset: float = fposmod(_t * 28.0, spacing)
	var d: float = offset
	while d < dist - 6.0:
		var pt: Vector2 = a + dir * d
		var fade: float = sin(clampf(d / dist, 0.0, 1.0) * PI)
		draw_circle(pt, 1.5, Color(col.r, col.g, col.b, col.a * (0.35 + 0.65 * fade)))
		d += spacing
	var tip: Vector2 = b - dir * 4.0
	var pts: PackedVector2Array = PackedVector2Array([
		tip,
		tip - dir * 5.0 + ortho * 3.5,
		tip - dir * 5.0 - ortho * 3.5,
	])
	draw_colored_polygon(pts, Color(col.r, col.g, col.b, col.a * 0.94))


func _draw_badge(
	world_pos: Vector2,
	key_txt: String,
	action_txt: String,
	accent: Color,
	bob: bool,
	point_dir: int,
	fill_ratio: float
) -> void:
	var p: Vector2 = to_local(world_pos)
	var bob_y: float = roundf(sin(_t * 5.8) * 1.8) if bob else 0.0
	var pulse: float = 0.5 + 0.5 * sin(_t * 6.5)
	var font_sz: int = 8

	var has_key: bool = key_txt != ""
	var has_act: bool = action_txt != ""
	var has_bar: bool = fill_ratio >= 0.0
	var key_w: float = FONT_MAIN.get_string_size(key_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x if has_key else 0.0
	var act_w: float = FONT_MAIN.get_string_size(action_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x if has_act else 0.0

	var key_box_w: float = roundf(key_w + 6.0) if has_key else 0.0
	var gap: float = 4.0 if (has_key and has_act) else 0.0
	var total_w: float = roundf(key_box_w + gap + act_w + 8.0)
	var box_h: float = 16.0 if has_bar else 13.0

	var x0: float = roundf(p.x - total_w * 0.5)
	var y0: float = roundf((p.y if point_dir < 0 else p.y - box_h) + bob_y)
	var rect: Rect2 = Rect2(x0, y0, total_w, box_h)

	draw_rect(Rect2(rect.position + Vector2(1, 2), rect.size), Color(0.0, 0.0, 0.0, 0.52))
	draw_rect(Rect2(rect.position - Vector2(1, 1), rect.size + Vector2(2, 2)), Color(accent.r, accent.g, accent.b, 0.16 + 0.14 * pulse))
	draw_rect(rect, Color(0.055, 0.06, 0.095, 0.93))
	var rim_col: Color = accent.lerp(Color.WHITE, pulse * 0.25)
	draw_rect(rect, rim_col, false, 1.0)

	var cursor_x: float = x0 + 4.0
	if has_key:
		var k_rect: Rect2 = Rect2(cursor_x, y0 + 2.0, key_box_w, 9.0)
		draw_rect(k_rect, Color(accent.r, accent.g, accent.b, 0.24))
		draw_rect(k_rect, Color(accent.r, accent.g, accent.b, 0.85), false, 1.0)
		_draw_outlined(key_txt, Vector2(cursor_x + 3.0, y0 + 10.0), font_sz, Color(1.0, 0.98, 0.92))
		cursor_x += key_box_w + gap

	if has_act:
		_draw_outlined(action_txt, Vector2(cursor_x, y0 + 10.0), font_sz, accent.lightened(0.32))

	if has_bar:
		var bar_x: float = x0 + 3.0
		var bar_y: float = y0 + box_h - 3.5
		var bar_w: float = total_w - 6.0
		var k: float = clampf(fill_ratio, 0.0, 1.0)
		draw_rect(Rect2(bar_x, bar_y, bar_w, 2.0), Color(0.14, 0.16, 0.22, 0.95))
		var fw: float = roundf(bar_w * k)
		if fw > 0.0:
			var fill_col: Color = Color(0.40, 0.94, 1.0).lerp(Color(0.45, 1.0, 0.68), k)
			draw_rect(Rect2(bar_x, bar_y, fw, 2.0), fill_col)

	if point_dir > 0:
		var cx: float = roundf(p.x)
		var ty: float = y0 + box_h + 1.0
		var tri: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 3.0, ty),
			Vector2(cx + 3.0, ty),
			Vector2(cx, ty + 3.5),
		])
		draw_colored_polygon(tri, rim_col)
	elif point_dir < 0:
		var cx_u: float = roundf(p.x)
		var ty_u: float = y0 - 1.0
		var tri_u: PackedVector2Array = PackedVector2Array([
			Vector2(cx_u - 3.0, ty_u),
			Vector2(cx_u + 3.0, ty_u),
			Vector2(cx_u, ty_u - 3.5),
		])
		draw_colored_polygon(tri_u, rim_col)


func _draw_outlined(txt: String, pos: Vector2, sz: int, col: Color) -> void:
	var p: Vector2 = pos.floor()
	var out: Color = Color(0.02, 0.02, 0.04, col.a)
	draw_string(FONT_MAIN, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out)
	draw_string(FONT_MAIN, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
