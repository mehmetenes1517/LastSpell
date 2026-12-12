class_name SkillBase
extends Node
## Aktif Hollow yetenekleri için soyut taban sınıf (OOP).

signal state_changed()

@export var cooldown: float = 0.5

var owner_player: Player
var _cooldown_timer: float = 0.0


func setup(p_player: Player) -> void:
	owner_player = p_player
	_on_setup()


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	_on_tick(delta)


func can_activate() -> bool:
	return owner_player != null and not owner_player.is_dead and not owner_player.controls_locked and _cooldown_timer <= 0.0


func activate() -> bool:
	if not can_activate():
		return false
	if _execute():
		_cooldown_timer = cooldown
		state_changed.emit()
		return true
	return false


func reset() -> void:
	_cooldown_timer = 0.0
	_on_reset()
	state_changed.emit()


func get_hud_label() -> String:
	return ""


func _on_setup() -> void:
	pass


func _on_tick(_delta: float) -> void:
	pass


func _execute() -> bool:
	return false


func _on_reset() -> void:
	pass
