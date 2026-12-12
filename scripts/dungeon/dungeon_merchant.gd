class_name DungeonMerchant
extends StaticBody2D
## Zindan Tüccarı: Boşluk tarafında feneriyle bekleyen gizemli satıcı.
## [E] ile etkileşime girildiğinde Altın + Hollow Parçası (+ kalıcı Boss Çekirdeği) ile yeni büyüler satar.

const ASSET_PATHS: Array[String] = [
	"res://Assets/Animations/dungeon_merchant_sheet.png",
	"res://Assets/HUD/dungeon_merchant_sheet.png",
	"res://Assets/Tiles/dungeon_merchant_sheet.png",
]

static var _sheet_tex: Texture2D
static var _sheet_checked: bool = false

var _t: float = 0.0
var _player_near: bool = false
var _hint: Label


static func _get_sheet() -> Texture2D:
	if not _sheet_checked:
		_sheet_checked = true
		for p: String in ASSET_PATHS:
			if ResourceLoader.exists(p):
				var tex: Texture2D = load(p) as Texture2D
				if tex != null:
					_sheet_tex = tex
					break
	return _sheet_tex


func _ready() -> void:
	add_to_group("merchant")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 1
	collision_mask = 0
	_t = randf() * TAU

	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(18, 10)
	cs.shape = rect
	cs.position = Vector2(0, -5)
	add_child(cs)

	_hint = Label.new()
	_hint.text = "[E]"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-16, -38)
	_hint.size = Vector2(32, 12)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color(0.7, 0.96, 0.95))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.modulate.a = 0.0
	add_child(_hint)


func _process(delta: float) -> void:
	_t += delta
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p != null and is_instance_valid(p):
		_player_near = global_position.distance_to(p.global_position) < 42.0
	else:
		_player_near = false
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _player_near else 0.0, delta * 5.0)
	queue_redraw()


func interact(_player: Node) -> void:
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if h.merchant_ui != null:
			h.merchant_ui.open_shop()


func _draw() -> void:
	var pulse: float = 0.85 + 0.15 * sin(_t * 3.4)
	# Soluk Boşluk feneri ışık halesi
	var glow_r: float = 30.0 * pulse
	draw_texture_rect(HouseProp.get_soft_glow_texture(),
		Rect2(Vector2(-glow_r + 10.0, -glow_r - 10.0), Vector2(glow_r * 2.0, glow_r * 2.0)),
		false, Color(0.32, 0.9, 0.96, 0.28 * pulse))

	# Yıpranmış küçük kilim + yer gölgesi
	draw_rect(Rect2(-14, -4, 28, 8), Color(0.18, 0.1, 0.16, 0.85))
	draw_rect(Rect2(-14, -4, 28, 8), Color(0.45, 0.3, 0.36, 0.6), false, 1.0)
	draw_rect(Rect2(-8, -2, 16, 4), Color(0, 0, 0, 0.32))

	var tex: Texture2D = _get_sheet()
	if tex != null:
		var th: float = float(tex.get_height())
		var tw: float = float(tex.get_width())
		var frames: int = maxi(1, int(round(tw / th)))
		var idx: int = int(floor(_t * 4.5)) % frames
		var src: Rect2 = Rect2(float(idx) * th, 0.0, th, th)
		draw_texture_rect_region(tex, Rect2(-th * 0.5, -th + 2.0, th, th), src)
		return

	# Piksel-art yedek çizim: kapüşonlu karanlık Boşluk tüccarı + fener
	var bob: float = sin(_t * 2.6) * 0.8
	# Pelerin gövdesi
	var body_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-7, -2), Vector2(7, -2), Vector2(5, -18 + bob), Vector2(-5, -18 + bob)
	])
	draw_colored_polygon(body_pts, Color(0.11, 0.12, 0.17))
	draw_polyline(body_pts + PackedVector2Array([body_pts[0]]), Color(0.28, 0.34, 0.44), 1.0)
	# Kapüşon
	draw_circle(Vector2(0, -21 + bob), 6.0, Color(0.14, 0.15, 0.22))
	draw_rect(Rect2(-4, -23 + bob, 8, 5), Color(0.03, 0.03, 0.06))
	# İki soluk parlayan göz
	draw_rect(Rect2(-2.5, -21 + bob, 1.5, 1.5), Color(0.65, 0.98, 0.98))
	draw_rect(Rect2(1.0, -21 + bob, 1.5, 1.5), Color(0.65, 0.98, 0.98))
	# Yanında asılı camgöbeği fener
	var sway: float = sin(_t * 2.2) * 1.2
	draw_line(Vector2(5, -14 + bob), Vector2(11, -15 + bob), Color(0.35, 0.3, 0.25), 1.5)
	draw_line(Vector2(11, -15 + bob), Vector2(11 + sway, -9 + bob), Color(0.3, 0.32, 0.38), 1.0)
	draw_rect(Rect2(9.5 + sway, -9 + bob, 3, 4), Color(0.55, 0.96, 1.0, 0.95))
	draw_rect(Rect2(9.5 + sway, -9 + bob, 3, 4), Color(0.16, 0.24, 0.3), false, 1.0)
