class_name BasementPortal
extends Area2D
## Bodrumdaki Boşluk Portalı: basement_portal_sheet_256x64.png (4 kare 64x64).
## Oyuncu içine girdiğinde veya yakında [E] bastığında 1. Zindan'a geçişi tetikler.

signal entered(player: Player)

const PORTAL_TEX: Texture2D = preload("res://Assets/Wizard_House/basement_portal_sheet_256x64.png")
const FRAME_W: int = 64
const FRAME_H: int = 64
const FRAME_COUNT: int = 4
const FPS: float = 7.0

var _t: float = 0.0
var _triggered: bool = false
var _player_near: bool = false
var _hint_label: Label


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 1
	collision_mask = 2
	z_index = -1

	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 20.0
	cs.shape = shape
	add_child(cs)

	# Yaklaşma ipucu (sadece yaklaşınca görünür)
	_hint_label = Label.new()
	_hint_label.text = "BOŞLUK GEÇİDİ"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.position = Vector2(-52, -46)
	_hint_label.size = Vector2(104, 14)
	_hint_label.add_theme_font_size_override("font_size", 7)
	_hint_label.add_theme_color_override("font_color", Color(0.65, 0.96, 1.0, 0.95))
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.modulate.a = 0.0
	add_child(_hint_label)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p == null:
		# Player grupta olmayabilir; ebeveynden ara
		var parent: Node = get_parent()
		if parent != null:
			p = parent.get_node_or_null("Player") as Player
	if p != null:
		var dist: float = global_position.distance_to(p.global_position)
		_player_near = dist < 68.0
	var target_a: float = 1.0 if (_player_near and not _triggered) else 0.0
	_hint_label.modulate.a = move_toward(_hint_label.modulate.a, target_a, delta * 3.5)


func _on_body_entered(body: Node2D) -> void:
	if _triggered or not (body is Player):
		return
	_triggered = true
	entered.emit(body as Player)


func interact(player: Node) -> void:
	if _triggered or not (player is Player):
		return
	_triggered = true
	entered.emit(player as Player)


func _draw() -> void:
	var pulse: float = 0.88 + 0.12 * sin(_t * 4.0)
	# Yumuşak radyal Boşluk aurası
	var r: float = 52.0 * pulse
	draw_texture_rect(HouseProp.get_soft_glow_texture(), Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(0.25, 0.88, 1.0, 0.42 * pulse))

	# 4 karelik animasyonlu portal sprite'ı (64x64)
	var frame: int = int(floor(_t * FPS)) % FRAME_COUNT
	var src: Rect2 = Rect2(frame * FRAME_W, 0, FRAME_W, FRAME_H)
	var dst: Rect2 = Rect2(-FRAME_W * 0.5, -FRAME_H * 0.5, FRAME_W, FRAME_H)
	draw_texture_rect_region(PORTAL_TEX, dst, src)

	# Yükselen soluk Boşluk parçacıkları
	for i: int in 6:
		var phase: float = fmod(_t * 0.85 + float(i) * 0.1667, 1.0)
		var ang: float = float(i) * 1.05 + _t * 0.6
		var px: float = cos(ang) * (14.0 - phase * 6.0)
		var py: float = sin(ang) * 7.0 - phase * 26.0
		var alpha: float = sin(phase * PI) * 0.75
		draw_rect(Rect2(px - 1.0, py - 1.0, 2.0, 2.0), Color(0.7, 0.98, 1.0, alpha))
