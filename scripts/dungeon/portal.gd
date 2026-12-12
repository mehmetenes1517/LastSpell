class_name Portal
extends Node2D
## İki türü var:
## - Çıkış portalı (varsayılan): başta mühürlü; bekçiler öldürülünce açılır. Açıkken içine giren
##   oyuncu `entered` sinyalini verir (kararı Dungeon verir).
## - Giriş portalı (entry = true): oyuncunun seviyeye ilk geldiği yer. Sadece görsel; arrive() ile
##   açılır, içine girilmez.

signal opened()
signal entered(body: Node2D)

## Giriş portalı mı? (oyuncunun geldiği, girilmeyen portal)
var entry: bool = false
var is_open: bool = false

var _fill_color: Color = Color(0.38, 0.18, 0.72)
var _ring_color: Color = Color(0.88, 0.75, 1.0)
var _glow_color: Color = Color(0.6, 0.3, 1.0)

var _t: float = 0.0
var _open_k: float = 0.0   ## 0 = mühürlü, 1 = tamamen açık
var _area: Area2D


func _ready() -> void:
	if entry:
		# Soğuk mavi-turkuaz ton; arrive() çağrılana kadar görünmez
		_fill_color = Color(0.12, 0.4, 0.62)
		_ring_color = Color(0.7, 0.92, 1.0)
		_glow_color = Color(0.3, 0.7, 1.0)
		is_open = true
		visible = false
		return
	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2   # oyuncu katmanı
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 9.0
	cs.shape = shape
	cs.position = Vector2(0, -10)
	_area.add_child(cs)
	add_child(_area)


## Giriş portalı: oyuncu çıkarken portal açılır
func arrive() -> void:
	if not entry:
		return
	visible = true
	_open_k = 0.0
	_t = 0.0


func open() -> void:
	if is_open:
		return
	is_open = true
	opened.emit()
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.45)
		cam.hitstop(0.08, 0.1)


func _physics_process(delta: float) -> void:
	_t += delta
	_open_k = move_toward(_open_k, 1.0 if is_open else 0.0, delta * 1.4)
	if is_open and _open_k > 0.6 and _area != null:
		for body: Node2D in _area.get_overlapping_bodies():
			if body is Player:
				entered.emit(body)
	queue_redraw()


func _ellipse(c: Vector2, rx: float, ry: float, n: int, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw() -> void:
	var c: Vector2 = Vector2(0, -16)
	var k: float = _open_k
	draw_rect(Rect2(-13, -2, 26, 4), Color(0, 0, 0, 0.3))
	# Taş çerçeve
	var frame: PackedVector2Array = _ellipse(c, 13.0, 19.0, 36)
	draw_colored_polygon(frame, Color(0.36, 0.36, 0.44))
	draw_polyline(frame, Color(0.14, 0.14, 0.2), 1.0)
	# İç
	var inner: PackedVector2Array = _ellipse(c, 10.0, 16.0, 36)
	var fill: Color = Color(0.04, 0.03, 0.08).lerp(_fill_color, k)
	draw_colored_polygon(inner, fill)
	if k > 0.01:
		draw_circle(c, 24.0 + 2.0 * sin(_t * 4.0), Color(_glow_color.r, _glow_color.g, _glow_color.b, 0.07 * k))
		# İçe doğru dönen halkalar
		for i: int in 4:
			var ph: float = fmod(_t * 0.7 + float(i) * 0.25, 1.0)
			var s: float = 1.0 - ph
			var a0: float = _t * 3.0 + float(i) * 1.7
			draw_polyline(_ellipse(c, 9.0 * s, 15.0 * s, 20, a0, a0 + PI * 1.4),
				Color(_ring_color.r, _ring_color.g, _ring_color.b, (1.0 - ph) * 0.9 * k), 1.0)
		# Kıvılcımlar
		for i: int in 7:
			var a: float = _t * 1.3 + float(i) * 0.9
			var rr: float = 0.25 + 0.7 * fmod(_t * 0.45 + float(i) * 0.19, 1.0)
			var p: Vector2 = c + Vector2(cos(a) * 9.0 * rr, sin(a) * 14.0 * rr)
			draw_rect(Rect2(p, Vector2.ONE), Color(1, 1, 1, 0.8 * k))
	if k < 0.99 and not entry:
		# Mühür: sönük kırmızı simge
		var pulse: float = 0.45 + 0.35 * sin(_t * 2.5)
		var seal: Color = Color(0.8, 0.15, 0.2, pulse * (1.0 - k))
		draw_line(c + Vector2(-4, -6), c + Vector2(4, 6), seal, 1.0)
		draw_line(c + Vector2(4, -6), c + Vector2(-4, 6), seal, 1.0)
		draw_arc(c, 6.0, 0.0, TAU, 16, seal, 1.0)
