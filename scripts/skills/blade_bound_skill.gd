class_name BladeBoundSkill
extends SkillBase
## Overn (Savaşçı) Hollow Yeteneği (RMB / Q): KILIÇ BAĞI (Blade Bound)
## - 1. basış: Overn kargısını ileri fırlatır (StillWitness'ın arkasından geçip saplanabilir!).
##   Donmuş büyücü bedeninin ruh bağı (tether_range) sınırına sadık kalır.
## - 2. basış: Kırmızı bağ çizgisi boyunca saplı kargıya ANINDA ATILIR (i-frame + ağır kesik),
##   böylece StillWitness dönemeden arkasına geçip sırtından biçebilirsin!

enum Phase { READY, FLYING, EMBEDDED }

@export var throw_speed: float = 360.0
@export var max_throw_distance: float = 128.0
@export var embed_duration: float = 4.5
@export var throw_damage: int = 1
@export var zip_damage: int = 3
@export var zip_line_width: float = 16.0
@export var stamina_cost: float = 18.0

var phase: Phase = Phase.READY
var blade_pos: Vector2 = Vector2.ZERO
var blade_dir: Vector2 = Vector2.RIGHT

var _travelled: float = 0.0
var _embed_timer: float = 0.0
var _throw_hit_ids: Dictionary = {}
var _slash_trail_from: Vector2 = Vector2.ZERO
var _slash_trail_to: Vector2 = Vector2.ZERO
var _slash_trail_alpha: float = 0.0
var _overlay: _BladeOverlay = null


func _on_setup() -> void:
	cooldown = 0.65
	_ensure_overlay()
	if owner_player != null:
		owner_player.form_changed.connect(_on_form_changed)


func _on_form_changed(f: Player.Form) -> void:
	if f == Player.Form.WIZARD and phase != Phase.READY:
		_recall_blade()


func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	if owner_player == null:
		return
	var world: Node = owner_player.get_world_container()
	if world == null:
		return
	_overlay = _BladeOverlay.new()
	_overlay.skill = self
	_overlay.z_index = 22
	world.add_child.call_deferred(_overlay)


func can_activate() -> bool:
	if not super.can_activate():
		if phase == Phase.EMBEDDED and owner_player != null and not owner_player.is_dead and not owner_player.controls_locked:
			return true
		return false
	if phase == Phase.EMBEDDED:
		return true
	return phase == Phase.READY and owner_player.get_stamina() >= stamina_cost


func activate() -> bool:
	if not can_activate():
		return false
	if phase == Phase.EMBEDDED:
		_perform_zip()
		_cooldown_timer = cooldown
		state_changed.emit()
		return true
	if _execute():
		state_changed.emit()
		return true
	return false


func _execute() -> bool:
	_ensure_overlay()
	if not owner_player.spend_stamina(stamina_cost):
		return false
	phase = Phase.FLYING
	blade_dir = owner_player.get_aim_dir()
	owner_player.face_aim_dir(blade_dir)
	blade_pos = owner_player.global_position + Vector2(0, -8) + blade_dir * 8.0
	_travelled = 0.0
	_throw_hit_ids.clear()
	owner_player.play_attack_animation()
	owner_player.play_sword_attack_sfx(1.12, -3.0)
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.2)
		cam.kick(blade_dir, 95.0)
	return true


func _on_tick(delta: float) -> void:
	if _slash_trail_alpha > 0.0:
		_slash_trail_alpha = maxf(_slash_trail_alpha - delta * 3.2, 0.0)

	match phase:
		Phase.FLYING:
			_step_flying(delta)
		Phase.EMBEDDED:
			_embed_timer -= delta
			if _embed_timer <= 0.0 or owner_player == null or owner_player.is_dead:
				_recall_blade()

	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _step_flying(delta: float) -> void:
	if owner_player == null:
		_recall_blade()
		return
	var step: float = minf(throw_speed * delta, max_throw_distance - _travelled)
	var next_pos: Vector2 = blade_pos + blade_dir * step

	# Donmuş büyücünün ruh bağı menzilini aşmasın
	if owner_player.has_frozen_mage():
		var anchor: Vector2 = owner_player.get_frozen_mage_pos()
		var max_r: float = maxf(owner_player.tether_range - 8.0, 24.0)
		if next_pos.distance_to(anchor) > max_r:
			var clamped: Vector2 = anchor + (next_pos - anchor).normalized() * max_r
			_damage_enemies_along(blade_pos, clamped, throw_damage, "blade_bound_throw", true, false)
			blade_pos = clamped
			_enter_embedded()
			return

	var space: PhysicsDirectSpaceState2D = owner_player.get_world_2d().direct_space_state
	var wall_q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		blade_pos, next_pos, 1, [owner_player.get_rid()])
	var wall_hit: Dictionary = space.intersect_ray(wall_q)
	if not wall_hit.is_empty():
		var hit_point: Vector2 = wall_hit.get("position") as Vector2
		if _damage_enemies_along(blade_pos, hit_point, throw_damage, "blade_bound_throw", true, false) > 0:
			owner_player.play_sword_hit_sfx(1.08, -2.5)
		blade_pos = hit_point - blade_dir * 8.0
		owner_player.play_sword_blocked_sfx(-4.0, 0.92)
		_enter_embedded()
		return

	if _damage_enemies_along(blade_pos, next_pos, throw_damage, "blade_bound_throw", true, false) > 0:
		owner_player.play_sword_hit_sfx(1.08, -2.5)
	blade_pos = next_pos
	_travelled += step
	if _travelled >= max_throw_distance:
		_enter_embedded()


func _enter_embedded() -> void:
	phase = Phase.EMBEDDED
	_embed_timer = embed_duration
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.25)
	state_changed.emit()


func _perform_zip() -> void:
	var start_pos: Vector2 = owner_player.global_position
	var target_feet: Vector2 = blade_pos + Vector2(0, 6)
	_slash_trail_from = start_pos + Vector2(0, -8)
	_slash_trail_to = blade_pos
	_slash_trail_alpha = 1.0

	# Önce hedefin arkasına ışınlan (i-frame ile), ardından çizgi üzerindeki düşmanları
	# varış yönünden (arkadan!) biç -> StillWitness'ın kalkanını aşar!
	owner_player.grant_invulnerability(0.26)
	owner_player.perform_zip_to(target_feet)
	# Arkasına geçince yüzünü geriye çevirebilmesi için kargı yönünde saldırı oynat
	owner_player.play_attack_animation()
	owner_player.play_sword_attack_sfx(0.88, -2.5)

	var hit_count: int = _damage_enemies_along(start_pos + Vector2(0, -8), blade_pos, zip_damage, "blade_bound", false, true)
	if hit_count > 0:
		owner_player.play_sword_hit_sfx(0.92, -1.5)

	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.65 if hit_count > 0 else 0.35)
		cam.kick((blade_pos - start_pos).normalized(), 240.0 if hit_count > 0 else 140.0)
		if hit_count > 0:
			cam.hitstop(0.065)

	phase = Phase.READY
	state_changed.emit()


func _damage_enemies_along(from_p: Vector2, to_p: Vector2, dmg: int, source: String, dedupe_throw: bool, from_arrival_side: bool) -> int:
	var count: int = 0
	var seg: Vector2 = to_p - from_p
	var seg_len_sq: float = seg.length_squared()
	var dir: Vector2 = seg.normalized() if seg_len_sq > 0.001 else blade_dir
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var eid: int = enemy.get_instance_id()
		if dedupe_throw and _throw_hit_ids.has(eid):
			continue
		var anchor: Vector2 = enemy.get_tether_anchor_pos() if enemy.has_method("get_tether_anchor_pos") else enemy.global_position + Vector2(0, -8)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(anchor, from_p, to_p)
		if anchor.distance_to(closest) <= zip_line_width:
			if dedupe_throw:
				_throw_hit_ids[eid] = true
			# Atılma kesmesinde varış tarafından (StillWitness arkası) vurulur
			var hit_vec: Vector2 = (enemy.global_position - to_p).normalized() if from_arrival_side else dir
			if enemy.has_method("take_skill_damage"):
				if enemy.take_skill_damage(dmg, hit_vec * 180.0, source, owner_player):
					count += 1
			elif enemy.has_method("hit_by_melee"):
				enemy.hit_by_melee(owner_player)
				count += 1
	return count


func _recall_blade() -> void:
	phase = Phase.READY
	_embed_timer = 0.0
	_throw_hit_ids.clear()
	state_changed.emit()


func _on_reset() -> void:
	_slash_trail_alpha = 0.0
	_recall_blade()


func get_hud_label() -> String:
	if phase == Phase.EMBEDDED:
		return "[RMB/Q] Blade Bound: ZIP!"
	if phase == Phase.FLYING:
		return "[RMB/Q] Blade Bound..."
	return "[RMB/Q] Blade Bound (Throw)"


class _BladeOverlay extends Node2D:
	var skill: BladeBoundSkill

	func _draw() -> void:
		if skill == null:
			return
		if skill._slash_trail_alpha > 0.0:
			var a: float = skill._slash_trail_alpha
			draw_line(skill._slash_trail_from, skill._slash_trail_to, Color(1.0, 0.2, 0.18, a * 0.6), 7.0 * a)
			draw_line(skill._slash_trail_from, skill._slash_trail_to, Color(1.0, 0.85, 0.7, a), 2.0 * a)

		if skill.phase == BladeBoundSkill.Phase.READY or skill.owner_player == null:
			return

		var p_center: Vector2 = skill.owner_player.global_position + Vector2(0, -8)
		var b_pos: Vector2 = skill.blade_pos
		var t: float = Time.get_ticks_msec() * 0.012
		var pulse: float = 0.78 + 0.22 * sin(t)
		ChainDrawer.draw_chain(self, ChainDrawer.RECIPROCANT_CHAIN, p_center, b_pos, Color(1.0, 0.92, 0.92, 0.9 * pulse), 11.0, 6.0)

		var d: Vector2 = skill.blade_dir.normalized()
		var ortho: Vector2 = d.orthogonal()
		draw_line(b_pos - d * 7.0, b_pos + d * 8.0, Color(0.85, 0.82, 0.85), 2.0)
		var blade_pts: PackedVector2Array = PackedVector2Array([
			b_pos + d * 8.0,
			b_pos + d * 2.0 + ortho * 5.5,
			b_pos - d * 2.0 + ortho * 3.0,
			b_pos + d * 3.0
		])
		draw_colored_polygon(blade_pts, Color(1.0, 0.32, 0.22))
		draw_circle(b_pos + d * 4.0, 4.5 + sin(t) * 1.0, Color(1.0, 0.25, 0.2, 0.25))
