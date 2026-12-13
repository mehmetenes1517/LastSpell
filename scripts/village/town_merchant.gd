class_name TownMerchant
extends StaticBody2D
## Oakhaven Köy Meydanı Tüccarı (town_merchant_sheet.png: 128x64, 2 satır x 4 kare 32x32).
## Satır 0: şapkalı ve fularlı sakin bekleme animasyonu. [E] ile diyalog + Büyü Dükkanı açılır.

const SHEET_TEX: Texture2D = preload("res://Assets/Animations/town_merchant_sheet.png")
const FRAME_SIZE: int = 32
const IDLE_FRAMES: int = 4
const PROMPT_DIST: float = 40.0

var _t: float = 0.0
var _player_near: bool = false
var _hint: Label
var _greeted: bool = false


func _ready() -> void:
	add_to_group("merchant")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 1
	collision_mask = 0
	_t = randf() * TAU

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(18.0, 10.0)
	col.shape = rect
	col.position = Vector2(0.0, -5.0)
	add_child(col)

	var sensor: _InteractProxy = _InteractProxy.new()
	sensor.target = self
	sensor.collision_layer = 1
	sensor.collision_mask = 0
	var s_col: CollisionShape2D = CollisionShape2D.new()
	var s_shape: CircleShape2D = CircleShape2D.new()
	s_shape.radius = 24.0
	s_col.shape = s_shape
	s_col.position = Vector2(0.0, -8.0)
	sensor.add_child(s_col)
	add_child(sensor)

	_hint = Label.new()
	_hint.text = "[E]"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-16.0, -36.0)
	_hint.size = Vector2(32.0, 12.0)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.modulate.a = 0.0
	add_child(_hint)


func _process(delta: float) -> void:
	_t += delta
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p != null and is_instance_valid(p):
		_player_near = global_position.distance_to(p.global_position) < PROMPT_DIST
	else:
		_player_near = false
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _player_near else 0.0, delta * 5.0)
	queue_redraw()


func interact(_player: Node) -> void:
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if not _greeted and h.dialogue_ui != null:
			_greeted = true
			h.dialogue_ui.dialogue_finished.connect(func() -> void:
				if is_instance_valid(self) and not h.dialogue_ui.was_dismissed and h.merchant_ui != null:
					h.merchant_ui.open_shop("TOWN MERCHANT"), CONNECT_ONE_SHOT)
			h.show_dialogue([{
				"speaker": "TOWN MERCHANT",
				"portrait": "town_merchant",
				"voice": "town_merchant",
				"text": "Good day, Elder. Few dare step out into the square anymore — show me your coin and Hollow remnants.",
			}])
			return
		if h.merchant_ui != null:
			h.merchant_ui.open_shop("TOWN MERCHANT")


func _draw() -> void:
	var pulse: float = 0.88 + 0.12 * sin(_t * 2.8)
	# Sıcak köy meydanı fener aurası
	var glow_r: float = 22.0 * pulse
	draw_texture_rect(HouseProp.get_soft_glow_texture(),
		Rect2(Vector2(-glow_r, -glow_r - 12.0), Vector2(glow_r * 2.0, glow_r * 2.0)),
		false, Color(1.0, 0.78, 0.38, 0.15 * pulse))

	# Satır 0: 4 kare sakin bekleme animasyonu (32x32)
	var idx: int = int(floor(_t * 4.5)) % IDLE_FRAMES
	var src: Rect2 = Rect2(float(idx * FRAME_SIZE), 0.0, float(FRAME_SIZE), float(FRAME_SIZE))
	draw_texture_rect_region(SHEET_TEX, Rect2(-16.0, -30.0, 32.0, 32.0), src, Color.WHITE)


class _InteractProxy extends Area2D:
	var target: TownMerchant

	func interact(player: Node) -> void:
		if target != null and is_instance_valid(target):
			target.interact(player)
