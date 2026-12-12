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
const TILES_TEX: Texture2D = preload("res://Assets/Tiles/walls_floor.png")
## walls_floor.png içindeki karo koordinatları (16x16)
## Zemin: 2x2 dikişsiz taş döşeme; konumun paritesine göre seçilir
const T_FLOOR_SET: Array[Vector2i] = [Vector2i(0, 21), Vector2i(1, 21), Vector2i(0, 22), Vector2i(1, 22)]
## Daha açık tonlu döşeme (rastgele 2x2 yamalar)
const T_FLOOR_ALT_SET: Array[Vector2i] = [Vector2i(11, 21), Vector2i(12, 21), Vector2i(11, 22), Vector2i(12, 22)]
## Duvar üstü: karanlık boşluk
const T_WALL_TOP: Vector2i = Vector2i(1, 1)
## Duvarın odaya bakan ön yüzü (parke taşı)
const T_WALL_FACE: Vector2i = Vector2i(1, 3)
## Ön yüzün üstündeki taş kenar (dekor, çarpışmasız)
const T_WALL_RIM: Vector2i = Vector2i(1, 2)
## Alt duvar (üstünde zemin olan): üst kenarında taş bordür. Collision'ı aşağı kaydırılmış,
## 3/4 bakışta karakter duvarın üstüne biraz taşabilir
const T_WALL_BOTTOM: Vector2i = Vector2i(1, 0)
## Yan duvarlar: bordür zemine bakan tarafta. Karakterin yanından taşan asa/sprite duvarın
## arkasında kalsın diye y-sort noktası aşağı kaydırılmış
const T_WALL_SIDE_L: Vector2i = Vector2i(2, 1)   ## odanın sol duvarı (zemin sağda)
const T_WALL_SIDE_R: Vector2i = Vector2i(0, 1)   ## odanın sağ duvarı (zemin solda)
## T_WALL_RIM'in çarpışmalı alternatifi (dışa dönen köşelerde duvar katmanında kullanılır)
const RIM_SOLID_ALT: int = 1
## Arka plan = duvar üstü boşluğun rengi
const VOID_COLOR: Color = Color(0.114, 0.11, 0.169)
const TORCH_SCENE_TEX: Texture2D = preload("res://Assets/Tiles/fire_animation.png")

## Düşman havuzu: [sahne, ağırlık, ilk görüleceği min. oda mesafesi, oda başına en fazla]
const ENEMY_TABLE: Array = [
	[preload("res://scenes/enemies/pale.tscn"), 5.0, 1, 3],             # Solgun Yalvaran
	[preload("res://scenes/enemies/seething_woe.tscn"), 3.0, 1, 2],     # Kaynayan Keder
	[preload("res://scenes/enemies/still_reciprocant.tscn"), 2.5, 2, 2],# Durağan Karşılıkçı
	[preload("res://scenes/enemies/smiling_cajoler.tscn"), 1.5, 3, 1],  # Gülümseyen Ayartıcı
	[preload("res://scenes/enemies/still_witness.tscn"), 1.2, 3, 1],    # Durağan Tanık
]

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
## Duvar yüzlerinin üstündeki taş kenar: y-sort dışında, her şeyin (meşale, karakter başı) arkasında
var decor_layer: TileMapLayer
var _current_cell: Vector2i = Vector2i(9999, 9999)


func _ready() -> void:
	add_to_group("dungeon")
	var ts: TileSet = _build_tileset()
	floor_layer.tile_set = ts
	wall_layer.tile_set = ts
	decor_layer = TileMapLayer.new()
	decor_layer.name = "DecorLayer"
	decor_layer.tile_set = ts
	decor_layer.z_index = -4   # zeminin (-5) üstünde, y-sort'lu dünyanın altında
	add_child(decor_layer)
	move_child(decor_layer, floor_layer.get_index() + 1)
	var bg: ColorRect = get_node_or_null("Background/ColorRect") as ColorRect
	if bg != null:
		bg.color = VOID_COLOR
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


## Verilen noktanın bulunduğu oda hücresinin dünya koordinatlı sınırı.
## Hücre, odayı ve koridorların yarısını kapsar; yani savaşçı koridorun ortasına kadar gidebilir
## ama komşu odaya geçemez.
func get_room_bounds(world_pos: Vector2) -> Rect2:
	var cell: Vector2i = world_to_cell(world_pos)
	return Rect2(Vector2(cell * CELL * TILE), Vector2(CELL * TILE))


func tile_to_world(t: Vector2i) -> Vector2:
	return Vector2(t * TILE) + Vector2(TILE * 0.5, TILE * 0.5)


func _room_center(r: DungeonLayout.Room) -> Vector2i:
	return r.grid_pos * CELL + CELL / 2


func _clear() -> void:
	floor_layer.clear()
	wall_layer.clear()
	decor_layer.clear()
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
	var alt_blocks: Dictionary = {}   ## 2x2 blok -> açık tonlu mu
	for t: Vector2i in _floor:
		var block: Vector2i = Vector2i(floori(t.x / 2.0), floori(t.y / 2.0))
		if not alt_blocks.has(block):
			alt_blocks[block] = rng.randf() < 0.05
		var idx: int = posmod(t.x, 2) + posmod(t.y, 2) * 2
		var variants: Array[Vector2i] = T_FLOOR_ALT_SET if alt_blocks[block] else T_FLOOR_SET
		floor_layer.set_cell(t, SRC_ID, variants[idx])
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
		else:
			# Yan kenar bordürü sadece köşe olmayan noktalarda: üstündeki ve altındaki hücre de
			# aynı yönde zemine bakmalı. Segmentin uç noktaları (köşeler) düz duvar olarak kalır.
			for side: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT]:
				if _floor.has(w + side) and _is_side_wall(w + Vector2i.UP, side) and _is_side_wall(w + Vector2i.DOWN, side):
					atlas = T_WALL_SIDE_L if side == Vector2i.RIGHT else T_WALL_SIDE_R
					break
		var alt: int = 0
		# Dışa dönen köşe: ön yüz sırasının ucunda, hemen üstündeki yan duvar hücresi.
		# Burada koyu boşluk yerine taş kenar şeridi devam eder (çarpışmalı alternatif karo).
		if atlas == T_WALL_TOP and _is_convex_corner_cap(w):
			atlas = T_WALL_RIM
			alt = RIM_SOLID_ALT
		wall_layer.set_cell(w, SRC_ID, atlas, alt)
	# Tek başına kalan (üstünde/altında devamı olmayan) yan bordür parçalarını düz duvara çevir:
	# boşlukta asılı duran küçük bir şerit gibi görünüyordu.
	for w: Vector2i in walls:
		var cur: Vector2i = wall_layer.get_cell_atlas_coords(w)
		if cur != T_WALL_SIDE_L and cur != T_WALL_SIDE_R:
			continue
		if wall_layer.get_cell_atlas_coords(w + Vector2i.UP) != cur and wall_layer.get_cell_atlas_coords(w + Vector2i.DOWN) != cur:
			wall_layer.set_cell(w, SRC_ID, T_WALL_TOP)
	# Ön yüzlerin üstüne taş kenar (boş hücreye; çarpışmasız dekor)
	for w: Vector2i in walls:
		if _floor.has(w + Vector2i.DOWN):
			var above: Vector2i = w + Vector2i.UP
			if not walls.has(above) and not _floor.has(above):
				decor_layer.set_cell(above, SRC_ID, T_WALL_RIM)
	_place_torches(walls)


## Ön yüz sırasının ucundaki köşe tuğlasının hemen üstündeki hücre mi?
## (yanında zemin var, altında zemin olmayan bir ön yüz hücresi var)
func _is_convex_corner_cap(c: Vector2i) -> bool:
	if _floor.has(c):
		return false
	var below: Vector2i = c + Vector2i.DOWN
	if _floor.has(below) or not _floor.has(below + Vector2i.DOWN):
		return false
	return _floor.has(c + Vector2i.LEFT) or _floor.has(c + Vector2i.RIGHT)


## Hücre bir yan duvar mı? (zemin değil, yanında zemin var, ön yüz/alt duvar değil)
func _is_side_wall(c: Vector2i, side: Vector2i) -> bool:
	if _floor.has(c) or not _floor.has(c + side):
		return false
	return not _floor.has(c + Vector2i.DOWN) and not _floor.has(c + Vector2i.UP)


## Ön yüz duvarlarına aralıklı meşaleler (fire_animation.png, 6 kare)
func _place_torches(walls: Dictionary) -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.set_animation_speed("default", 9.0)
	for i: int in 6:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = TORCH_SCENE_TEX
		at.region = Rect2(0, i * 48, 32, 48)
		frames.add_frame("default", at)
	for w: Vector2i in walls:
		if not _floor.has(w + Vector2i.DOWN) or posmod(w.x, 5) != 0:
			continue
		# Komşu yüzler de duvar olsun (köşelere/koridor ağızlarına koyma)
		if not (_floor.has(w + Vector2i(-1, 1)) and _floor.has(w + Vector2i(1, 1))):
			continue
		if rng.randf() > 0.55:
			continue
		var torch: AnimatedSprite2D = AnimatedSprite2D.new()
		torch.sprite_frames = frames
		torch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Duvar yüzünün ortasına; y-sort için kök noktası yüzün alt kenarı
		torch.position = Vector2(w * TILE) + Vector2(TILE * 0.5, TILE)
		# Meşale ön yüz karosunun içinde dursun (üstteki taş kenara taşmasın)
		torch.offset = Vector2(0, -12)
		torch.frame = rng.randi_range(0, 5)
		torch.play()
		content.add_child(torch)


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
	var type_counts: Dictionary = {}   ## sahne -> bu odadaki adet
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
			var scene: PackedScene = _pick_enemy(r.distance, type_counts)
			if scene == null:
				break
			var enemy: Enemy = scene.instantiate() as Enemy
			enemy.position = Vector2(t * TILE) + Vector2(TILE * 0.5, TILE)
			content.add_child(enemy)
			break


## Kapı şeritlerini (oda merkezinden geçen 5 tile'lık artı) boş bırakır.
func _is_lane(t: Vector2i, center: Vector2i) -> bool:
	return absi(t.x - center.x) <= 2 or absi(t.y - center.y) <= 2


## Oda derinliğine göre ağırlıklı rastgele düşman seçer (oda başına üst sınırlara uyar)
func _pick_enemy(distance: int, type_counts: Dictionary) -> PackedScene:
	var pool: Array = []
	var total: float = 0.0
	for entry: Array in ENEMY_TABLE:
		if distance < entry[2] or type_counts.get(entry[0], 0) >= entry[3]:
			continue
		pool.append(entry)
		total += entry[1]
	if pool.is_empty():
		return null
	var roll: float = rng.randf() * total
	for entry: Array in pool:
		roll -= entry[1]
		if roll <= 0.0:
			type_counts[entry[0]] = type_counts.get(entry[0], 0) + 1
			return entry[0]
	var last: Array = pool[pool.size() - 1]
	type_counts[last[0]] = type_counts.get(last[0], 0) + 1
	return last[0]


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


# ---------- TileSet (Assets/Tiles/walls_floor.png) ----------

func _build_tileset() -> TileSet:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = TILES_TEX
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, SRC_ID)
	var half: float = TILE * 0.5
	var square: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	var top_y: float = -half + bottom_wall_margin
	var bottom_rect: PackedVector2Array = PackedVector2Array([
		Vector2(-half, top_y), Vector2(half, top_y), Vector2(half, half), Vector2(-half, half)])

	var all: Array[Vector2i] = []
	all.append_array(T_FLOOR_SET)
	all.append_array(T_FLOOR_ALT_SET)
	all.append_array([T_WALL_TOP, T_WALL_FACE, T_WALL_RIM, T_WALL_BOTTOM, T_WALL_SIDE_L, T_WALL_SIDE_R])
	for coords: Vector2i in all:
		if src.has_tile(coords):
			continue
		src.create_tile(coords)
		var td: TileData = src.get_tile_data(coords, 0)
		match coords:
			T_WALL_SIDE_L, T_WALL_SIDE_R:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
				td.y_sort_origin = side_wall_sort_offset
			T_WALL_TOP, T_WALL_FACE:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
			T_WALL_BOTTOM:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, bottom_rect)
				# Y-sort noktası tile'ın alt kenarı: karakter duvara taşınca duvarın arkasında kalsın
				td.y_sort_origin = int(half)
	# Çarpışmalı taş kenar alternatifi (dışa dönen köşelerde duvar katmanında kullanılır)
	var alt_id: int = src.create_alternative_tile(T_WALL_RIM, RIM_SOLID_ALT)
	var rim_td: TileData = src.get_tile_data(T_WALL_RIM, alt_id)
	rim_td.add_collision_polygon(0)
	rim_td.set_collision_polygon_points(0, 0, square)
	rim_td.y_sort_origin = side_wall_sort_offset
	return ts
