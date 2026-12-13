class_name Minimap
extends Control
## Ziyaret edilen odaları, temizlenme durumlarını ve oda ikonlarını gösteren mini harita.

const CELL: Vector2 = Vector2(12, 10)
const GAP: float = 2.0
const ICON_SIZE: Vector2 = Vector2(8, 8)

const COLOR_PANEL_BG: Color = Color(0.05, 0.07, 0.11, 0.72)
const COLOR_PANEL_OUTER: Color = Color(0.02, 0.03, 0.06, 0.95)
const COLOR_PANEL_INNER: Color = Color(0.32, 0.38, 0.48, 0.75)
const COLOR_EDGE: Color = Color(0.76, 0.82, 0.90, 0.75)
const COLOR_CELL_BORDER: Color = Color(0.07, 0.09, 0.14, 1.0)
const COLOR_CURRENT_FRAME: Color = Color(1.0, 1.0, 1.0, 0.96)

## Keşfedilip temizlenen odalar: açık mavi; keşfedilmeyen / içinde düşman kalan odalar: turuncu.
const COLOR_CLEARED_BG: Color = Color(0.46, 0.81, 0.97, 1.0)
const COLOR_CLEARED_HL: Color = Color(0.66, 0.91, 1.0, 1.0)
const COLOR_UNCLEARED_BG: Color = Color(0.95, 0.56, 0.18, 1.0)
const COLOR_UNCLEARED_HL: Color = Color(1.0, 0.72, 0.36, 1.0)

const ROOM_ICONS: Dictionary = {
	DungeonLayout.RoomType.START: preload("res://Assets/MinimapIcons/icon_start.png"),
	DungeonLayout.RoomType.CHECKPOINT: preload("res://Assets/MinimapIcons/icon_checkpoint.png"),
	DungeonLayout.RoomType.BOSS: preload("res://Assets/MinimapIcons/icon_boss.png"),
	DungeonLayout.RoomType.PORTAL: preload("res://Assets/MinimapIcons/icon_portal.png"),
	DungeonLayout.RoomType.MERCHANT: preload("res://Assets/MinimapIcons/icon_merchant.png"),
	DungeonLayout.RoomType.ARENA: preload("res://Assets/MinimapIcons/icon_arena.png"),
	DungeonLayout.RoomType.HALL: preload("res://Assets/MinimapIcons/icon_hall.png"),
	DungeonLayout.RoomType.STOREROOM: preload("res://Assets/MinimapIcons/icon_storeroom.png"),
	DungeonLayout.RoomType.LIBRARY: preload("res://Assets/MinimapIcons/icon_library.png"),
	DungeonLayout.RoomType.ELITE: preload("res://Assets/MinimapIcons/icon_elite.png"),
}

## Komşu olarak keşfedildiğinde (henüz girmeden de) ikonu gösterilen özel oda türleri.
const ALWAYS_VISIBLE_ICONS: Dictionary = {
	DungeonLayout.RoomType.START: true,
	DungeonLayout.RoomType.CHECKPOINT: true,
	DungeonLayout.RoomType.BOSS: true,
	DungeonLayout.RoomType.PORTAL: true,
	DungeonLayout.RoomType.MERCHANT: true,
}

var layout: DungeonLayout
var current: Vector2i = Vector2i.ZERO
var visited: Dictionary = {}   ## Vector2i -> true
var cleared: Dictionary = {}   ## Vector2i -> true


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true


func setup(p_layout: DungeonLayout) -> void:
	layout = p_layout
	visited.clear()
	cleared.clear()
	current = layout.start_pos
	visited[current] = true
	cleared[current] = true
	queue_redraw()


func set_current(p: Vector2i) -> void:
	if layout == null or not layout.rooms.has(p) or p == current:
		return
	current = p
	visited[p] = true
	queue_redraw()


func set_room_cleared(p: Vector2i, is_cleared: bool = true) -> void:
	if layout == null or not layout.rooms.has(p):
		return
	if is_cleared:
		if cleared.has(p):
			return
		cleared[p] = true
	else:
		if not cleared.has(p):
			return
		cleared.erase(p)
	queue_redraw()


func _is_known(p: Vector2i) -> bool:
	if visited.has(p):
		return true
	for v: Vector2i in visited:
		if layout.get_room(v).is_connected_to(p):
			return true
	return false


func _is_room_cleared(p: Vector2i) -> bool:
	return visited.has(p) and cleared.has(p)


func _draw() -> void:
	if layout == null:
		return
	var step: Vector2 = CELL + Vector2(GAP, GAP)
	var center: Vector2 = (size * 0.5 - CELL * 0.5).floor()
	var inner_bounds: Rect2 = Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))

	# Panel arka planı
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_PANEL_BG)

	# Bağlantılar
	for e: Array in layout.get_edges():
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		if not (visited.has(a) or visited.has(b)):
			continue
		var pa: Vector2 = center + Vector2(a - current) * step + CELL * 0.5
		var pb: Vector2 = center + Vector2(b - current) * step + CELL * 0.5
		if not inner_bounds.intersects(Rect2(pa, Vector2.ZERO).expand(pb)):
			continue
		draw_line(pa, pb, COLOR_EDGE, 1.0)

	# Odalar
	for p: Vector2i in layout.rooms:
		if not _is_known(p):
			continue
		var pos: Vector2 = (center + Vector2(p - current) * step).floor()
		var cell_rect: Rect2 = Rect2(pos, CELL)
		if not inner_bounds.encloses(cell_rect):
			continue
		var r: DungeonLayout.Room = layout.get_room(p)
		var is_cleared: bool = _is_room_cleared(p)
		var bg_col: Color = COLOR_CLEARED_BG if is_cleared else COLOR_UNCLEARED_BG
		var hl_col: Color = COLOR_CLEARED_HL if is_cleared else COLOR_UNCLEARED_HL

		# 1px koyu çerçeve + oda rengi + üst kenarda ince parlaklık
		draw_rect(cell_rect, COLOR_CELL_BORDER)
		draw_rect(Rect2(pos + Vector2.ONE, CELL - Vector2(2.0, 2.0)), bg_col)
		draw_rect(Rect2(pos + Vector2.ONE, Vector2(CELL.x - 2.0, 1.0)), hl_col)

		# Oda türü ikonu
		var tex: Texture2D = ROOM_ICONS.get(r.type, null) as Texture2D
		if tex != null:
			var always: bool = ALWAYS_VISIBLE_ICONS.has(r.type)
			if always or visited.has(p):
				var icon_pos: Vector2 = (pos + (CELL - ICON_SIZE) * 0.5).floor()
				draw_texture_rect(tex, Rect2(icon_pos, ICON_SIZE), false)

		# Şu an içinde bulunulan oda çerçevesi
		if p == current:
			draw_rect(Rect2(pos - Vector2.ONE, CELL + Vector2(2.0, 2.0)), COLOR_CURRENT_FRAME, false, 1.0)

	# Panel dış ve iç çerçevesi (her şeyin üstünde net dursun)
	draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), COLOR_PANEL_INNER, false, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_PANEL_OUTER, false, 1.0)
