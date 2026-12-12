class_name WitnessWave
extends Shockwave
## Durağan Tanık'ın karanlık yüzünden yayılan yavaş, yay şeklindeki uğultu sis dalgası.
## Duvar/sütun (siper) arkasına geçerek, menzilden çıkarak veya Tanık'ın arkasına atılarak kaçılabilir.

const WISP_TEX: Texture2D = preload("res://Assets/Animations/seething_woe_mist_sheet_128x32.png")

var _age: float = 0.0


func _init() -> void:
	is_full_ring = false
	half_arc = deg_to_rad(56.0)
	speed = 48.0
	start_radius = 10.0
	max_radius = 125.0
	band = 8.0
	damage = 1
	arc_segments = 16


func _physics_process(delta: float) -> void:
	_age += delta
	super._physics_process(delta)


func _draw() -> void:
	if _ray_angles.size() < 2:
		return
	var prog: float = clampf((_radius - start_radius) / maxf(max_radius - start_radius, 1.0), 0.0, 1.0)
	var fade: float = clampf(1.0 - prog * 0.72, 0.0, 1.0)
	var wisp_sz: float = lerpf(13.0, 20.0, prog)
	# Sadece duvara/sütuna çarpmamış açı dilimlerine piksel-art karanlık-soluk sis parçacıkları yerleştir
	var step: int = maxi(1, int(_ray_angles.size() / 9))
	for i: int in range(0, _ray_angles.size(), step):
		if _radius > _ray_limits[i]:
			continue
		var dir_v: Vector2 = Vector2.from_angle(_ray_angles[i])
		var pos: Vector2 = dir_v * _radius
		var f: int = (int(floor(_age * 7.0)) + i) % 4
		var src: Rect2 = Rect2(float(f * 32), 0.0, 32.0, 32.0)
		# Koyu çekirdek + soluk kenarlı hayaletimsi sis dalgası (ham geometrik çizgi yok!)
		draw_texture_rect_region(WISP_TEX, Rect2(pos - Vector2.ONE * (wisp_sz * 0.55), Vector2.ONE * (wisp_sz * 1.1)), src, Color(0.18, 0.2, 0.28, 0.58 * fade))
		draw_texture_rect_region(WISP_TEX, Rect2(pos - Vector2.ONE * (wisp_sz * 0.42), Vector2.ONE * (wisp_sz * 0.84)), src, Color(0.92, 0.96, 1.0, 0.78 * fade))
