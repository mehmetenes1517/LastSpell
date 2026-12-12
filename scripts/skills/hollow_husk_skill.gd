class_name HollowHuskSkill
extends SkillBase
## Yaşlı Büyücü İkincil Hollow Yeteneği (RMB / Q): RUH KABUĞU (Hollow Husk)
## Büyücü olduğu yerde titreyen, soluk bir ruh kabuğu bırakır (stamina harcar).
## Yakındaki Hollow'ları (StillWitness kalkanı dahil!) kendine çeker — SmilingCajoler hariç!

@export var husk_duration: float = 4.5
@export var husk_taunt_radius: float = 145.0
@export var stamina_cost: float = 14.0

var active_husk: HollowHusk = null


func _on_setup() -> void:
	cooldown = 3.5


func can_activate() -> bool:
	if not super.can_activate():
		return false
	return owner_player.get_stamina() >= stamina_cost


func _execute() -> bool:
	var world: Node = owner_player.get_world_container()
	if world == null:
		return false
	if not owner_player.spend_stamina(stamina_cost):
		return false
	_clear_husk()
	owner_player.play_cast_animation()

	var husk: HollowHusk = HollowHusk.new()
	husk.duration = husk_duration
	husk.taunt_radius = husk_taunt_radius
	husk.global_position = owner_player.global_position
	husk.expired.connect(_on_husk_expired)
	world.add_child(husk)
	active_husk = husk

	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.16)
	return true


func _on_husk_expired(husk: HollowHusk) -> void:
	if active_husk == husk:
		active_husk = null
		state_changed.emit()


func _clear_husk() -> void:
	if active_husk != null and is_instance_valid(active_husk):
		active_husk.queue_free()
	active_husk = null


func _on_reset() -> void:
	_clear_husk()


func get_hud_label() -> String:
	if active_husk != null and is_instance_valid(active_husk):
		return "[RMB/Q] Hollow Husk: ACTIVE"
	if _cooldown_timer > 0.0:
		return "[RMB/Q] Hollow Husk (%.1fs)" % _cooldown_timer
	return "[RMB/Q] Hollow Husk"


class HollowHusk extends Node2D:
	signal expired(husk: HollowHusk)

	var duration: float = 4.5
	var taunt_radius: float = 145.0
	var _timer: float = 0.0

	func _ready() -> void:
		add_to_group("hollow_bait")
		_timer = duration

	func _process(delta: float) -> void:
		_timer -= delta
		if _timer <= 0.0:
			_shatter()
			return
		queue_redraw()

	func _shatter() -> void:
		remove_from_group("hollow_bait")
		expired.emit(self)
		queue_free()

	func _draw() -> void:
		var t: float = Time.get_ticks_msec() * 0.015
		var shake_x: float = sin(t * 3.1) * 1.1
		var pulse: float = 0.65 + 0.35 * sin(t)
		var ratio: float = clampf(_timer / maxf(duration, 0.01), 0.0, 1.0)
		draw_arc(Vector2(0, -4), 12.0 + sin(t) * 2.0, 0.0, TAU, 18, Color(0.55, 0.9, 0.85, 0.35 * pulse), 1.0)
		draw_rect(Rect2(-6, -2, 12, 4), Color(0, 0, 0, 0.25))
		var col: Color = Color(0.62, 0.88, 0.86, 0.68 * ratio + 0.22)
		var robe: PackedVector2Array = PackedVector2Array([
			Vector2(-6 + shake_x, -2),
			Vector2(6 + shake_x, -2),
			Vector2(4 + shake_x, -16),
			Vector2(-4 + shake_x, -16)
		])
		draw_colored_polygon(robe, col)
		var hat: PackedVector2Array = PackedVector2Array([
			Vector2(-7 + shake_x, -16),
			Vector2(7 + shake_x, -16),
			Vector2(1 + shake_x, -26)
		])
		draw_colored_polygon(hat, col.darkened(0.15))
		draw_rect(Rect2(-2.5 + shake_x, -14, 1.5, 1.5), Color(0.08, 0.1, 0.14))
		draw_rect(Rect2(1.0 + shake_x, -14, 1.5, 1.5), Color(0.08, 0.1, 0.14))
