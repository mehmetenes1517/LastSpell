@warning_ignore_start("integer_division")
class_name Dungeon
extends Node2D
## DungeonGenerator'ın ürettiği yerleşimi TileMapLayer'lara ve oda içeriklerine dönüştürür.
## G: yeni zindan üret | R: son checkpoint'te yeniden doğ

signal generated(layout: DungeonLayout)

const TILE: int = 16
## Her oda bu boyutta bir ızgara hücresinin ortasına yerleşir (tile cinsinden)
const CELL: Vector2i = Vector2i(30, 20)

const SRC_ID: int = 0
const T_FLOOR: Vector2i = Vector2i(0, 0)
const T_WALL_TOP: Vector2i = Vector2i(1, 0)
const T_WALL_FACE: Vector2i = Vector2i(2, 0)
const T_FLOOR_ALT: Vector2i = Vector2i(3, 0)
## Alt duvar (üstünde zemin olan): collision'ı aşağı kaydırılmış, 3/4 bakışta karakter duvarın üstüne biraz taşabilir
const T_WALL_BOTTOM: Vector2i = Vector2i(4, 0)
## Yan duvar (solunda/sağında zemin olan): karakterin yanından taşan asa/sprite duvarın arkasında kalsın diye
## y-sort noktası aşağı kaydırılmış
const T_WALL_SIDE: Vector2i = Vector2i(5, 0)

const PALE_SCENE: PackedScene = preload("res://scenes/enemies/pale.tscn")

@export var seed_value: int = 0           ## 0 = her seferinde rastgele
@export var min_rooms: int = 15
@export var max_rooms: int = 20
@export_range(0.0, 1.0) var barrier_gate_chance: float = 0.3
@export_range(0.0, 1.0) var crate_gate_chance: float = 0.25
## Alt duvarların collision'ı tile'ın üst kenarından bu kadar piksel aşağıdan başlar
@export_range(0, 15) var bottom_wall_margin: int = 6
## Yan duvarların y-sort noktası tile merkezinden bu kadar aşağıda (karakter sprite yüksekliği kadar)
@export var side_wall_sort_offset: int = 32

@export_group("Düşmanlar")
## Normal bir odada düşman çıkma ihtimali
@export_range(0.0, 1.0) var enemy_room_chance: float = 0.6
@export var enemies_per_room_min: int = 1
@export var enemies_per_room_max: int = 3

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $World/WallLayer
@onready var content: Node2D = $World/Content
@onready var player: Player = $World/Player
@onready var hud: HUD = $HUD

var layout: DungeonLayout
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _floor: Dictionary = {}   ## Vector2i -> true
var _current_cell: Vector2i = Vector2i(9999, 9999)


func _ready() -> void:
	var ts: TileSet = _build_tileset()
	floor_layer.tile_set = ts
	wall_layer.tile_set = ts
	generate(seed_value)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("regenerate_dungeon"):
		generate(0)
		return
	var cell: Vector2i = world_to_cell(player.global_position)
	if cell != _current_cell:
		_current_cell = cell
		if hud != null and hud.minimap != null:
			hud.minimap.set_current(cell)


func generate(p_seed: int) -> void:
	if p_seed == 0:
		rng.randomize()
	else:
		rng.seed = p_seed
	print("Zindan seed: ", rng.seed)

	var gen: DungeonGenerator = DungeonGenerator.new(rng)
	gen.min_rooms = min_rooms
	gen.max_rooms = max_rooms
	layout = gen.generate()

	_clear()
	_assign_room_rects()
	_carve_floor()
	_paint_tiles()
	_populate_rooms()
	_place_gates()

	var start_room: DungeonLayout.Room = layout.get_room(layout.start_pos)
	player.global_position = tile_to_world(_room_center(start_room)) + Vector2(0, 8)
	player.respawn_point = player.global_position
	player.respawn()
	_current_cell = layout.start_pos
	if hud != null:
		if hud.minimap != null:
			hud.minimap.setup(layout)
		hud.show_message("%d ODALI ZİNDAN" % layout.rooms.size())
	generated.emit(layout)


# ---------- Yardımcılar ----------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	var t: Vector2 = world_pos / float(TILE)
	return Vector2i(floori(t.x / CELL.x), floori(t.y / CELL.y))


func tile_to_world(t: Vector2i) -> Vector2:
	return Vector2(t * TILE) + Vector2(TILE * 0.5, TILE * 0.5)


func _room_center(r: DungeonLayout.Room) -> Vector2i:
	return r.grid_pos * CELL + CELL / 2


func _clear() -> void:
	floor_layer.clear()
	wall_layer.clear()
	_floor.clear()
	for c: Node in content.get_children():
		c.queue_free()


# ---------- Geometri ----------

func _assign_room_rects() -> void:
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		var size: Vector2i
		match r.type:
			DungeonLayout.RoomType.START: size = Vector2i(14, 10)
			DungeonLayout.RoomType.CHECKPOINT: size = Vector2i(12, 10)
			DungeonLayout.RoomType.BOSS: size = Vector2i(24, 16)
			_: size = Vector2i(rng.randi_range(14, 22), rng.randi_range(10, 15))
		r.rect = Rect2i(p * CELL + (CELL - size) / 2, size)


func _carve_floor() -> void:
	for p: Vector2i in layout.rooms:
		var rect: Rect2i = layout.get_room(p).rect
		for x: int in range(rect.position.x, rect.end.x):
			for y: int in range(rect.position.y, rect.end.y):
				_floor[Vector2i(x, y)] = true
	for e: Array in layout.get_edges():
		var c: Rect2i = _corridor_rect(e[0], e[1])
		for x: int in range(c.position.x, c.end.x):
			for y: int in range(c.position.y, c.end.y):
				_floor[Vector2i(x, y)] = true


## a solda/üstte, b sağda/altta. Koridor 3 tile genişliğinde.
func _corridor_rect(a: Vector2i, b: Vector2i) -> Rect2i:
	var ra: Rect2i = layout.get_room(a).rect
	var rb: Rect2i = layout.get_room(b).rect
	var center: Vector2i = a * CELL + CELL / 2
	if a.y == b.y:
		return Rect2i(ra.end.x, center.y - 1, rb.position.x - ra.end.x, 3)
	return Rect2i(center.x - 1, ra.end.y, 3, rb.position.y - ra.end.y)


func _paint_tiles() -> void:
	var walls: Dictionary = {}
	for t: Vector2i in _floor:
		var alt: bool = rng.randf() < 0.12
		floor_layer.set_cell(t, SRC_ID, T_FLOOR_ALT if alt else T_FLOOR)
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				var n: Vector2i = t + Vector2i(dx, dy)
				if not _floor.has(n):
					walls[n] = true
	for w: Vector2i in walls:
		# Altında zemin olan duvar = ön yüz (3/4 bakış hissi)
		var face: bool = _floor.has(w + Vector2i.DOWN)
		var bottom: bool = not face and _floor.has(w + Vector2i.UP)
		var atlas: Vector2i = T_WALL_TOP
		if face:
			atlas = T_WALL_FACE
		elif bottom:
			atlas = T_WALL_BOTTOM
		elif _floor.has(w + Vector2i.LEFT) or _floor.has(w + Vector2i.RIGHT):
			atlas = T_WALL_SIDE
		wall_layer.set_cell(w, SRC_ID, atlas)


# ---------- İçerik ----------

func _populate_rooms() -> void:
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		var c: Vector2 = tile_to_world(_room_center(r))
		match r.type:
			DungeonLayout.RoomType.START:
				_spawn_block(TestBlock.Kind.SIGN, c + Vector2(-48, -24), Vector2(16, 14),
					"Başlangıç. Boss'tan önceki odada bir ateş var.\nR: son ateşte doğ | G: yeni zindan")
			DungeonLayout.RoomType.CHECKPOINT:
				var bonfire: Bonfire = Bonfire.new()
				_add_rect_collision(bonfire, Vector2(18, 5), Vector2(0, -2.5))
				bonfire.position = c + Vector2(0, 4)
				content.add_child(bonfire)
			DungeonLayout.RoomType.BOSS:
				var boss: BossPlaceholder = BossPlaceholder.new()
				_add_rect_collision(boss, boss.size, Vector2(0, -boss.size.y * 0.5))
				boss.position = c + Vector2(0, -16)
				content.add_child(boss)
				boss.defeated.connect(func() -> void:
					if hud != null:
						hud.show_message("KARANLIK GERİLEDİ... (boss yenildi)", 3.0))
			_:
				_populate_normal_room(r)


func _populate_normal_room(r: DungeonLayout.Room) -> void:
	var center: Vector2i = _room_center(r)
	var inner: Rect2i = r.rect.grow(-1)
	var used: Dictionary = {}
	var template: int = rng.randi_range(0, 3)
	match template:
		0:  # Simetrik sütunlar
			var ox: int = maxi(3, inner.size.x / 4)
			var oy: int = maxi(3, inner.size.y / 4)
			for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				_try_spawn_at(center + Vector2i(s.x * ox, s.y * oy), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
		1:  # Sandık tarlası
			for i: int in rng.randi_range(5, 9):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
		2:  # Karışık
			for i: int in rng.randi_range(1, 3):
				_try_spawn_random(inner, center, used, TestBlock.Kind.WALL, Vector2(16, 24))
			for i: int in rng.randi_range(2, 5):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
		_:  # Neredeyse boş
			for i: int in rng.randi_range(0, 2):
				_try_spawn_random(inner, center, used, TestBlock.Kind.WALL, Vector2(16, 24))
	_spawn_room_enemies(r, inner, used)


func _spawn_room_enemies(r: DungeonLayout.Room, inner: Rect2i, used: Dictionary) -> void:
	if rng.randf() > enemy_room_chance:
		return
	var count: int = rng.randi_range(enemies_per_room_min, enemies_per_room_max)
	# Başlangıca bitişik odalar daha hafif
	if r.distance <= 1:
		count = mini(count, 1)
	for i: int in count:
		for attempt: int in 20:
			var t: Vector2i = Vector2i(
				rng.randi_range(inner.position.x + 1, inner.end.x - 2),
				rng.randi_range(inner.position.y + 1, inner.end.y - 2))
			if used.has(t):
				continue
			used[t] = true
			var enemy: PaleEnemy = PALE_SCENE.instantiate() as PaleEnemy
			enemy.position = Vector2(t * TILE) + Vector2(TILE * 0.5, TILE)
			content.add_child(enemy)
			break


## Kapı şeritlerini (oda merkezinden geçen 5 tile'lık artı) boş bırakır.
func _is_lane(t: Vector2i, center: Vector2i) -> bool:
	return absi(t.x - center.x) <= 2 or absi(t.y - center.y) <= 2


func _try_spawn_random(inner: Rect2i, center: Vector2i, used: Dictionary, kind: TestBlock.Kind, size: Vector2) -> void:
	for attempt: int in 12:
		var t: Vector2i = Vector2i(
			rng.randi_range(inner.position.x + 1, inner.end.x - 2),
			rng.randi_range(inner.position.y + 1, inner.end.y - 2))
		if _try_spawn_at(t, inner, used, kind, size, center):
			return


func _try_spawn_at(t: Vector2i, inner: Rect2i, used: Dictionary, kind: TestBlock.Kind, size: Vector2, center: Vector2i = Vector2i(-99999, -99999)) -> bool:
	if not inner.has_point(t) or used.has(t):
		return false
	if center.x != -99999 and _is_lane(t, center):
		return false
	# Komşu tile'ları da işaretle -> blokların arası en az 1 tile açık
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			used[t + Vector2i(dx, dy)] = true
	_spawn_block(kind, Vector2(t * TILE) + Vector2(TILE * 0.5, TILE), size)
	return true


func _place_gates() -> void:
	for e: Array in layout.get_edges():
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		var ta: DungeonLayout.RoomType = layout.get_room(a).type
		var tb: DungeonLayout.RoomType = layout.get_room(b).type
		# Başlangıç ve boss girişleri açık kalsın
		if ta == DungeonLayout.RoomType.START or tb == DungeonLayout.RoomType.START:
			continue
		if ta == DungeonLayout.RoomType.BOSS or tb == DungeonLayout.RoomType.BOSS:
			continue
		var roll: float = rng.randf()
		var kind: int = -1
		if roll < barrier_gate_chance:
			kind = TestBlock.Kind.MAGIC_BARRIER
		elif roll < barrier_gate_chance + crate_gate_chance:
			kind = TestBlock.Kind.CRATE
		if kind == -1:
			continue
		var c: Rect2i = _corridor_rect(a, b)
		var horizontal: bool = a.y == b.y
		if horizontal:
			var mid_x: int = c.position.x + c.size.x / 2
			if kind == TestBlock.Kind.MAGIC_BARRIER:
				_spawn_block(TestBlock.Kind.MAGIC_BARRIER, Vector2(mid_x * TILE + TILE * 0.5, c.end.y * TILE), Vector2(16, 48))
			else:
				for y: int in range(c.position.y, c.end.y):
					_spawn_block(TestBlock.Kind.CRATE, Vector2(mid_x * TILE + TILE * 0.5, (y + 1) * TILE), Vector2(14, 14))
		else:
			var mid_y: int = c.position.y + c.size.y / 2
			if kind == TestBlock.Kind.MAGIC_BARRIER:
				_spawn_block(TestBlock.Kind.MAGIC_BARRIER, Vector2(c.position.x * TILE + c.size.x * TILE * 0.5, (mid_y + 1) * TILE), Vector2(48, 16))
			else:
				for x: int in range(c.position.x, c.end.x):
					_spawn_block(TestBlock.Kind.CRATE, Vector2(x * TILE + TILE * 0.5, (mid_y + 1) * TILE), Vector2(14, 14))


func _spawn_block(kind: TestBlock.Kind, pos: Vector2, size: Vector2, message: String = "") -> TestBlock:
	var block: TestBlock = TestBlock.new()
	var cs: CollisionShape2D = CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	block.add_child(cs)
	block.kind = kind
	block.size = size
	if message != "":
		block.message = message
	block.position = pos
	content.add_child(block)
	return block


func _add_rect_collision(body: CollisionObject2D, size: Vector2, offset: Vector2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	cs.position = offset
	body.add_child(cs)


# ---------- Placeholder TileSet (kodla üretilen beyaz karolar) ----------

func _build_tileset() -> TileSet:
	var img: Image = Image.create(TILE * 6, TILE, false, Image.FORMAT_RGBA8)
	# 0: zemin
	_fill_tile(img, 0, Color(0.80, 0.81, 0.78), Color(0.74, 0.75, 0.72))
	# 1: duvar üstü
	_fill_tile(img, 1, Color(0.97, 0.97, 0.97), Color(0.35, 0.35, 0.4))
	# 2: duvar ön yüzü (tuğla çizgili)
	_fill_tile(img, 2, Color(0.62, 0.62, 0.67), Color(0.45, 0.45, 0.5))
	for x: int in TILE:
		img.set_pixel(2 * TILE + x, 7, Color(0.5, 0.5, 0.55))
		img.set_pixel(2 * TILE + x, 0, Color(0.97, 0.97, 0.97))  # üst kenar açık
	for y: int in range(1, 7):
		img.set_pixel(2 * TILE + 8, y, Color(0.5, 0.5, 0.55))
	for y: int in range(8, 15):
		img.set_pixel(2 * TILE + 3, y, Color(0.5, 0.5, 0.55))
	# 3: zemin varyasyonu
	_fill_tile(img, 3, Color(0.77, 0.78, 0.75), Color(0.74, 0.75, 0.72))
	img.set_pixel(3 * TILE + 5, 6, Color(0.68, 0.69, 0.66))
	img.set_pixel(3 * TILE + 10, 11, Color(0.68, 0.69, 0.66))
	# 4: alt duvar (duvar üstüyle aynı görünüm)
	_fill_tile(img, 4, Color(0.97, 0.97, 0.97), Color(0.35, 0.35, 0.4))
	# 5: yan duvar (duvar üstüyle aynı görünüm)
	_fill_tile(img, 5, Color(0.97, 0.97, 0.97), Color(0.35, 0.35, 0.4))

	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, SRC_ID)
	var half: float = TILE * 0.5
	var square: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	var top_y: float = -half + bottom_wall_margin
	var bottom_rect: PackedVector2Array = PackedVector2Array([
		Vector2(-half, top_y), Vector2(half, top_y), Vector2(half, half), Vector2(-half, half)])
	for coords: Vector2i in [T_FLOOR, T_WALL_TOP, T_WALL_FACE, T_FLOOR_ALT, T_WALL_BOTTOM, T_WALL_SIDE]:
		src.create_tile(coords)
		if coords == T_WALL_SIDE:
			var td: TileData = src.get_tile_data(coords, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, square)
			td.y_sort_origin = side_wall_sort_offset
		elif coords == T_WALL_TOP or coords == T_WALL_FACE:
			var td: TileData = src.get_tile_data(coords, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, square)
		elif coords == T_WALL_BOTTOM:
			var td: TileData = src.get_tile_data(coords, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, bottom_rect)
			# Y-sort noktası tile'ın alt kenarı: karakter duvara taşınca duvarın arkasında kalsın
			td.y_sort_origin = int(half)
	return ts


func _fill_tile(img: Image, index: int, fill: Color, edge: Color) -> void:
	for x: int in TILE:
		for y: int in TILE:
			var on_edge: bool = x == TILE - 1 or y == TILE - 1
			img.set_pixel(index * TILE + x, y, edge if on_edge else fill)
