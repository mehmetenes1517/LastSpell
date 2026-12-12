class_name SearingBond
extends Node2D
## Bond Tree root node: while Overn is out, the soul-bond strand between the frozen Wizard
## body and Overn burns every Hollow that touches or crosses it.
## Damage ticks per enemy (tick_interval) with crimson-cyan sparks; the strand gets a hot
## glow drawn on top of the FrozenMage's chain so the player can read the burning line.

@export var damage: int = 1
@export var overdrive_damage: int = 2
@export var tick_interval: float = 0.35
@export var burn_width: float = 7.0

var owner_player: Player
var enabled: bool = false

var _cooldowns: Dictionary = {}   ## enemy instance_id -> remaining seconds
var _t: float = 0.0
var _flare: float = 0.0
var _a: Vector2 = Vector2.ZERO
var _b: Vector2 = Vector2.ZERO
var _active: bool = false


func setup(p: Player) -> void:
	owner_player = p
	top_level = true
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta * 3.0, 0.0)
	var expired: Array[int] = []
	for id: int in _cooldowns:
		_cooldowns[id] = float(_cooldowns[id]) - delta
		if float(_cooldowns[id]) <= 0.0:
			expired.append(id)
	for id: int in expired:
		_cooldowns.erase(id)

	var was_active: bool = _active
	_active = enabled and owner_player != null and is_instance_valid(owner_player) \
		and not owner_player.is_dead and owner_player.has_frozen_mage()
	if not _active:
		if was_active:
			queue_redraw()
		return
	_a = owner_player.get_frozen_mage_pos() + Vector2(0, -10)
	_b = owner_player.global_position + Vector2(0, -10)
	_burn_enemies()
	queue_redraw()


func _burn_enemies() -> void:
	var dmg: int = overdrive_damage if owner_player.is_overdrive() else damage
	var world: Node = owner_player.get_parent()
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		var id: int = e.get_instance_id()
		if _cooldowns.has(id):
			continue
		var hit_pos: Vector2 = e.global_position + Vector2(0, -8)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(hit_pos, _a, _b)
		if closest.distance_to(hit_pos) > burn_width + 5.0:
			continue
		if not e.has_method("take_skill_damage"):
			continue
		_cooldowns[id] = tick_interval
		var away: Vector2 = (hit_pos - closest).normalized()
		e.take_skill_damage(dmg, away * 60.0, "searing_bond", owner_player)
		_flare = 1.0
		if world != null:
			HitSparks.spawn(world, closest, Color(1.0, 0.36, 0.3), 3)
			HitSparks.spawn(world, closest, Color(0.55, 0.96, 1.0), 2)


func _draw() -> void:
	if not _active:
		return
	var flick: float = 0.75 + 0.25 * sin(_t * 23.0) + _flare * 0.4
	# Outer crimson heat, inner cyan soul core
	draw_line(_a, _b, Color(1.0, 0.25, 0.2, 0.28 * flick), 5.0)
	draw_line(_a, _b, Color(1.0, 0.55, 0.35, 0.45 * flick), 2.0)
	draw_line(_a, _b, Color(0.7, 1.0, 1.0, 0.55 * flick), 1.0)
	# Embers crawling along the strand
	var len: float = _a.distance_to(_b)
	if len < 2.0:
		return
	var dir: Vector2 = (_b - _a) / len
	var normal: Vector2 = Vector2(-dir.y, dir.x)
	for i: int in 6:
		var ph: float = fmod(_t * 0.9 + float(i) / 6.0, 1.0)
		var p: Vector2 = _a.lerp(_b, ph) + normal * sin(_t * 9.0 + float(i) * 2.3) * 2.0
		var col: Color = Color(1.0, 0.5, 0.3, 0.8) if i % 2 == 0 else Color(0.7, 1.0, 1.0, 0.8)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
