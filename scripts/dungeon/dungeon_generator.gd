class_name DungeonGenerator
extends RefCounted
## Izgara tabanlı rastgele zindan yerleşimi üretir.
## - Başlangıç odasından rastgele büyüme (ağaç yapısı, kalabalık kümelenmeyi engeller)
## - Boss odası: başlangıca en uzak "çıkmaz" oda (tek bağlantı)
## - Checkpoint (bonfire) odası: boss odasına bağlı tek oda
## - Boss ve checkpoint dışında birkaç ekstra döngü bağlantısı

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var min_rooms: int = 15
var max_rooms: int = 20
var min_boss_distance: int = 5
var extra_loop_chance: float = 0.12
var max_attempts: int = 200

var rng: RandomNumberGenerator


func _init(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng


func generate() -> DungeonLayout:
	for attempt: int in max_attempts:
		var layout: DungeonLayout = _try_generate()
		if layout != null:
			return layout
	push_warning("DungeonGenerator: koşullar sağlanamadı, son deneme gevşek kurallarla.")
	min_boss_distance = 2
	return _try_generate()


## Hızlı / Brainrot modu: Başlangıç -> 1 Savaş Odası -> Portal / Boss (toplam 3 oda).
## Başlangıç odasında zaten kontrol noktası (Checkpoint) bulunduğu için ekstra ara oda gerekmez.
func generate_rush() -> DungeonLayout:
	var layout: DungeonLayout = DungeonLayout.new()

	var p_start: Vector2i = Vector2i.ZERO
	var dir1: Vector2i = [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT].pick_random()
	var p_combat: Vector2i = p_start + dir1
	var next_dirs: Array[Vector2i] = []
	for d: Vector2i in DIRS:
		if p_combat + d != p_start:
			next_dirs.append(d)
	var p_end: Vector2i = p_combat + next_dirs[rng.randi() % next_dirs.size()]

	var r_start: DungeonLayout.Room = DungeonLayout.Room.new(p_start)
	r_start.type = DungeonLayout.RoomType.START
	var r_combat: DungeonLayout.Room = DungeonLayout.Room.new(p_combat)
	r_combat.type = DungeonLayout.RoomType.NORMAL
	var r_end: DungeonLayout.Room = DungeonLayout.Room.new(p_end)
	r_end.type = DungeonLayout.RoomType.BOSS

	layout.rooms[p_start] = r_start
	layout.rooms[p_combat] = r_combat
	layout.rooms[p_end] = r_end
	layout.start_pos = p_start
	layout.checkpoint_pos = p_start
	layout.boss_pos = p_end

	layout.connect_rooms(p_start, p_combat)
	layout.connect_rooms(p_combat, p_end)
	_compute_distances(layout)
	return layout


## Debug modu: Başlangıç odasının hemen kuzeyinde doğrudan Boss odası (2 oda).
func generate_boss_debug() -> DungeonLayout:
	var layout: DungeonLayout = DungeonLayout.new()
	var p_start: Vector2i = Vector2i.ZERO
	var p_boss: Vector2i = Vector2i.UP
	var r_start: DungeonLayout.Room = DungeonLayout.Room.new(p_start)
	r_start.type = DungeonLayout.RoomType.START
	var r_boss: DungeonLayout.Room = DungeonLayout.Room.new(p_boss)
	r_boss.type = DungeonLayout.RoomType.BOSS
	layout.rooms[p_start] = r_start
	layout.rooms[p_boss] = r_boss
	layout.start_pos = p_start
	layout.checkpoint_pos = p_start
	layout.boss_pos = p_boss
	layout.connect_rooms(p_start, p_boss)
	_compute_distances(layout)
	return layout


## Boss odasının hemen ardına yalnızca boss yenilince açılan Tüccar odasını ekler.
func attach_merchant_room(layout: DungeonLayout) -> bool:
	var boss_room: DungeonLayout.Room = layout.get_room(layout.boss_pos)
	if boss_room == null:
		return false
	# Tercihen boss'a giriş yönünün karşı tarafına (düz devam eden oda) ekle
	var preferred_dirs: Array[Vector2i] = []
	if not boss_room.connections.is_empty():
		var forward: Vector2i = layout.boss_pos - boss_room.connections[0]
		preferred_dirs.append(forward)
	for d: Vector2i in DIRS:
		if not preferred_dirs.has(d):
			preferred_dirs.append(d)
	for d: Vector2i in preferred_dirs:
		var cand: Vector2i = layout.boss_pos + d
		if layout.rooms.has(cand):
			continue
		var r_m: DungeonLayout.Room = DungeonLayout.Room.new(cand)
		r_m.type = DungeonLayout.RoomType.MERCHANT
		layout.rooms[cand] = r_m
		layout.connect_rooms(layout.boss_pos, cand)
		layout.has_merchant = true
		layout.merchant_pos = cand
		_compute_distances(layout)
		return true
	return false


func _try_generate() -> DungeonLayout:
	var layout: DungeonLayout = DungeonLayout.new()
	var target: int = rng.randi_range(min_rooms, max_rooms)

	var start: DungeonLayout.Room = DungeonLayout.Room.new(Vector2i.ZERO)
	start.type = DungeonLayout.RoomType.START
	layout.rooms[Vector2i.ZERO] = start
	layout.start_pos = Vector2i.ZERO

	var stall: int = 0
	while layout.rooms.size() < target and stall < 2000:
		stall += 1
		var keys: Array = layout.rooms.keys()
		var from: Vector2i = keys[rng.randi() % keys.size()]
		var dir: Vector2i = DIRS[rng.randi() % DIRS.size()]
		var cand: Vector2i = from + dir
		if layout.rooms.has(cand):
			continue
		# Adayın zaten 1'den fazla dolu komşusu varsa reddet -> dallanan koridorlar
		if _occupied_neighbor_count(layout, cand) > 1:
			continue
		# Bir odadan en fazla 3 çıkış
		if layout.get_room(from).connections.size() >= 3:
			continue
		layout.rooms[cand] = DungeonLayout.Room.new(cand)
		layout.connect_rooms(from, cand)

	if layout.rooms.size() < min_rooms:
		return null

	_compute_distances(layout)

	# Boss: en uzak çıkmaz oda (başlangıç hariç)
	var boss: DungeonLayout.Room = null
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		if r.type == DungeonLayout.RoomType.START or r.connections.size() != 1:
			continue
		if boss == null or r.distance > boss.distance:
			boss = r
	if boss == null or boss.distance < min_boss_distance:
		return null

	var checkpoint: DungeonLayout.Room = layout.get_room(boss.connections[0])
	if checkpoint.type == DungeonLayout.RoomType.START:
		return null
	boss.type = DungeonLayout.RoomType.BOSS
	checkpoint.type = DungeonLayout.RoomType.CHECKPOINT
	layout.boss_pos = boss.grid_pos
	layout.checkpoint_pos = checkpoint.grid_pos

	# Ekstra döngüler (boss odası her zaman tek girişli kalır)
	for p: Vector2i in layout.rooms:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var q: Vector2i = p + d
			if not layout.rooms.has(q) or layout.get_room(p).is_connected_to(q):
				continue
			if p == layout.boss_pos or q == layout.boss_pos:
				continue
			if rng.randf() < extra_loop_chance:
				layout.connect_rooms(p, q)

	_compute_distances(layout)
	return layout


func _occupied_neighbor_count(layout: DungeonLayout, p: Vector2i) -> int:
	var n: int = 0
	for d: Vector2i in DIRS:
		if layout.rooms.has(p + d):
			n += 1
	return n


func _compute_distances(layout: DungeonLayout) -> void:
	for p: Vector2i in layout.rooms:
		layout.get_room(p).distance = -1
	var queue: Array[Vector2i] = [layout.start_pos]
	layout.get_room(layout.start_pos).distance = 0
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var cur_room: DungeonLayout.Room = layout.get_room(cur)
		for nb: Vector2i in cur_room.connections:
			var nr: DungeonLayout.Room = layout.get_room(nb)
			if nr.distance == -1:
				nr.distance = cur_room.distance + 1
				queue.append(nb)
