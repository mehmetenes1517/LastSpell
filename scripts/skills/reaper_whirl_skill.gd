class_name ReaperWhirlSkill
extends SkillBase
## Overn (Savaşçı) Alan Etkili Kombo Bitirici (F): KARGI GİRDABI (Reaper Whirl)
## Büyücü düşmanları Ruh Bağı / Ruh Kabuğu ile topladıktan sonra Overn'e geçip F'ye basınca
## 360° geniş kızıl bir kargı fırtınası savurur — bağlı düşmanlarda zincirleme katliam yaratır!

@export var radius: float = 46.0
@export var damage: int = 3
@export var stamina_cost: float = 24.0

var _spin_alpha: float = 0.0
var _spin_center: Vector2 = Vector2.ZERO
var _spin_angle: float = 0.0
var _overlay: _WhirlOverlay = null


func _on_setup() -> void:
	cooldown = 1.15
	_ensure_overlay()


func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	if owner_player == null:
		return
	var world: Node = owner_player.get_world_container()
	if world == null:
		return
	_overlay = _WhirlOverlay.new()
	_overlay.skill = self
	_overlay.z_index = 23
	world.add_child.call_deferred(_overlay)


func can_activate() -> bool:
	if not super.can_activate():
		return false
	return owner_player.get_stamina() >= stamina_cost


func _execute() -> bool:
	_ensure_overlay()
	if not owner_player.spend_stamina(stamina_cost):
		return false

	_spin_center = owner_player.global_position + Vector2(0, -8)
	_spin_alpha = 1.0
	_spin_angle = randf() * TAU
	owner_player.play_attack_animation()
	owner_player.play_sword_attack_sfx(0.82, -2.0)
	owner_player.grant_invulnerability(0.18)
	PvfxBurst.spawn_spin_slash(owner_player.get_world_container(), _spin_center, 0.88)

	var hit_count: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var anchor: Vector2 = enemy.get_tether_anchor_pos() if enemy.has_method("get_tether_anchor_pos") else enemy.global_position + Vector2(0, -8)
		var off: Vector2 = anchor - _spin_center
		if off.length() <= radius:
			var dir: Vector2 = off.normalized() if off.length() > 0.1 else owner_player.facing
			if enemy.has_method("take_skill_damage"):
				if enemy.take_skill_damage(damage, dir * 210.0, "reaper_whirl", owner_player):
					hit_count += 1
			elif enemy.has_method("hit_by_melee"):
				enemy.hit_by_melee(owner_player)
				hit_count += 1

	if hit_count > 0:
		owner_player.play_sword_hit_sfx(0.9, -1.5)
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.75 if hit_count > 0 else 0.3)
		if hit_count > 0:
			cam.hitstop(0.075)
	return true


func _on_tick(delta: float) -> void:
	if _spin_alpha > 0.0:
		_spin_alpha = maxf(_spin_alpha - delta * 3.6, 0.0)
		_spin_angle += delta * 20.0
		if _overlay != null and is_instance_valid(_overlay):
			_overlay.queue_redraw()


func _on_reset() -> void:
	_spin_alpha = 0.0


func get_hud_label() -> String:
	if _cooldown_timer > 0.0:
		return "[F] Whirl (%.1fs)" % _cooldown_timer
	return "[F] Reaper Whirl"


class _WhirlOverlay extends Node2D:
	var skill: ReaperWhirlSkill

	func _draw() -> void:
		if skill == null or skill._spin_alpha <= 0.0:
			return
		var a: float = skill._spin_alpha
		var r: float = skill.radius * (1.15 - 0.15 * a)
		var c: Vector2 = skill._spin_center
		draw_circle(c, r, Color(0.95, 0.14, 0.2, 0.16 * a))
		draw_arc(c, r, skill._spin_angle, skill._spin_angle + TAU * 0.82, 32, Color(1.0, 0.28, 0.22, 0.85 * a), 5.0 * a)
		draw_arc(c, r * 0.72, skill._spin_angle + PI, skill._spin_angle + PI + TAU * 0.7, 24, Color(1.0, 0.82, 0.65, 0.9 * a), 2.2 * a)
