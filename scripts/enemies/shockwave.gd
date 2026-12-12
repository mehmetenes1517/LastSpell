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

## unsevered_shockwave_sheet.png (256x64, 4 kare) piksel ölçümleri — görsel halka ile hasar bölgesi %100 eşzamanlı:
const SHEET_FRAME_MID_R: PackedFloat32Array = [9.6, 16.6, 23.9, 28.8]
const SHEET_FRAME_INNER_R: PackedFloat32Array = [6.2, 12.6, 19.4, 24.8]
const SHEET_FRAME_HALF_BAND: PackedFloat32Array = [2.5, 2.9, 3.1, 2.8]
const SHEET_FRAME_SQUASH: PackedFloat32Array = [0.680, 0.692, 0.685, 0.651]
const SHEET_FRAME_CENTER: Array[Vector2] = [
	Vector2(31.5, 33.5),
	Vector2(31.5, 34.5),
	Vector2(31.0, 34.5),
	Vector2(31.5, 33.5),
]

var _radius: float = 10.0
var _hit: bool = false
var _ray_limits: PackedFloat32Array = PackedFloat32Array()
var _ray_angles: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_radius = start_radius
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 6
	if sprite_sheet != null and is_full_ring:
		arc_segments = maxi(arc_segments, 96)
	_bake_cover_rays()


## Her açı dilimi için duvar/sütun (layer 1) çarpma mesafesini hesaplar -> siper arkasında dalga kesilir
func _bake_cover_rays() -> void:
	var count: int = maxi(arc_segments, 8)
	_ray_limits.resize(count + 1)
	_ray_angles.resize(count + 1)
	var a_start: float = 0.0 if is_full_ring else (direction - half_arc)
	var span: float = TAU if is_full_ring else (half_arc * 2.0)
	var ray_reach: float = max_radius * 1.35 if (sprite_sheet != null and is_full_ring) else max_radius
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for i: int in count + 1:
		var ang: float = a_start + span * (float(i) / float(count))
		_ray_angles[i] = ang
		var to_p: Vector2 = global_position + Vector2.from_angle(ang) * ray_reach
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, to_p, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			_ray_limits[i] = ray_reach
		else:
			var hp: Vector2 = hit.get("position") as Vector2
			_ray_limits[i] = global_position.distance_to(hp)


func _current_sheet_frame() -> int:
	var prog: float = clampf((_radius - start_radius) / maxf(max_radius - start_radius, 1.0), 0.0, 1.0)
	if prog < 0.16:
		return 0
	if prog < 0.38:
		return 1
	if prog < 0.68:
		return 2
	return 3


func _physics_process(delta: float) -> void:
	_radius += speed * delta
	if _radius >= max_radius:
		queue_free()
		return
	if not _hit and target != null and is_instance_valid(target) and not target.is_dead:
		var use_sheet: bool = sprite_sheet != null and is_full_ring
		var target_center: Vector2 = target.global_position + (Vector2(0, -4) if use_sheet else Vector2(0, -6))
		var off: Vector2 = target_center - global_position
		var in_arc: bool = is_full_ring or absf(angle_difference(direction, off.angle())) < half_arc
		var eff_dist: float = off.length()
		var eff_band: float = band
		if use_sheet:
			var f: int = _current_sheet_frame()
			var scale_k: float = _radius / SHEET_FRAME_MID_R[f]
			eff_dist = Vector2(off.x, off.y / SHEET_FRAME_SQUASH[f]).length()
			eff_band = clampf(SHEET_FRAME_HALF_BAND[f] * scale_k * 0.78, 4.5, 11.5)
		if in_arc and absf(eff_dist - _radius) <= eff_band:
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

	# Piksel-art şok dalgası şeridini duvar/sütun görünürlük çokgenine (ray limits) göre KESEREK çiz!
	if sprite_sheet != null and is_full_ring:
		_draw_occluded_sheet_ring()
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


func _frame_box_limit(dir_v: Vector2, c_px: Vector2, scale_k: float) -> float:
	var max_x: float = (63.5 - c_px.x) if dir_v.x > 0.0 else (c_px.x - 0.5)
	var max_y: float = (63.5 - c_px.y) if dir_v.y > 0.0 else (c_px.y - 0.5)
	return minf(max_x / maxf(absf(dir_v.x), 0.0001), max_y / maxf(absf(dir_v.y), 0.0001)) * scale_k


func _sheet_uv(local_p: Vector2, f_offset: float, c_px: Vector2, scale_k: float) -> Vector2:
	var px: Vector2 = c_px + local_p / scale_k
	return Vector2((f_offset + clampf(px.x, 0.5, 63.5)) / 256.0, clampf(px.y, 0.5, 63.5) / 64.0)


func _draw_occluded_sheet_ring() -> void:
	var prog: float = clampf((_radius - start_radius) / maxf(max_radius - start_radius, 1.0), 0.0, 1.0)
	var f: int = _current_sheet_frame()
	var scale_k: float = _radius / SHEET_FRAME_MID_R[f]
	var c_px: Vector2 = SHEET_FRAME_CENTER[f]
	var f_off: float = float(f * 64)
	var sa: float = clampf((1.0 - prog * 0.55) * 0.96, 0.0, 1.0)
	var col: Color = Color(1.0, 1.0, 1.0, sa)
	var cols: PackedColorArray = PackedColorArray([col, col, col])
	var uv_center: Vector2 = _sheet_uv(Vector2.ZERO, f_off, c_px, scale_k)
	var inner_skip: float = maxf((SHEET_FRAME_INNER_R[f] - 1.5) * scale_k * SHEET_FRAME_SQUASH[f], 0.0)

	for i: int in _ray_angles.size() - 1:
		var d0: Vector2 = Vector2.from_angle(_ray_angles[i])
		var d1: Vector2 = Vector2.from_angle(_ray_angles[i + 1])
		var lim0: float = minf(_ray_limits[i], _frame_box_limit(d0, c_px, scale_k))
		var lim1: float = minf(_ray_limits[i + 1], _frame_box_limit(d1, c_px, scale_k))
		if absf(_ray_limits[i] - _ray_limits[i + 1]) > 10.0:
			var m: float = minf(lim0, lim1)
			lim0 = m
			lim1 = m
		if lim0 <= inner_skip and lim1 <= inner_skip:
			continue
		var p0: Vector2 = d0 * lim0
		var p1: Vector2 = d1 * lim1
		var pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, p0, p1])
		var uvs: PackedVector2Array = PackedVector2Array([
			uv_center,
			_sheet_uv(p0, f_off, c_px, scale_k),
			_sheet_uv(p1, f_off, c_px, scale_k),
		])
		draw_polygon(pts, cols, uvs, sprite_sheet)
