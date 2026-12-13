class_name HitSparks
extends Node2D
## Vuruş, kalkan sekmesi ve ruh bağı yansımaları için piksel kıvılcım patlaması.

var color: Color = Color(1.0, 0.55, 0.45)
var _age: float = 0.0
var _lifetime: float = 0.24
var _parts: Array[Dictionary] = []


static func spawn(parent: Node, world_pos: Vector2, p_color: Color, count: int = 7) -> void:
	if parent == null:
		return
	var hs: HitSparks = HitSparks.new()
	hs.global_position = world_pos
	hs.color = p_color
	hs.z_index = 30
	for _i: int in count:
		var ang: float = randf() * TAU
		var spd: float = randf_range(38.0, 115.0)
		hs._parts.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(ang) * spd,
			"sz": randf_range(1.2, 2.6)
		})
	hs.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(hs)
	hs.global_position = world_pos
	hs.reset_physics_interpolation()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	for p: Dictionary in _parts:
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["vel"] = (p["vel"] as Vector2) * (1.0 - 7.0 * delta)
	queue_redraw()


func _draw() -> void:
	var a: float = clampf(1.0 - _age / _lifetime, 0.0, 1.0)
	var c: Color = Color(color.r, color.g, color.b, a)
	for p: Dictionary in _parts:
		var sz: float = float(p["sz"]) * a
		var pos: Vector2 = p["pos"] as Vector2
		draw_rect(Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
