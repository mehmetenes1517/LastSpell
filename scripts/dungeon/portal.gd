class_name Portal
extends Node2D
## Zindan 1 taş kemerli Boşluk Portalı (Assets/Tiles/dungeon_portal_sheet_256x64.png: 4 kare 64x64).
## - Çıkış portalı (varsayılan): kattaki tüm düşmanlar ölünce mührü kırılır ve açılır.
## - Giriş portalı (entry = true): oyuncunun seviyeye ilk geldiği görsel kemer (arrive() ile belirir).

signal opened()
signal entered(body: Node2D)

const PORTAL_TEX: Texture2D = preload("res://Assets/Tiles/dungeon_portal_sheet_256x64.png")
const FRAME_W: int = 64
const FRAME_H: int = 64
const FRAME_COUNT: int = 4
const FPS: float = 7.5
const ENTRY_CLOSE_DELAY: float = 0.95

var entry: bool = false
var is_open: bool = false

var _t: float = 0.0
var _open_k: float = 0.0   ## 0 = mühürlü/kapalı, 1 = tamamen açık
var _close_timer: float = -1.0
var _area: Area2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if entry:
		is_open = false
		visible = false
		return
	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2   # oyuncu katmanı
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 13.0
	cs.shape = shape
	cs.position = Vector2(0, -14)
	_area.add_child(cs)
	add_child(_area)


func arrive() -> void:
	if not entry:
		return
	visible = true
	is_open = true
	_open_k = 1.0
	_t = 0.0
	_close_timer = ENTRY_CLOSE_DELAY


func close() -> void:
	if not is_open:
		return
	is_open = false
	_close_timer = -1.0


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
	if entry and is_open and _close_timer >= 0.0:
		_close_timer -= delta
		if _close_timer <= 0.0:
			close()
	_open_k = move_toward(_open_k, 1.0 if is_open else 0.0, delta * 1.4)
	if is_open and _open_k > 0.6 and _area != null:
		for body: Node2D in _area.get_overlapping_bodies():
			if body is Player:
				entered.emit(body)
	queue_redraw()


func _draw() -> void:
	var k: float = _open_k
	var center: Vector2 = Vector2(0, -24)

	# Açıkken yumuşak radyal Boşluk parıltısı
	if k > 0.02:
		var pulse: float = 0.88 + 0.12 * sin(_t * 4.2)
		var gr: float = 42.0 * pulse * k
		var glow_col: Color = Color(0.28, 0.88, 1.0, 0.32 * k) if not entry else Color(0.35, 0.82, 1.0, 0.24 * k)
		draw_texture_rect(HouseProp.get_soft_glow_texture(),
			Rect2(center - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), false, glow_col)

	# 4 karelik taş kemerli portal sprite'ı (mühürlüyken donuk/kararmış)
	var frame: int = (int(floor(_t * FPS)) % FRAME_COUNT) if k > 0.05 else 0
	var src: Rect2 = Rect2(float(frame * FRAME_W), 0.0, float(FRAME_W), float(FRAME_H))
	var dst: Rect2 = Rect2(-32.0, -56.0, float(FRAME_W), float(FRAME_H))
	var tint: Color = Color(0.36, 0.36, 0.44, 1.0).lerp(Color.WHITE, k)
	draw_texture_rect_region(PORTAL_TEX, dst, src, tint)

	# Açıkken yükselen ince camgöbeği kıvılcımlar
	if k > 0.2:
		for i: int in 5:
			var ph: float = fmod(_t * 0.75 + float(i) * 0.2, 1.0)
			var px: float = sin(_t * 2.1 + float(i) * 1.7) * 13.0
			var py: float = -6.0 - ph * 38.0
			var a: float = sin(ph * PI) * 0.8 * k
			draw_rect(Rect2(px - 1.0, py - 1.0, 2.0, 2.0), Color(0.78, 0.98, 1.0, a))

	# Giriş portalı kapandığında kemer içi kararır (girdap söner)
	if k < 0.95 and entry:
		var dark_a: float = 0.88 * (1.0 - k)
		var dark_col: Color = Color(0.04, 0.03, 0.07, dark_a)
		draw_circle(Vector2(0.0, -29.0), 11.5, dark_col)
		draw_rect(Rect2(-12.0, -29.0, 24.0, 21.0), dark_col)

	# Çıkış portalı mühürlüyken kemer ortasında sönük kızıl mühür
	if k < 0.95 and not entry:
		var pulse: float = 0.55 + 0.35 * sin(_t * 2.6)
		var seal_a: float = pulse * (1.0 - k)
		var seal: Color = Color(0.92, 0.22, 0.26, seal_a)
		draw_rect(Rect2(-14, -40, 28, 34), Color(0.04, 0.03, 0.07, 0.65 * (1.0 - k)))
		draw_line(center + Vector2(-7, -9), center + Vector2(7, 9), seal, 1.6)
		draw_line(center + Vector2(7, -9), center + Vector2(-7, 9), seal, 1.6)
		draw_arc(center, 9.0, 0.0, TAU, 20, seal, 1.2)
