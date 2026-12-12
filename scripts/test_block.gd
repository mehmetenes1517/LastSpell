@tool
class_name TestBlock
extends StaticBody2D
## Zindan blokları: Assets/Tiles görselleriyle çizilir (sandıklar Objects.png, sütunlar walls_floor.png).
## WALL: duvar | MAGIC_BARRIER: büyüyle açılır | CRATE: savaşçı veya Ruh Bağı ile kırılır | SIGN: E ile etkileşim

enum Kind { WALL, MAGIC_BARRIER, CRATE, SIGN }

@export var kind: Kind = Kind.WALL:
	set(value):
		kind = value
		queue_redraw()
@export var size: Vector2 = Vector2(16, 16):
	set(value):
		size = value
		_update_shape()
		queue_redraw()
@export_multiline var message: String = "Merhaba, yaşlı büyücü."

var _hit_flash: float = 0.0


func _ready() -> void:
	_update_shape()
	if kind == Kind.CRATE and not is_in_group("breakable_crates"):
		add_to_group("breakable_crates")


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		queue_redraw()


func _update_shape() -> void:
	var cs: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		return
	var rect: RectangleShape2D = cs.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		cs.shape = rect
	rect.size = size
	# Orijin alt kenarda (Y-sort için ayak hizası)
	cs.position = Vector2(0, -size.y * 0.5)


func hit_by_spell(_spell: Node) -> void:
	if kind == Kind.MAGIC_BARRIER:
		print("Büyülü engel çözüldü!")
		queue_free()
	elif kind == Kind.CRATE:
		_break_container()


func hit_by_melee(_attacker: Node) -> void:
	if kind == Kind.CRATE:
		_break_container()
	elif kind == Kind.MAGIC_BARRIER:
		_hit_flash = 0.15


func take_skill_damage(_amount: int, _knockback: Vector2, _source: String = "skill", _attacker: Node = null) -> bool:
	if kind == Kind.CRATE:
		_break_container()
		return true
	return false


func _break_container() -> void:
	_drop_gold()
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -8), Color(0.85, 0.78, 0.55), 6)
	queue_free()


## Kırılan sandıktan altın saçılır
func _drop_gold() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	GoldCoin.burst(parent, global_position + Vector2(0, -6), randi_range(2, 4), 5)


func interact(_player: Node) -> void:
	if kind == Kind.SIGN:
		print("[Tabela] ", message)
		_hit_flash = 0.3
		var h: Node = get_tree().get_first_node_in_group("hud")
		if h != null and h.has_method("show_message"):
			h.show_message(message.replace("\n", " "), 3.0)


const OBJECTS_TEX: Texture2D = preload("res://Assets/Tiles/Objects.png")
const WALLS_TEX: Texture2D = preload("res://Assets/Tiles/walls_floor.png")
## Yalnızca sandıklar, fıçılar ve eski vazolar kırılabilir (Altın düşürür) — Dungeon_1/Objects.png
const CRATE_REGIONS: Array[Rect2] = [
	Rect2(55, 85, 19, 25),
	Rect2(82, 83, 13, 18),
	Rect2(96, 80, 17, 23),
	Rect2(112, 80, 16, 24),
	Rect2(135, 85, 19, 25),
	Rect2(162, 83, 13, 18),
	Rect2(190, 80, 18, 24),
	Rect2(207, 80, 16, 19),
	Rect2(226, 83, 11, 16),
	Rect2(244, 86, 9, 12),
	Rect2(257, 80, 14, 19),
	Rect2(274, 83, 11, 16),
	Rect2(292, 86, 9, 12),
]
## Dungeon_1/walls_floor.png: sütun üst taş şeridi (2,3 alt yarısı) ve koyu taş ön yüz (2,4)
const WALL_CAP_REGION: Rect2 = Rect2(32, 56, 16, 8)
const WALL_FACE_REGION: Rect2 = Rect2(32, 64, 16, 16)


func _crate_variant() -> int:
	# Konuma göre sabit seçim (editörde ve oyunda aynı görünsün)
	var h: int = absi(int(position.x) * 73856093 ^ int(position.y) * 19349663)
	return h % CRATE_REGIONS.size()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2(-size.x * 0.5, -size.y), size)
	var tint: Color = Color(1.6, 1.0, 1.0) if _hit_flash > 0.0 else Color.WHITE
	match kind:
		Kind.CRATE:
			var reg: Rect2 = CRATE_REGIONS[_crate_variant()]
			draw_rect(Rect2(-size.x * 0.5 - 1, -2, size.x + 2, 4), Color(0, 0, 0, 0.3))
			draw_texture_rect_region(OBJECTS_TEX, Rect2(Vector2(-reg.size.x * 0.5, -reg.size.y), reg.size), reg, tint)
		Kind.WALL:
			_draw_stone_wall(rect, tint)
		Kind.MAGIC_BARRIER:
			var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
			draw_rect(rect, Color(0.35, 0.5, 1.0, 0.35 + 0.15 * pulse) * tint)
			draw_rect(rect, Color(0.6, 0.75, 1.0, 0.9), false, 1.0)
			draw_line(rect.position, rect.end, Color(0.7, 0.85, 1.0, 0.6))
			draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), Color(0.7, 0.85, 1.0, 0.6))
			queue_redraw()
		Kind.SIGN:
			var wood: Color = Color(0.55, 0.38, 0.22) * tint
			draw_rect(Rect2(-1, -size.y, 2, size.y), Color(0.35, 0.24, 0.14))
			draw_rect(Rect2(rect.position, Vector2(size.x, size.y - 5)), wood)
			draw_rect(Rect2(rect.position, Vector2(size.x, size.y - 5)), Color(0.25, 0.16, 0.1), false, 1.0)
			draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(size.x - 6, 1)), Color(0.3, 0.2, 0.12))
			draw_rect(Rect2(rect.position + Vector2(3, 6), Vector2(size.x - 8, 1)), Color(0.3, 0.2, 0.12))


## Parke taşı duvar: üstte taş kenar, altında döşenmiş ön yüz
func _draw_stone_wall(rect: Rect2, tint: Color) -> void:
	draw_rect(Rect2(rect.position.x - 1, -2, rect.size.x + 2, 4), Color(0, 0, 0, 0.3))
	var cap_h: float = minf(WALL_CAP_REGION.size.y, rect.size.y)
	var x: float = rect.position.x
	while x < rect.end.x:
		var w: float = minf(TILE_W, rect.end.x - x)
		draw_texture_rect_region(WALLS_TEX, Rect2(x, rect.position.y, w, cap_h),
			Rect2(WALL_CAP_REGION.position, Vector2(w, cap_h)), tint)
		var y: float = rect.position.y + cap_h
		while y < rect.end.y:
			var h: float = minf(TILE_W, rect.end.y - y)
			draw_texture_rect_region(WALLS_TEX, Rect2(x, y, w, h),
				Rect2(WALL_FACE_REGION.position, Vector2(w, h)), tint)
			y += h
		x += w


const TILE_W: float = 16.0
