class_name SoulTetherSkill
extends SkillBase
## Yaşlı Büyücü Birincil Hollow Yeteneği (LMB): RUH BAĞI (Soul Tether)
## Lore uyumlu: Eski dünya ateş/buz/rüzgar mermisi atmaz — asadan hedefe anlık soluk bir ruh bağı uzatır.
## - Büyülü engele vurursa engeli çözer.
## - 1. düşmanı Hollow İşareti ile mühürler (Overn vurunca +1 hasar ve Karanlık azaltır).
## - 2. düşmanı bağlar -> birine vurulan hasar diğerine %100 yansır ve StillWitness'ın kalkanını DELİP GEÇER!

@export var cast_range: float = 175.0
@export var cursor_snap_radius: float = 36.0
@export var max_tether_distance: float = 360.0
@export var single_mark_duration: float = 5.0
@export var pair_duration: float = 7.0
@export var mark_bonus_damage: int = 1
@export var mark_darkness_drain: float = 16.0
@export var tether_kill_darkness_drain: float = 26.0

var anchor_a: Node2D = null
var anchor_b: Node2D = null
var shatter_enabled: bool = false
var _tether_timer: float = 0.0

var _overlay: _TetherOverlay = null
var _pulse_flash: float = 0.0
var _lash_from: Vector2 = Vector2.ZERO
var _lash_to: Vector2 = Vector2.ZERO
var _lash_age: float = 99.0
var _lash_extend_time: float = 0.08
var _lash_hold_time: float = 0.14
var _lash_fade_time: float = 0.42
var _break_from: Vector2 = Vector2.ZERO
var _break_to: Vector2 = Vector2.ZERO
var _break_alpha: float = 0.0
var _shatter_pos: Vector2 = Vector2.ZERO
var _shatter_alpha: float = 0.0
var _shatter_radius: float = 52.0


func _on_setup() -> void:
	cooldown = 0.35
	_ensure_overlay()


func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	if owner_player == null:
		return
	var world: Node = owner_player.get_world_container()
	if world == null:
		return
	_overlay = _TetherOverlay.new()
	_overlay.skill = self
	_overlay.z_index = 20
	world.add_child.call_deferred(_overlay)


func _on_tick(delta: float) -> void:
	_pulse_flash = maxf(_pulse_flash - delta * 2.8, 0.0)
	_lash_age += delta
	_break_alpha = maxf(_break_alpha - delta * 2.4, 0.0)
	_shatter_alpha = maxf(_shatter_alpha - delta * 3.4, 0.0)
	if anchor_a != null:
		_tether_timer -= delta
		if _tether_timer <= 0.0:
			_trigger_break_and_clear()
	_validate_anchors()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _execute() -> bool:
	_ensure_overlay()
	var aim: Vector2 = owner_player.get_aim_dir()
	var mouse_pos: Vector2 = owner_player.get_global_mouse_position()
	owner_player.face_aim_dir(aim)
	owner_player.play_cast_animation()
	var origin: Vector2 = owner_player.global_position + Vector2(0, -10) + aim * 6.0
	var cam: GameCamera = GameCamera.get_current(owner_player)

	# 1) Önce fare imlecinin yakınındaki / 360° nişan konisindeki düşmanı bul
	var enemy_target: Node2D = _find_enemy_by_cursor(origin, aim, mouse_pos)
	if enemy_target != null:
		_trigger_lash_visual(origin, _anchor_pos(enemy_target))
		_bind_target(enemy_target)
		if cam != null:
			cam.kick(-aim, 65.0)
		return true

	# 2) İmleç altındaki kırılabilir sandık/vazo (CRATE) varsa anında kır
	var crate_target: TestBlock = _find_crate_under_cursor(origin, mouse_pos)
	if crate_target != null:
		_trigger_lash_visual(origin, crate_target.global_position + Vector2(0, -8))
		crate_target.hit_by_spell(owner_player)
		if cam != null:
			cam.add_trauma(0.28)
			cam.kick(aim, 85.0)
			cam.hitstop(0.03)
		return true

	# 3) Büyülü engel (MAGIC_BARRIER) veya hat üzerindeki sandık/vazo varsa anında kır/çöz
	var barrier_hit: Dictionary = _raycast_world(origin, origin + aim * cast_range)
	if not barrier_hit.is_empty():
		var hit_point: Vector2 = barrier_hit.get("position") as Vector2
		var collider: Object = barrier_hit.get("collider")
		_trigger_lash_visual(origin, hit_point)
		if collider != null and collider.has_method("hit_by_spell"):
			collider.hit_by_spell(owner_player)
			if cam != null:
				var destroyed: bool = (collider as Node).is_queued_for_deletion()
				cam.add_trauma(0.35 if destroyed else 0.15)
				cam.kick(aim, 100.0 if destroyed else 50.0)
				if destroyed:
					cam.hitstop(0.04)
		return true

	# 4) Boşa atışta fare yönüne uzanıp yumuşakça sönen ruh ipliği
	_trigger_lash_visual(origin, origin + aim * (cast_range * 0.7))
	if cam != null:
		cam.kick(-aim, 35.0)
	return true


func _trigger_lash_visual(from_p: Vector2, to_p: Vector2) -> void:
	_lash_from = from_p
	_lash_to = to_p
	_lash_age = 0.0


func _find_enemy_by_cursor(origin: Vector2, dir: Vector2, mouse_pos: Vector2) -> Node2D:
	# Öncelik 1: İmlecin tam üstündeki / çok yakınındaki aynı odadaki HENÜZ BAĞLANMAMIŞ düşman
	var cursor_best: Node2D = null
	var cursor_dist: float = cursor_snap_radius
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		if enemy == anchor_a or enemy == anchor_b:
			continue
		if not is_in_same_room(owner_player.global_position, enemy.global_position):
			continue
		if anchor_a != null and is_instance_valid(anchor_a) and not is_in_same_room(anchor_a.global_position, enemy.global_position):
			continue
		var target_p: Vector2 = _anchor_pos(enemy)
		if origin.distance_to(target_p) > cast_range:
			continue
		var md: float = mouse_pos.distance_to(target_p)
		if md < cursor_dist:
			var wall_hit: Dictionary = _raycast_world(origin, target_p)
			if wall_hit.is_empty() or wall_hit.get("collider") == enemy:
				cursor_dist = md
				cursor_best = enemy
	if cursor_best != null:
		return cursor_best

	# Öncelik 2: 360° fare yönündeki konideki aynı odadaki HENÜZ BAĞLANMAMIŞ en iyi düşman
	var best: Node2D = null
	var best_score: float = INF
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		if enemy == anchor_a or enemy == anchor_b:
			continue
		if not is_in_same_room(owner_player.global_position, enemy.global_position):
			continue
		if anchor_a != null and is_instance_valid(anchor_a) and not is_in_same_room(anchor_a.global_position, enemy.global_position):
			continue
		var target_p: Vector2 = _anchor_pos(enemy)
		var to_e: Vector2 = target_p - origin
		var dist: float = to_e.length()
		if dist > cast_range or dist < 1.0:
			continue
		var dot: float = dir.dot(to_e / dist)
		if dot < 0.72:
			continue
		var wall_hit: Dictionary = _raycast_world(origin, target_p)
		if not wall_hit.is_empty() and wall_hit.get("collider") != enemy:
			continue
		var score: float = dist * (1.4 - dot * 0.4)
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _find_crate_under_cursor(origin: Vector2, mouse_pos: Vector2) -> TestBlock:
	var best: TestBlock = null
	var best_dist: float = 22.0
	for n: Node in get_tree().get_nodes_in_group("breakable_crates"):
		var crate: TestBlock = n as TestBlock
		if crate == null or not is_instance_valid(crate) or crate.is_queued_for_deletion():
			continue
		var target_p: Vector2 = crate.global_position + Vector2(0, -8)
		if origin.distance_to(target_p) > cast_range:
			continue
		var md: float = mouse_pos.distance_to(target_p)
		if md < best_dist:
			var wall_hit: Dictionary = _raycast_world(origin, target_p)
			if wall_hit.is_empty() or wall_hit.get("collider") == crate:
				best_dist = md
				best = crate
	return best


func _raycast_world(from_p: Vector2, to_p: Vector2) -> Dictionary:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from_p, to_p, 1, [owner_player.get_rid()])
	return owner_player.get_world_2d().direct_space_state.intersect_ray(q)


func _bind_target(target: Node2D) -> void:
	_validate_anchors()
	if anchor_a == null:
		_bind_anchor_a(target)
	elif anchor_a == target:
		_pulse_flash = 0.9
	elif anchor_b == null:
		_bind_anchor_b(target)
	else:
		_disconnect_enemy(anchor_a)
		anchor_a = anchor_b
		anchor_b = null
		_bind_anchor_b(target)
	_pulse_flash = 1.0
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.32 if anchor_b != null else 0.18)
	state_changed.emit()


func _bind_anchor_a(target: Node2D) -> void:
	anchor_a = target
	_tether_timer = single_mark_duration
	_connect_enemy(target)


func _bind_anchor_b(target: Node2D) -> void:
	anchor_b = target
	_tether_timer = pair_duration
	_connect_enemy(target)


func _connect_enemy(target: Node2D) -> void:
	if target.has_signal("damaged") and not target.damaged.is_connected(_on_linked_enemy_damaged):
		target.damaged.connect(_on_linked_enemy_damaged)
	if target.has_signal("died") and not target.died.is_connected(_on_linked_enemy_died):
		target.died.connect(_on_linked_enemy_died)


func _disconnect_enemy(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.has_signal("damaged") and target.damaged.is_connected(_on_linked_enemy_damaged):
		target.damaged.disconnect(_on_linked_enemy_damaged)
	if target.has_signal("died") and target.died.is_connected(_on_linked_enemy_died):
		target.died.disconnect(_on_linked_enemy_died)


func _on_linked_enemy_damaged(enemy: Node2D, amount: int, source: String) -> void:
	if source == "tether_mirror":
		return
	var is_overn_hit: bool = source == "melee" or source == "blade_bound" or source == "blade_bound_throw" or source == "reaper_whirl"
	var other: Node2D = _get_partner(enemy)

	if other != null and is_instance_valid(other) and _is_target_alive(other):
		# Ortak ruh hasarı StillWitness kalkanını doğrudan delip geçer!
		var mirror_dmg: int = amount + (mark_bonus_damage if is_overn_hit else 0)
		if other.has_method("take_mirrored_damage"):
			other.take_mirrored_damage(mirror_dmg, enemy.global_position)
		_pulse_flash = 1.0
		var cam: GameCamera = GameCamera.get_current(owner_player)
		if cam != null:
			cam.add_trauma(0.55)
			cam.hitstop(0.06)
	elif is_overn_hit and enemy == anchor_a:
		if enemy.has_method("take_mirrored_damage"):
			enemy.take_mirrored_damage(mark_bonus_damage, owner_player.global_position)
		owner_player.drain_darkness(mark_darkness_drain)
		_pulse_flash = 1.0
		_clear_all_anchors()


func _on_linked_enemy_died(enemy: Node2D) -> void:
	var was_linked_pair: bool = anchor_a != null and anchor_b != null
	if was_linked_pair and owner_player != null:
		owner_player.drain_darkness(tether_kill_darkness_drain)
	if shatter_enabled and enemy != null and is_instance_valid(enemy):
		_trigger_tether_shatter(enemy)
	if enemy == anchor_a:
		_disconnect_enemy(anchor_a)
		anchor_a = anchor_b
		anchor_b = null
		if anchor_a != null:
			_tether_timer = minf(_tether_timer, single_mark_duration)
	elif enemy == anchor_b:
		_disconnect_enemy(anchor_b)
		anchor_b = null
		if anchor_a != null:
			_tether_timer = minf(_tether_timer, single_mark_duration)
	state_changed.emit()


## Grimoire pasifi (Bağ Patlaması): bağlı düşman ölünce çevresine soluk şok patlatır
func _trigger_tether_shatter(dead_enemy: Node2D) -> void:
	_shatter_pos = _anchor_pos(dead_enemy)
	_shatter_alpha = 1.0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var other: Node2D = n as Node2D
		if other == null or other == dead_enemy or not is_instance_valid(other) or not _is_target_alive(other):
			continue
		if _anchor_pos(other).distance_to(_shatter_pos) <= _shatter_radius:
			if other.has_method("take_mirrored_damage"):
				other.take_mirrored_damage(2, _shatter_pos)
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.45)


func _get_partner(enemy: Node2D) -> Node2D:
	if enemy == anchor_a:
		return anchor_b
	if enemy == anchor_b:
		return anchor_a
	return null


## İki dünya noktasının aynı zindan odası hücresinde olup olmadığını kontrol eder.
func is_in_same_room(a: Vector2, b: Vector2) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	var d: Dungeon = tree.get_first_node_in_group("dungeon") as Dungeon
	if d == null:
		return true
	return d.world_to_cell(a) == d.world_to_cell(b)


func _trigger_break_and_clear() -> void:
	if anchor_a != null and anchor_b != null and is_instance_valid(anchor_a) and is_instance_valid(anchor_b):
		_break_from = _anchor_pos(anchor_a)
		_break_to = _anchor_pos(anchor_b)
		_break_alpha = 1.0
	_clear_all_anchors()


func _validate_anchors() -> void:
	var changed: bool = false
	if anchor_a != null and (not is_instance_valid(anchor_a) or not _is_target_alive(anchor_a)):
		_disconnect_enemy(anchor_a)
		anchor_a = anchor_b
		anchor_b = null
		changed = true
	if anchor_b != null and (not is_instance_valid(anchor_b) or not _is_target_alive(anchor_b)):
		_disconnect_enemy(anchor_b)
		anchor_b = null
		changed = true
	if anchor_a != null and owner_player != null:
		if not is_in_same_room(owner_player.global_position, anchor_a.global_position):
			_trigger_break_and_clear()
			return
	if anchor_a != null and anchor_b != null:
		if not is_in_same_room(anchor_a.global_position, anchor_b.global_position) or anchor_a.global_position.distance_to(anchor_b.global_position) > max_tether_distance:
			_trigger_break_and_clear()
			return
	if changed:
		state_changed.emit()


func _is_target_alive(target: Node2D) -> bool:
	if target.has_method("is_alive"):
		return target.is_alive()
	return not target.is_queued_for_deletion()


func _clear_all_anchors() -> void:
	_disconnect_enemy(anchor_a)
	_disconnect_enemy(anchor_b)
	anchor_a = null
	anchor_b = null
	_tether_timer = 0.0
	state_changed.emit()


func _on_reset() -> void:
	_lash_age = 99.0
	_break_alpha = 0.0
	_clear_all_anchors()


func get_hud_label() -> String:
	_validate_anchors()
	if anchor_a != null and anchor_b != null:
		return "[LMB] Ruh Bağı: BAĞLI (Overn ile parçala!)"
	if anchor_a != null:
		return "[LMB] Ruh Bağı: 1/2 Mühürlü"
	return "[LMB] Ruh Bağı"


func _anchor_pos(target: Node2D) -> Vector2:
	if target.has_method("get_tether_anchor_pos"):
		return target.get_tether_anchor_pos()
	return target.global_position + Vector2(0, -10)


class _TetherOverlay extends Node2D:
	var skill: SoulTetherSkill

	func _draw() -> void:
		if skill == null:
			return
		var t: float = Time.get_ticks_msec() * 0.006
		var flash: float = skill._pulse_flash

		# Bağ Patlaması (Tether Shatter) halka efekti
		if skill._shatter_alpha > 0.0:
			var sa: float = skill._shatter_alpha
			var sr: float = skill._shatter_radius * (1.0 - sa * 0.55)
			draw_circle(skill._shatter_pos, sr, Color(0.45, 0.95, 0.92, 0.18 * sa))
			draw_arc(skill._shatter_pos, sr, 0.0, TAU, 28, Color(0.8, 1.0, 0.98, 0.85 * sa), 3.0 * sa)

		# Asadan uzanıp yumuşakça çözülen ruh ipliği (ani kesilme yok!)
		var total_lash: float = skill._lash_extend_time + skill._lash_hold_time + skill._lash_fade_time
		if skill._lash_age < total_lash:
			var ext_k: float = clampf(skill._lash_age / maxf(skill._lash_extend_time, 0.01), 0.0, 1.0)
			var fade_k: float = 1.0
			if skill._lash_age > skill._lash_extend_time + skill._lash_hold_time:
				var f_t: float = (skill._lash_age - skill._lash_extend_time - skill._lash_hold_time) / maxf(skill._lash_fade_time, 0.01)
				fade_k = clampf(1.0 - f_t, 0.0, 1.0)
				fade_k = fade_k * fade_k
			var cur_to: Vector2 = skill._lash_from.lerp(skill._lash_to, ext_k)
			var n_l: Vector2 = (skill._lash_to - skill._lash_from).orthogonal().normalized()
			var prev_p: Vector2 = skill._lash_from
			const SEGS: int = 8
			for s: int in range(1, SEGS + 1):
				var frac: float = float(s) / float(SEGS)
				var base_p: Vector2 = skill._lash_from.lerp(cur_to, frac)
				var env: float = sin(frac * PI)
				var wobble: float = sin(t * 14.0 + frac * 7.0) * 3.8 * env * fade_k
				var next_p: Vector2 = base_p + n_l * wobble
				draw_line(prev_p, next_p, Color(0.42, 0.94, 0.9, fade_k * 0.55), 3.4 * fade_k)
				draw_line(prev_p, next_p, Color(0.95, 1.0, 1.0, fade_k * 0.92), 1.3 * fade_k)
				prev_p = next_p
			draw_circle(cur_to, 3.5 * fade_k, Color(0.75, 1.0, 0.98, fade_k * 0.8))

		# Menzil aşımıyla kopan bağın yumuşak çözülme izi
		if skill._break_alpha > 0.0:
			var ba: float = skill._break_alpha * skill._break_alpha
			draw_line(skill._break_from, skill._break_to, Color(0.45, 0.9, 0.9, ba * 0.5), 2.0 * ba)

		# Süre dolmaya yakınken bağ ve mühürler uyarmak için titreşir
		var max_dur: float = skill.pair_duration if (skill.anchor_a != null and skill.anchor_b != null) else skill.single_mark_duration
		var time_ratio: float = clampf(skill._tether_timer / maxf(max_dur, 0.01), 0.0, 1.0)
		var expire_flicker: float = 1.0
		if skill._tether_timer > 0.0 and skill._tether_timer < 1.6:
			expire_flicker = 0.45 + 0.55 * absf(sin(t * 9.0))

		if skill.anchor_a != null and is_instance_valid(skill.anchor_a):
			_draw_mark(skill._anchor_pos(skill.anchor_a), t, flash, time_ratio, expire_flicker)
		if skill.anchor_b != null and is_instance_valid(skill.anchor_b):
			_draw_mark(skill._anchor_pos(skill.anchor_b), t + 1.5, flash, time_ratio, expire_flicker)
		if skill.anchor_a != null and skill.anchor_b != null and is_instance_valid(skill.anchor_a) and is_instance_valid(skill.anchor_b):
			var pa: Vector2 = skill._anchor_pos(skill.anchor_a)
			var pb: Vector2 = skill._anchor_pos(skill.anchor_b)
			var mid: Vector2 = (pa + pb) * 0.5
			var normal: Vector2 = (pb - pa).orthogonal().normalized()
			var wave: Vector2 = normal * sin(t * 2.4) * (4.0 + flash * 3.0)
			var outer_col: Color = Color(0.45, 0.95, 0.9, (0.45 + flash * 0.45) * expire_flicker)
			var inner_col: Color = Color(0.92, 1.0, 1.0, (0.85 + flash * 0.15) * expire_flicker)
			draw_line(pa, mid + wave, outer_col, (3.0 + flash * 2.0) * (0.65 + 0.35 * time_ratio))
			draw_line(mid + wave, pb, outer_col, (3.0 + flash * 2.0) * (0.65 + 0.35 * time_ratio))
			draw_line(pa, mid + wave, inner_col, 1.2 * expire_flicker)
			draw_line(mid + wave, pb, inner_col, 1.2 * expire_flicker)

	func _draw_mark(pos: Vector2, t: float, flash: float, time_ratio: float, flicker: float) -> void:
		var r: float = 9.0 + sin(t * 2.0) * 1.2 + flash * 2.5
		var col: Color = Color(0.55, 0.95, 0.9, (0.7 + flash * 0.3) * flicker)
		# Kalan bağ süresini gösteren dolgu yayı
		draw_arc(pos + Vector2(0, 8), r, -PI * 0.5, -PI * 0.5 + TAU * time_ratio, 18, col, 1.4)
		draw_circle(pos, 2.5 + flash, Color(0.9, 1.0, 0.98, 0.85 * flicker))
