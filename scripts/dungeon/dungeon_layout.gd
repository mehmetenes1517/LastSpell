class_name DungeonLayout
extends RefCounted
## Odaların ızgara üzerindeki yerleşimi ve bağlantıları (saf veri, sahneden bağımsız).

## NORMAL: üretici çıktısı (henüz tipsiz). Dungeon bunları ARENA/HALL/... olarak türlere ayırır.
## BOSS: en uzak çıkmaz oda. Son seviyede boss, diğerlerinde PORTAL odasına dönüşür.
enum RoomType { NORMAL, START, CHECKPOINT, BOSS, ARENA, HALL, STOREROOM, PASSAGE, ELITE, PORTAL, MERCHANT, LIBRARY }


class Room:
	extends RefCounted
	var grid_pos: Vector2i
	var type: RoomType = RoomType.NORMAL
	var connections: Array[Vector2i] = []   ## bağlı komşu odaların grid_pos'u
	var distance: int = 0                   ## başlangıçtan BFS mesafesi
	var rect: Rect2i = Rect2i()             ## zemin karoları (tile koordinatı)

	func _init(p: Vector2i) -> void:
		grid_pos = p

	func is_connected_to(other: Vector2i) -> bool:
		return connections.has(other)


var rooms: Dictionary = {}   ## Vector2i -> Room
var start_pos: Vector2i = Vector2i.ZERO
var boss_pos: Vector2i = Vector2i.ZERO
var checkpoint_pos: Vector2i = Vector2i.ZERO
var has_merchant: bool = false
var merchant_pos: Vector2i = Vector2i.ZERO


func get_room(p: Vector2i) -> Room:
	return rooms.get(p) as Room


func connect_rooms(a: Vector2i, b: Vector2i) -> void:
	var ra: Room = get_room(a)
	var rb: Room = get_room(b)
	if not ra.connections.has(b):
		ra.connections.append(b)
	if not rb.connections.has(a):
		rb.connections.append(a)


## Her bağlantı yalnızca bir kez (a < b sırasıyla) döner.
func get_edges() -> Array[Array]:
	var edges: Array[Array] = []
	for p: Vector2i in rooms:
		for q: Vector2i in get_room(p).connections:
			if p.x < q.x or (p.x == q.x and p.y < q.y):
				edges.append([p, q])
	return edges
