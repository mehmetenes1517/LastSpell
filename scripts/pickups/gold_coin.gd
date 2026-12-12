class_name GoldCoin
extends Node2D
## Kırılan sandıklardan saçılan altın. Zıplayıp yere düşer, oyuncu yaklaşınca ona doğru uçar.

@export var value: int = 5
@export var magnet_radius: float = 46.0
@export var magnet_delay: float = 0.45

var _vel: Vector2 = Vector2.ZERO    ## yatay savrulma
var _z: float = 0.0                 ## yerden yükseklik
var _vz: float = 0.0
var _age: float = 0.0
var _t: float = randf() * TAU
var _grounded: bool = false
var _player: Player
var _collected: bool = false


## Sandıktan rastgele yöne fırlatır
static func burst(parent: Node, origin: Vector2, count: int, each_value: int = 5) -> void:
	for i: int in count:
		var coin: GoldCoin = GoldCoin.new()
		coin.value = each_value
		coin.position = origin
		parent.add_child(coin)
		var a: float = randf() * TAU
		coin._vel = Vector2(cos(a), sin(a) * 0.6) * randf_range(25.0, 55.0)
		coin._vz = randf_range(90.0, 140.0)
		coin._z = 8.0


func _ready() -> void:
	add_to_group("coin")
	_player = get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	_age += delta
	_t += delta * 9.0
	if not _grounded:
		position += _vel * delta
		_vz -= 460.0 * delta
		_z += _vz * delta
		if _z <= 0.0:
			_z = 0.0
			if absf(_vz) > 40.0:
				_vz = -_vz * 0.45     # küçük zıplama
				_vel *= 0.55
			else:
				_grounded = true
				_vel = Vector2.ZERO
	elif _age > magnet_delay:
		_try_magnet(delta)
	if not _collected and _age > magnet_delay and _player != null and is_instance_valid(_player) and not _player.is_dead:
		if global_position.distance_to(_player.global_position + Vector2(0, -6)) < 9.0:
			_collect()
	queue_redraw()


func _try_magnet(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var target: Vector2 = _player.global_position + Vector2(0, -6)
	var d: float = global_position.distance_to(target)
	if d < magnet_radius:
		# Yaklaştıkça hızlanır
		var speed: float = lerpf(70.0, 260.0, 1.0 - d / magnet_radius)
		global_position = global_position.move_toward(target, speed * delta)
		_z = lerpf(_z, 3.0, 0.2)


func _collect() -> void:
	_collected = true
	if _player != null:
		_player.add_gold(value)
	queue_free()


func _draw() -> void:
	# Yer gölgesi
	draw_rect(Rect2(-3, -1, 6, 2), Color(0, 0, 0, 0.3))
	var c: Vector2 = Vector2(0, -3.0 - _z)
	var w: float = maxf(absf(cos(_t)) * 3.0, 0.8)   # dönerken inceliyor
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		pts.append(c + Vector2(cos(a) * w, sin(a) * 3.0))
	draw_colored_polygon(pts, Color(0.98, 0.78, 0.15))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.65, 0.4, 0.05), 1.0)
	if w > 1.6:
		draw_rect(Rect2(c + Vector2(-w * 0.4, -1.8), Vector2(1, 2)), Color(1.0, 0.95, 0.65))
