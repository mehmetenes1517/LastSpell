class_name RoomLockGate
extends StaticBody2D
## Oda kilidi kapısı (Enter the Gungeon tarzı): Oyuncu düşmanlı bir odaya girince
## koridor ağızlarını mühürler, odadaki tüm düşmanlar ölünce çözülerek açılır.

var gate_size: Vector2 = Vector2(48, 16)
var is_boss_gate: bool = false

var _t: float = 0.0
var _slam_k: float = 0.0
var _unlocking: bool = false
var _alpha: float = 1.0
var _col: CollisionShape2D


func configure(p_size: Vector2, boss: bool = false) -> void:
	gate_size = p_size
	is_boss_gate = boss


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	z_index = -1
	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = gate_size
	_col.shape = rect
	add_child(_col)

	# Hızlı kapanma animasyonu
	_slam_k = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "_slam_k", 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func unlock_and_free(play_fx: bool = true) -> void:
	if _unlocking:
		return
	_unlocking = true
	if _col != null:
		_col.set_deferred("disabled", true)
	collision_layer = 0
	if not play_fx:
		queue_free()
		return
	var tw: Tween = create_tween()
	tw.tween_property(self, "_alpha", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(queue_free)


func _draw() -> void:
	var half: Vector2 = gate_size * 0.5
	var k: float = clampf(_slam_k, 0.05, 1.0)
	var horizontal: bool = gate_size.x >= gate_size.y
	var draw_size: Vector2 = Vector2(gate_size.x, gate_size.y * k) if horizontal else Vector2(gate_size.x * k, gate_size.y)
	var rect: Rect2 = Rect2(-draw_size * 0.5, draw_size)

	var pulse: float = 0.72 + 0.28 * sin(_t * 5.0)
	var rune_col: Color = Color(0.95, 0.28, 0.32, 0.85 * pulse * _alpha) if is_boss_gate else Color(0.42, 0.92, 0.9, 0.85 * pulse * _alpha)
	var glow_col: Color = Color(rune_col.r, rune_col.g, rune_col.b, 0.22 * pulse * _alpha)
	var iron_dark: Color = Color(0.11, 0.12, 0.16, 0.94 * _alpha)
	var iron_mid: Color = Color(0.24, 0.26, 0.33, 0.96 * _alpha)
	var iron_hi: Color = Color(0.42, 0.46, 0.56, 0.85 * _alpha)

	# Alt sis/mühür parıltısı
	draw_rect(rect.grow(2.0), glow_col)
	# Koyu demir arka çerçeve
	draw_rect(rect, iron_dark)
	draw_rect(rect, iron_mid, false, 1.0)

	# Demir parmaklık çubukları
	if horizontal:
		var bars: int = maxi(4, int(gate_size.x / 8.0))
		for i: int in range(1, bars):
			var bx: float = -half.x + float(i) * (gate_size.x / float(bars))
			draw_line(Vector2(bx, rect.position.y + 1.0), Vector2(bx, rect.end.y - 1.0), iron_hi, 2.0)
			draw_line(Vector2(bx - 1.0, rect.position.y + 1.0), Vector2(bx - 1.0, rect.end.y - 1.0), iron_dark, 1.0)
		# Yatay parlayan Boşluk mühür şeridi
		draw_line(Vector2(rect.position.x + 2.0, 0.0), Vector2(rect.end.x - 2.0, 0.0), rune_col, 2.0)
	else:
		var bars: int = maxi(4, int(gate_size.y / 8.0))
		for i: int in range(1, bars):
			var by: float = -half.y + float(i) * (gate_size.y / float(bars))
			draw_line(Vector2(rect.position.x + 1.0, by), Vector2(rect.end.x - 1.0, by), iron_hi, 2.0)
			draw_line(Vector2(rect.position.x + 1.0, by - 1.0), Vector2(rect.end.x - 1.0, by - 1.0), iron_dark, 1.0)
		# Dikey parlayan Boşluk mühür şeridi
		draw_line(Vector2(0.0, rect.position.y + 2.0), Vector2(0.0, rect.end.y - 2.0), rune_col, 2.0)
