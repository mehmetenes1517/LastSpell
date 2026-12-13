class_name RelicPickup
extends Node2D
## Kırılabilir sandık/vazolardan düşen 3 nadir yadigâr (Health / Stamina / Corruption kalıcı buff).
## Her biri koşu boyunca bir kez bulunabilir ve toplandığında güçlendirdiği HUD barının yanında görünür.

enum Kind { HEALTH, STAMINA, CORRUPTION }

const TEX_HEALTH: Texture2D = preload("res://Assets/Pickups/relic_vitality_16x16.png")
const TEX_STAMINA: Texture2D = preload("res://Assets/Pickups/relic_vigor_16x16.png")
const TEX_CORRUPTION: Texture2D = preload("res://Assets/Pickups/relic_ward_16x16.png")
const SFX_PICKUP: AudioStream = preload("res://Assets/SFX/Spell/Impact/Spell Impact 2.wav")

@export var kind: Kind = Kind.HEALTH
@export var magnet_radius: float = 64.0
@export var pickup_radius: float = 16.0
@export var magnet_delay: float = 0.42

var _vel: Vector2 = Vector2.ZERO
var _z: float = 8.0
var _vz: float = 105.0
var _age: float = 0.0
var _collected: bool = false
var _player: Player = null


## Kırılan sandık/vazodan henüz bulunmamış 3 yadigârdan birini şansa bağlı düşürür.
static func try_spawn_from_breakable(parent: Node, origin: Vector2, drop_chance: float = 0.10) -> RelicPickup:
	if parent == null or randf() > drop_chance:
		return null
	var tree: SceneTree = parent.get_tree()
	if tree == null:
		return null
	var p: Player = tree.get_first_node_in_group("player") as Player
	if p == null or not is_instance_valid(p):
		return null

	# Zaten oyuncuda olan veya yerde bekleyen yadigârları havuzdan çıkar
	var in_world: Dictionary = {}
	for n: Node in tree.get_nodes_in_group("relic_pickup"):
		var rp: RelicPickup = n as RelicPickup
		if rp != null and is_instance_valid(rp) and not rp._collected:
			in_world[rp.kind] = true

	var pool: Array[Kind] = []
	for k: Kind in [Kind.HEALTH, Kind.STAMINA, Kind.CORRUPTION]:
		if not p.has_relic(int(k)) and not in_world.has(k):
			pool.append(k)
	if pool.is_empty():
		return null

	var chosen: Kind = pool[randi() % pool.size()]
	return spawn(parent, origin, chosen)


static func spawn(parent: Node, origin: Vector2, p_kind: Kind) -> RelicPickup:
	if parent == null:
		return null
	var drop: RelicPickup = RelicPickup.new()
	drop.kind = p_kind
	drop.position = origin
	parent.add_child(drop)
	drop.global_position = origin
	drop.reset_physics_interpolation()
	var a: float = randf() * TAU
	drop._vel = Vector2(cos(a), sin(a) * 0.65) * randf_range(24.0, 44.0)
	drop._vz = randf_range(105.0, 135.0)
	drop._z = 8.0
	return drop


func _ready() -> void:
	add_to_group("relic_pickup")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 12


func _accent_color() -> Color:
	match kind:
		Kind.HEALTH:
			return Color(1.0, 0.30, 0.36)
		Kind.STAMINA:
			return Color(1.0, 0.84, 0.32)
		_:
			return Color(0.76, 0.48, 1.0)


func _icon_tex() -> Texture2D:
	match kind:
		Kind.HEALTH:
			return TEX_HEALTH
		Kind.STAMINA:
			return TEX_STAMINA
		_:
			return TEX_CORRUPTION


func _popup_text() -> String:
	match kind:
		Kind.HEALTH:
			return "+2 MAX HP"
		Kind.STAMINA:
			return "+STAMINA"
		_:
			return "+OVERN TIME"


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta

	if _z > 0.0 or _vz > 0.0:
		_vz -= 440.0 * delta
		_z += _vz * delta
		if _z <= 0.0:
			_z = 0.0
			_vz = -_vz * 0.35 if absf(_vz) > 36.0 else 0.0
			_vel *= 0.55

	position += _vel * delta
	_vel *= maxf(0.0, 1.0 - 4.5 * delta)

	if _age >= magnet_delay:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Player
		if _player != null and not _player.is_dead:
			var target: Vector2 = _player.global_position + Vector2(0, -10)
			var dist: float = global_position.distance_to(target)
			if dist <= pickup_radius:
				_collect()
				return
			elif dist <= magnet_radius:
				var spd: float = lerpf(85.0, 260.0, 1.0 - dist / magnet_radius)
				global_position = global_position.move_toward(target, spd * delta)

	queue_redraw()


func _collect() -> void:
	_collected = true
	var col: Color = _accent_color()
	if _player != null and is_instance_valid(_player):
		_player.apply_relic_buff(int(kind))
		Sfx.play_at(self, global_position, SFX_PICKUP, -2.5, 0.03, 1.38)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -8), col, 12)
		DamageNumber.spawn(get_parent(), global_position + Vector2(0, -10), _popup_text(), col, 9)
	queue_free()


func _draw() -> void:
	var bob: float = sin(_age * 5.2) * 2.0
	var pulse: float = 0.5 + 0.5 * sin(_age * 6.5)
	var col: Color = _accent_color()

	# Zemin gölgesi ve yumuşak yadigâr parıltısı
	draw_circle(Vector2(0.0, 1.0), 6.0, Color(0.0, 0.0, 0.0, 0.38))
	draw_circle(Vector2(0.0, -7.0 - _z + bob), 9.0 + pulse * 2.0, Color(col.r, col.g, col.b, 0.16 + 0.12 * pulse))
	draw_arc(Vector2(0.0, -7.0 - _z + bob), 9.0 + pulse * 1.5, 0.0, TAU, 16, Color(col.r, col.g, col.b, 0.42 + 0.25 * pulse), 1.0)

	var tex: Texture2D = _icon_tex()
	var pos: Vector2 = Vector2(-8.0, roundf(-15.0 - _z + bob))
	draw_texture_rect(tex, Rect2(pos, Vector2(16.0, 16.0)), false, Color.WHITE)
