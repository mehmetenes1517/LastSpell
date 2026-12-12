class_name WitnessWave
extends Shockwave
## Durağan Tanık'ın karanlık yüzünden yayılan yavaş, yay şeklindeki uğultu dalgası.
## Duvar/sütun (siper) arkasına geçerek, menzilden çıkarak veya Tanık'ın arkasına atılarak kaçılabilir.


func _init() -> void:
	is_full_ring = false
	half_arc = deg_to_rad(60.0)
	speed = 48.0
	start_radius = 6.0
	max_radius = 125.0
	band = 7.0
	damage = 1
	outer_color = Color(0.08, 0.08, 0.1)
	inner_color = Color(0.9, 0.92, 1.0)
	outer_width = 3.0
	inner_width = 1.0
	outer_alpha_scale = 0.55
	inner_alpha_scale = 0.45
	arc_segments = 28
