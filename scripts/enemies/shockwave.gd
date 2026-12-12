class_name Shockwave
extends Node2D
## Duvar ve sütunlar (layer 1) tarafından kesilen genişleyen şok dalgası taban sınıfı (OOP).
## Hem görsel yay hem de hasar kontrolü siper arkasına geçildiğinde dalgayı engeller!

var direction: float = 0.0           ## yayın merkez açısı (is_full_ring=false iken)
var half_arc: float = PI             ## yay yarım açısı (PI = tam 360 derece)
var is_full_ring: bool = true
var speed: float = 72.0
var start_radius: float = 10.0
var max_radius: float = 155.0
var band: float = 7.0                ## dalga cephesi kalınlığı
var damage: int = 1
var target: Player

var outer_color: Color = Color(0.4, 0.92, 1.0)
var inner_color: Color = Color(0.95, 1.0, 1.0)
var outer_width: float = 3.0
var inner_width: float = 1.2
var outer_alpha_scale: float = 0.65
var inner_alpha_scale: float = 0.55
var arc_segments: int = 48
var sprite_sheet: Texture2D = null   ## isteğe bağlı 4 karelik 64x64 patlama şeridi

const SHEET_FRAME_RX: PackedFloat32Array = [13.0, 20.0, 27.5, 32.0]
const SHEET_Y_SQUASH: float = 0.68     ## 3/4 izometrik halka oranı (unsevered_shockwave_sheet)
const SHEET_CENTER_Y_OFF: float = 2.5  ## 64x64 kare içi halka dikey merkez sapması

var _radius: float = 10.0
var _hit: bool = false
var _ray_limits: PackedFloat32Array = PackedFloat32Array()
var _ray_angles: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_radius = start_radius
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 6
	_bake_cover_rays()


## Her açı dilimi için duvar/sütun (layer 1) çarpma mesafesini hesaplar -> siper arkasında dalga kesilir
func _bake_cover_rays() -> void:
	var count: int = maxi(arc_segments, 8)
	_ray_limits.resize(count + 1)
	_ray_angles.resize(count + 1)
	var a_start: float = 0.0 if is_full_ring else (direction - half_arc)
	var span: float = TAU if is_full_ring else (half_arc * 2.0)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for i: int in count + 1:
		var ang: float = a_start + span * (float(i) / float(count))
		_ray_angles[i] = ang
		var to_p: Vector2 = global_position + Vector2.from_angle(ang) * max_radius
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, to_p, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			_ray_limits[i] = max_radius
		else:
			var hp: Vector2 = hit.get("position") as Vector2
			_ray_limits[i] = global_position.distance_to(hp)


func _physics_process(delta: float) -> void:
	_radius += speed * delta
	if _radius >= max_radius:
		queue_free()
		return
	if not _hit and target != null and is_instance_valid(target) and not target.is_dead:
		var target_center: Vector2 = target.global_position + Vector2(0, -6)
		var off: Vector2 = target_center - global_position
		var in_arc: bool = is_full_ring or absf(angle_difference(direction, off.angle())) < half_arc
		var eff_dist: float = Vector2(off.x, off.y / SHEET_Y_SQUASH).length() if (sprite_sheet != null and is_full_ring) else off.length()
		if in_arc and absf(eff_dist - _radius) < band:
			# Canlı siper kontrolü: dalga merkezi ile oyuncu arasında duvar/sütun varsa hasar vermez!
			if not _is_blocked_by_cover(target_center):
				_hit = true
				target.take_damage(damage, global_position)
	queue_redraw()


func _is_blocked_by_cover(target_point: Vector2) -> bool:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, target_point, 1)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _draw() -> void:
	if _ray_angles.size() < 2:
		return
	var life: float = clampf(1.0 - _radius / max_radius, 0.0, 1.0)

	# Piksel-art şok dalgası şeridi varsa ham daire çizme — doğrudan sprite şeridini 1:1 yarıçapla kullan!
	if sprite_sheet != null and is_full_ring:
		var prog: float = clampf((_radius - start_radius) / maxf(max_radius - start_radius, 1.0), 0.0, 1.0)
		var f: int = mini(int(floor(prog * 4.0)), 3)
		var src: Rect2 = Rect2(float(f * 64), 0.0, 64.0, 64.0)
		var scale_k: float = _radius / SHEET_FRAME_RX[f]
		var sz: float = 64.0 * scale_k
		var y_shift: float = -SHEET_CENTER_Y_OFF * scale_k
		var sa: float = clampf((1.0 - prog * 0.55) * 0.96, 0.0, 1.0)
		draw_texture_rect_region(sprite_sheet, Rect2(-sz * 0.5, -sz * 0.5 + y_shift, sz, sz), src, Color(1, 1, 1, sa))
		return

	var a_out: float = outer_alpha_scale * life + 0.12
	var a_in: float = inner_alpha_scale * life + 0.08
	var c_out: Color = Color(outer_color.r, outer_color.g, outer_color.b, a_out)
	var c_in: Color = Color(inner_color.r, inner_color.g, inner_color.b, a_in)
	var inner_r: float = maxf(_radius - 3.0, 1.0)

	# Sadece duvara/sütuna çarpmamış açı segmentlerini çiz -> siper arkasında net güvenli gölge!
	for i: int in _ray_angles.size() - 1:
		if _radius > _ray_limits[i] or _radius > _ray_limits[i + 1]:
			continue
		var d0: Vector2 = Vector2.from_angle(_ray_angles[i])
		var d1: Vector2 = Vector2.from_angle(_ray_angles[i + 1])
		draw_line(d0 * _radius, d1 * _radius, c_out, outer_width)
		draw_line(d0 * inner_r, d1 * inner_r, c_in, inner_width)
