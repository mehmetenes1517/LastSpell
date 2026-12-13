class_name HouseStairs
extends Area2D
## Kat geçiş bölgesi (1. Kat bodrum kapağı <-> Bodrum taş merdiveni).
## İsteğe bağlı olarak çatlaklardan sızan soluk Boşluk sisi çizer (oyuncunun gözünü doğal çeker).

signal triggered(stairs: HouseStairs)

const FONT_MAIN: Font = preload("res://Assets/Font/Evil Empire.otf")

var target_position: Vector2 = Vector2.ZERO
var target_floor_label: String = ""
var seeping_hollow_mist: bool = false
var trigger_size: Vector2 = Vector2(22, 18)

var _t: float = 0.0
var _cooldown: float = 0.0
var _wait_up_release: bool = false


func configure(dest: Vector2, floor_label: String, mist: bool = false, size_rect: Vector2 = Vector2(22, 18)) -> void:
	target_position = dest
	target_floor_label = floor_label
	seeping_hollow_mist = mist
	trigger_size = size_rect


func _ready() -> void:
	collision_layer = 1
	collision_mask = 2
	z_index = -1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = trigger_size
	cs.shape = rect
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
	if _wait_up_release and not Input.is_action_pressed("move_up"):
		_wait_up_release = false
	if seeping_hollow_mist:
		_t += delta
		queue_redraw()


func start_cooldown(sec: float = 0.65, require_up_release: bool = false) -> void:
	_cooldown = maxf(_cooldown, sec)
	if require_up_release:
		_wait_up_release = true


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0 or _wait_up_release or not (body is Player):
		return
	triggered.emit(self)


func interact(player: Node) -> void:
	if _cooldown > 0.0 or not (player is Player):
		return
	triggered.emit(self)


func _draw() -> void:
	if not seeping_hollow_mist:
		return
	var pulse: float = 0.82 + 0.18 * sin(_t * 3.0)
	# Bodrum kapağından sızan yumuşak camgöbeği ışık
	var r: float = 28.0 * pulse
	draw_texture_rect(HouseProp.get_soft_glow_texture(), Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(0.25, 0.88, 0.98, 0.36 * pulse))
	for i: int in 4:
		var phase: float = fmod(_t * 0.65 + float(i) * 0.25, 1.0)
		var px: float = sin(_t * 1.8 + float(i) * 2.1) * 7.0
		var py: float = 4.0 - phase * 22.0
		var a: float = sin(phase * PI) * 0.55
		draw_rect(Rect2(px - 1.0, py - 1.0, 2.0, 2.0), Color(0.6, 0.96, 1.0, a))
	# Crisp floating wayfinding label above the basement trapdoor
	if target_floor_label != "":
		var bob: float = roundf(sin(_t * 4.5) * 1.8)
		var txt: String = target_floor_label
		var tw: float = FONT_MAIN.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var p: Vector2 = Vector2(roundf(-tw * 0.5), -16.0 + bob)
		var out: Color = Color(0.02, 0.03, 0.05, 0.92)
		var col: Color = Color(0.62, 0.96, 1.0, 0.86 + 0.14 * sin(_t * 5.0))
		draw_string(FONT_MAIN, p + Vector2(-1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, out)
		draw_string(FONT_MAIN, p + Vector2(1, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, out)
		draw_string(FONT_MAIN, p + Vector2(0, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, out)
		draw_string(FONT_MAIN, p + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, out)
		draw_string(FONT_MAIN, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, col)
		var ty: float = -12.0 + bob
		var tri: PackedVector2Array = PackedVector2Array([
			Vector2(-2.5, ty), Vector2(2.5, ty), Vector2(0.0, ty + 3.0)
		])
		draw_colored_polygon(tri, col)
