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
const ENTRY_CLOSE_DELAY: float = 0.35
const OPEN_SPEED: float = 1.4
const CLOSE_SPEED: float = 4.2

var entry: bool = false
var is_open: bool = false

var _t: float = 0.0
var _open_k: float = 0.0   ## 0 = mühürlü/kapalı, 1 = tamamen açık
var _close_timer: float = -1.0
var _area: Area2D

static var _closed_arch_tex: ImageTexture = null
static var _vortex_sheet_tex: ImageTexture = null


static func _ensure_split_textures() -> void:
	if _closed_arch_tex != null and _vortex_sheet_tex != null:
		return
	var src: Image = PORTAL_TEX.get_image()
	if src == null:
		return
	if src.is_compressed():
		src.decompress()
	var arch_img: Image = Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	var vortex_img: Image = Image.create(FRAME_W * FRAME_COUNT, FRAME_H, false, Image.FORMAT_RGBA8)
	arch_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	vortex_img.fill(Color(0.0, 0.0, 0.0, 0.0))

	for y: int in range(FRAME_H):
		for x: int in range(FRAME_W):
			var c0: Color = src.get_pixel(x, y)
			var differs: bool = false
			var darkest: Color = c0
			var darkest_lum: float = c0.get_luminance()
			for f: int in range(1, FRAME_COUNT):
				var cf: Color = src.get_pixel(x + f * FRAME_W, y)
				if cf != c0:
					differs = true
				var lum: float = cf.get_luminance()
				if lum < darkest_lum:
					darkest_lum = lum
					darkest = cf

			var in_arch_opening: bool = differs and y >= 14 and y <= 51 and x >= 18 and x <= 44
			var is_floor_glow: bool = y >= 55 and c0.a > 0.05 and (c0.b > c0.r + 0.08)

			if in_arch_opening:
				# Kapalıyken kemer içi tamamen şeffaf (arkadaki zemin/karakter görünür)
				for f: int in range(FRAME_COUNT):
					vortex_img.set_pixel(x + f * FRAME_W, y, src.get_pixel(x + f * FRAME_W, y))
			elif is_floor_glow:
				# Kapalıyken zemin gölgesi düz koyu gölgeye döner; açıkken camgöbeği yansıma belirir
				arch_img.set_pixel(x, y, Color(0.04, 0.047, 0.063, c0.a * 0.85))
				for f: int in range(FRAME_COUNT):
					vortex_img.set_pixel(x + f * FRAME_W, y, src.get_pixel(x + f * FRAME_W, y))
			elif differs:
				# Sütunlardaki rünler ve basamak parıltıları kapalıyken sönük taş renginde kalır
				arch_img.set_pixel(x, y, darkest)
				for f: int in range(FRAME_COUNT):
					vortex_img.set_pixel(x + f * FRAME_W, y, src.get_pixel(x + f * FRAME_W, y))
			else:
				arch_img.set_pixel(x, y, c0)

	_closed_arch_tex = ImageTexture.create_from_image(arch_img)
	_vortex_sheet_tex = ImageTexture.create_from_image(vortex_img)


func _ready() -> void:
	_ensure_split_textures()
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
	var rate: float = OPEN_SPEED if is_open else CLOSE_SPEED
	_open_k = move_toward(_open_k, 1.0 if is_open else 0.0, delta * rate)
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

	# Taş kemer her zaman görünür; kapalıyken ortası şeffaftır (arkası görünür)
	_ensure_split_textures()
	var frame: int = (int(floor(_t * FPS)) % FRAME_COUNT) if k > 0.01 else 0
	var src: Rect2 = Rect2(float(frame * FRAME_W), 0.0, float(FRAME_W), float(FRAME_H))
	var dst: Rect2 = Rect2(-32.0, -56.0, float(FRAME_W), float(FRAME_H))
	var arch_tint: Color = Color(0.72, 0.74, 0.82, 1.0).lerp(Color.WHITE, k)
	if _closed_arch_tex != null:
		draw_texture_rect(_closed_arch_tex, dst, false, arch_tint)
		if k > 0.01 and _vortex_sheet_tex != null:
			draw_texture_rect_region(_vortex_sheet_tex, dst, src, Color(1.0, 1.0, 1.0, k))
	else:
		draw_texture_rect_region(PORTAL_TEX, dst, src, arch_tint)

	# Açıkken yükselen ince camgöbeği kıvılcımlar
	if k > 0.2:
		for i: int in 5:
			var ph: float = fmod(_t * 0.75 + float(i) * 0.2, 1.0)
			var px: float = sin(_t * 2.1 + float(i) * 1.7) * 13.0
			var py: float = -6.0 - ph * 38.0
			var a: float = sin(ph * PI) * 0.8 * k
			draw_rect(Rect2(px - 1.0, py - 1.0, 2.0, 2.0), Color(0.78, 0.98, 1.0, a))

	# Çıkış portalı mühürlüyken boş kemer ortasında sönük kızıl mühür (arkası görünür)
	if k < 0.95 and not entry:
		var pulse: float = 0.55 + 0.35 * sin(_t * 2.6)
		var seal_a: float = pulse * (1.0 - k)
		var seal: Color = Color(0.92, 0.22, 0.26, seal_a)
		draw_line(center + Vector2(-7, -9), center + Vector2(7, 9), seal, 1.6)
		draw_line(center + Vector2(7, -9), center + Vector2(-7, 9), seal, 1.6)
		draw_arc(center, 9.0, 0.0, TAU, 20, seal, 1.2)
