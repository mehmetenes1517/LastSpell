class_name HollowDrop
extends Node2D
## Zindan 1 ganimet düşüşleri:
## - HOLLOW_SHARD: Hollow'lardan düşen soluk camgöbeği parça (tüccarda harcanır)
## - HOLLOW_SOUL:  Hollow'lardan düşen solgun ruh kıvılcımı
## - BOSS_CORE:    Boss'tan düşen çekirdek (örn. "unsevered_core") — tüccarda HARCANMAZ, kalıcı kalır!

enum Kind { HOLLOW_SHARD, HOLLOW_SOUL, BOSS_CORE }

const ASSET_PATHS: Dictionary = {
	Kind.HOLLOW_SHARD: [
		"res://Assets/Pickups/hollow_shard_sheet_64x16.png",
		"res://Assets/HUD/drop_hollow_shard.png",
	],
	Kind.HOLLOW_SOUL: [
		"res://Assets/Pickups/hollow_soul_sheet_64x16.png",
		"res://Assets/HUD/drop_hollow_soul.png",
	],
	Kind.BOSS_CORE: [
		"res://Assets/Pickups/unsevered_core_sheet_96x24.png",
		"res://Assets/HUD/drop_unsevered_core.png",
	],
}

const CORE_ASSET_PATHS: Dictionary = {
	"ardor_core": [
		"res://Assets/Pickups/ardor_core_sheet_96x24.png",
		"res://Assets/Drops/drop_ardor_core.png",
	],
}

static var _tex_cache: Dictionary = {}

@export var kind: Kind = Kind.HOLLOW_SHARD
@export var amount: int = 1
@export var boss_core_id: String = "unsevered_core"
@export var boss_core_name: String = "Unsevered Core"
@export var magnet_radius: float = 52.0
@export var magnet_delay: float = 0.42
## When true, the drop still bounces and hovers visually but cannot be magnetized or picked up yet.
@export var pickup_locked: bool = false

var _vel: Vector2 = Vector2.ZERO
var _z: float = 0.0
var _vz: float = 0.0
var _age: float = 0.0
var _t: float = 0.0
var _grounded: bool = false
var _player: Player
var _collected: bool = false
var _tex: Texture2D


static func burst(
	parent: Node,
	origin: Vector2,
	p_kind: Kind,
	count: int = 1,
	each_amount: int = 1,
	core_id: String = "unsevered_core",
	core_name: String = "Unsevered Core"
) -> void:
	if parent == null:
		return
	for i: int in count:
		var drop: HollowDrop = HollowDrop.new()
		drop.kind = p_kind
		drop.amount = each_amount
		drop.boss_core_id = core_id
		drop.boss_core_name = core_name
		if p_kind == Kind.BOSS_CORE:
			drop.magnet_radius = 74.0
			drop.magnet_delay = 0.65
		drop.position = origin
		parent.add_child(drop)
		var a: float = randf() * TAU
		var spd: float = randf_range(16.0, 32.0) if p_kind == Kind.BOSS_CORE else randf_range(26.0, 56.0)
		drop._vel = Vector2(cos(a), sin(a) * 0.65) * spd
		drop._vz = randf_range(105.0, 145.0) if p_kind == Kind.BOSS_CORE else randf_range(85.0, 130.0)
		drop._z = 8.0


static func _load_optional_texture(p_kind: Kind, core_id: String = "") -> Texture2D:
	var cache_key: Variant = ("core:" + core_id) if (p_kind == Kind.BOSS_CORE and CORE_ASSET_PATHS.has(core_id)) else p_kind
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key] as Texture2D
	var paths: Array = CORE_ASSET_PATHS[core_id] if (p_kind == Kind.BOSS_CORE and CORE_ASSET_PATHS.has(core_id)) else ASSET_PATHS.get(p_kind, [])
	for p: String in paths:
		if ResourceLoader.exists(p):
			var tex: Texture2D = load(p) as Texture2D
			if tex != null:
				_tex_cache[cache_key] = tex
				return tex
	_tex_cache[cache_key] = null
	return null


func _ready() -> void:
	add_to_group("hollow_drop")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = randf() * TAU
	_tex = _load_optional_texture(kind, boss_core_id)
	_player = get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	_age += delta
	_t += delta * 6.0
	if not _grounded:
		position += _vel * delta
		_vz -= 450.0 * delta
		_z += _vz * delta
		if _z <= 0.0:
			_z = 0.0
			if absf(_vz) > 38.0:
				_vz = -_vz * 0.44
				_vel *= 0.55
			else:
				_grounded = true
				_vel = Vector2.ZERO
	elif not pickup_locked and _age > magnet_delay:
		_try_magnet(delta)

	if not _collected and not pickup_locked and _age > magnet_delay:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Player
		if _player != null and is_instance_valid(_player) and not _player.is_dead:
			var pickup_r: float = 12.0 if kind == Kind.BOSS_CORE else 10.0
			if global_position.distance_to(_player.global_position + Vector2(0, -6)) < pickup_r:
				_collect()
	queue_redraw()


func _try_magnet(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var target: Vector2 = _player.global_position + Vector2(0, -6)
	var d: float = global_position.distance_to(target)
	if d < magnet_radius:
		var spd: float = lerpf(65.0, 250.0, 1.0 - d / magnet_radius)
		global_position = global_position.move_toward(target, spd * delta)
		_z = lerpf(_z, 4.0, 0.2)


func _collect() -> void:
	_collected = true
	if _player != null:
		match kind:
			Kind.HOLLOW_SHARD:
				_player.add_hollow_shards(amount)
			Kind.HOLLOW_SOUL:
				_player.add_hollow_souls(amount)
			Kind.BOSS_CORE:
				_player.add_boss_core(boss_core_id, boss_core_name)
				if get_parent() != null:
					DamageNumber.spawn(get_parent(), global_position, boss_core_name.to_upper(), Color(0.55, 0.98, 1.0), 9)
				var cam: GameCamera = GameCamera.get_current(self)
				if cam != null:
					cam.add_trauma(0.28)
	queue_free()


func _draw() -> void:
	var hover: float = sin(_t) * 1.4 if _grounded else 0.0
	var c: Vector2 = Vector2(0, -6.0 - _z + hover)

	# Özel animasyonlu PNG şeritleri (kendi piksel gölgeleri dahildir)
	if _tex != null:
		if kind == Kind.BOSS_CORE:
			var pulse: float = 0.85 + 0.15 * sin(_t * 1.4)
			var gr: float = 20.0 * pulse
			draw_texture_rect(HouseProp.get_soft_glow_texture(),
				Rect2(c - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), false, Color(0.45, 0.92, 1.0, 0.35 * pulse))
		var tw: float = float(_tex.get_width())
		var th: float = float(_tex.get_height())
		if tw >= th * 3.5:
			var frames: int = maxi(1, int(round(tw / th)))
			var idx: int = int(floor(_age * 6.0)) % frames
			var src: Rect2 = Rect2(float(idx) * th, 0.0, th, th)
			draw_texture_rect_region(_tex, Rect2(c - Vector2(th * 0.5, th * 0.5), Vector2(th, th)), src)
		else:
			draw_texture_rect(_tex, Rect2(c - Vector2(tw * 0.5, th * 0.5), Vector2(tw, th)), false)
		return

	var shadow_w: float = 10.0 if kind == Kind.BOSS_CORE else 6.0
	draw_rect(Rect2(-shadow_w * 0.5, -1.0, shadow_w, 2.0), Color(0, 0, 0, 0.3))

	# Net piksel-art yedek çizimler
	match kind:
		Kind.HOLLOW_SHARD:
			# Soluk camgöbeği kristal parçası
			draw_circle(c, 5.5, Color(0.32, 0.88, 0.96, 0.2))
			var pts: PackedVector2Array = PackedVector2Array([
				c + Vector2(0, -4.5), c + Vector2(3.0, -0.5), c + Vector2(0.5, 4.0), c + Vector2(-3.0, 0.5)
			])
			draw_colored_polygon(pts, Color(0.48, 0.94, 0.98))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.14, 0.34, 0.44), 1.0)
			draw_rect(Rect2(c + Vector2(-1, -2), Vector2(1.5, 2)), Color(0.92, 1.0, 1.0))
		Kind.HOLLOW_SOUL:
			# Ağlayan solgun beyaz ruh kıvılcımı
			draw_circle(c, 6.0, Color(0.86, 0.94, 1.0, 0.18))
			draw_circle(c, 3.3, Color(0.92, 0.96, 1.0, 0.92))
			draw_circle(c + Vector2(sin(_t * 1.4) * 1.2, 3.2), 1.6, Color(0.8, 0.88, 0.96, 0.55))
			draw_rect(Rect2(c + Vector2(-1.6, -0.8), Vector2(1, 1.4)), Color(0.08, 0.08, 0.14))
			draw_rect(Rect2(c + Vector2(0.8, -0.8), Vector2(1, 1.4)), Color(0.08, 0.08, 0.14))
		Kind.BOSS_CORE:
			# Çatlak taş & parlayan camgöbeği Boss Çekirdeği (kalıcı)
			var pulse: float = 0.85 + 0.15 * sin(_t * 1.5)
			draw_circle(c, 12.0 * pulse, Color(0.28, 0.88, 0.98, 0.22 * pulse))
			draw_arc(c, 8.5 * pulse, _age * 1.8, _age * 1.8 + PI * 1.3, 18, Color(0.55, 0.96, 1.0, 0.75), 1.2)
			var hex: PackedVector2Array = PackedVector2Array([
				c + Vector2(0, -6), c + Vector2(5, -2.5), c + Vector2(5, 2.5),
				c + Vector2(0, 6), c + Vector2(-5, 2.5), c + Vector2(-5, -2.5)
			])
			draw_colored_polygon(hex, Color(0.2, 0.24, 0.32))
			draw_polyline(hex + PackedVector2Array([hex[0]]), Color(0.55, 0.95, 1.0), 1.2)
			draw_circle(c, 2.8 * pulse, Color(0.75, 1.0, 1.0))
