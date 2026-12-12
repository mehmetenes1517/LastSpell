class_name Minimap
extends Control
## Ziyaret edilen odaları ve onların komşularını gösteren basit mini harita.

const CELL: Vector2 = Vector2(9, 6)
const GAP: float = 2.0

var layout: DungeonLayout
var current: Vector2i = Vector2i.ZERO
var visited: Dictionary = {}   ## Vector2i -> true


func setup(p_layout: DungeonLayout) -> void:
	layout = p_layout
	visited.clear()
	current = layout.start_pos
	visited[current] = true
	queue_redraw()


func set_current(p: Vector2i) -> void:
	if layout == null or not layout.rooms.has(p) or p == current:
		return
	current = p
	visited[p] = true
	queue_redraw()


func _is_known(p: Vector2i) -> bool:
	if visited.has(p):
		return true
	for v: Vector2i in visited:
		if layout.get_room(v).is_connected_to(p):
			return true
	return false


func _draw() -> void:
	if layout == null:
		return
	var step: Vector2 = CELL + Vector2(GAP, GAP)
	var center: Vector2 = size * 0.5 - CELL * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	# Bağlantılar
	for e: Array in layout.get_edges():
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		if not (visited.has(a) or visited.has(b)):
			continue
		var pa: Vector2 = center + Vector2(a - current) * step + CELL * 0.5
		var pb: Vector2 = center + Vector2(b - current) * step + CELL * 0.5
		draw_line(pa, pb, Color(0.8, 0.8, 0.8, 0.8), 1.0)
	# Odalar
	for p: Vector2i in layout.rooms:
		if not _is_known(p):
			continue
		var pos: Vector2 = center + Vector2(p - current) * step
		if not Rect2(Vector2.ZERO, size).encloses(Rect2(pos, CELL)):
			continue
		var r: DungeonLayout.Room = layout.get_room(p)
		var col: Color = Color(0.85, 0.85, 0.85) if visited.has(p) else Color(0.45, 0.45, 0.45)
		draw_rect(Rect2(pos, CELL), col)
		var icon: Color = Color.TRANSPARENT
		var always: bool = true   ## ziyaret edilmemiş (sadece komşu) odada da görünsün mü
		match r.type:
			DungeonLayout.RoomType.START: icon = Color(0.3, 0.8, 0.4)
			DungeonLayout.RoomType.CHECKPOINT: icon = Color(1.0, 0.6, 0.2)
			DungeonLayout.RoomType.BOSS: icon = Color(0.85, 0.15, 0.2)
			DungeonLayout.RoomType.PORTAL: icon = Color(0.7, 0.35, 1.0)
			DungeonLayout.RoomType.MERCHANT: icon = Color(0.35, 0.96, 0.92)
			DungeonLayout.RoomType.ARENA: icon = Color(0.9, 0.3, 0.3); always = false
			DungeonLayout.RoomType.HALL: icon = Color(0.4, 0.6, 1.0); always = false
			DungeonLayout.RoomType.STOREROOM: icon = Color(0.8, 0.55, 0.25); always = false
			DungeonLayout.RoomType.LIBRARY: icon = Color(0.55, 0.72, 0.92); always = false
			DungeonLayout.RoomType.ELITE: icon = Color(0.85, 0.4, 1.0); always = false
		if not always and not visited.has(p):
			icon = Color.TRANSPARENT
		if icon.a > 0.0:
			draw_rect(Rect2(pos + CELL * 0.5 - Vector2(2, 2), Vector2(4, 4)), icon)
		if p == current:
			draw_rect(Rect2(pos - Vector2.ONE, CELL + Vector2(2, 2)), Color(0.4, 0.6, 1.0), false, 1.0)
