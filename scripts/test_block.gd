@tool
class_name TestBlock
extends StaticBody2D
## Zindan blokları: Assets/Tiles görselleriyle çizilir (sandıklar Objects.png, sütunlar walls_floor.png).
## WALL: duvar | MAGIC_BARRIER: büyüyle açılır | CRATE: savaşçı veya Ruh Bağı ile kırılır | SIGN: E ile etkileşim

enum Kind { WALL, MAGIC_BARRIER, CRATE, SIGN }

@export var kind: Kind = Kind.WALL:
	set(value):
		kind = value
		_sync_barrier_visual()
		queue_redraw()
@export var size: Vector2 = Vector2(16, 16):
	set(value):
		size = value
		_update_shape()
		_sync_barrier_visual()
		queue_redraw()
@export_multiline var message: String = "Greetings, old wizard."
@export var dissolve_duration: float = 0.95

const BARRIER_SHADER: Shader = preload("res://shaders/magic_barrier.gdshader")
const SFX_BARRIER_DISSOLVE: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

var _hit_flash: float = 0.0
var _dissolving: bool = false
var _barrier_rect: ColorRect = null
var _barrier_mat: ShaderMaterial = null


func _ready() -> void:
	_update_shape()
	_sync_barrier_visual()
	if kind == Kind.CRATE and not is_in_group("breakable_crates"):
		add_to_group("breakable_crates")


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		if _barrier_mat != null:
			_barrier_mat.set_shader_parameter("hit_flash", clampf(_hit_flash / 0.15, 0.0, 1.0))
		else:
			queue_redraw()


func is_dissolving() -> bool:
	return _dissolving


func _sync_barrier_visual() -> void:
	if kind != Kind.MAGIC_BARRIER:
		if _barrier_rect != null and is_instance_valid(_barrier_rect):
			_barrier_rect.visible = false
		return
	if _barrier_rect == null or not is_instance_valid(_barrier_rect):
		_barrier_rect = ColorRect.new()
		_barrier_rect.name = "MagicBarrierShader"
		_barrier_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_barrier_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_barrier_mat = ShaderMaterial.new()
		_barrier_mat.shader = BARRIER_SHADER
		var seed_val: float = fmod(absf(position.x * 0.17 + position.y * 0.31), 50.0)
		_barrier_mat.set_shader_parameter("seed_offset", seed_val)
		_barrier_mat.set_shader_parameter("dissolve", 0.0)
		_barrier_mat.set_shader_parameter("hit_flash", 0.0)
		_barrier_rect.material = _barrier_mat
		add_child(_barrier_rect)
	_barrier_rect.visible = true
	_barrier_rect.position = Vector2(-size.x * 0.5, -size.y)
	_barrier_rect.size = size
	if _barrier_mat != null:
		_barrier_mat.set_shader_parameter("rect_size", size)


func _update_shape() -> void:
	var cs: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		return
	var rect: RectangleShape2D = cs.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		cs.shape = rect
	rect.size = size
	# Orijin alt kenarda (Y-sort için ayak hizası)
	cs.position = Vector2(0, -size.y * 0.5)


func hit_by_spell(_spell: Node) -> void:
	if kind == Kind.MAGIC_BARRIER:
		_start_barrier_dissolve()
	elif kind == Kind.CRATE:
		_break_container()


func _start_barrier_dissolve() -> void:
	if _dissolving:
		return
	_dissolving = true
	collision_layer = 0
	var cs: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null:
		cs.set_deferred("disabled", true)
	var center: Vector2 = global_position + Vector2(0.0, -size.y * 0.5)
	Sfx.play_at(self, center, SFX_BARRIER_DISSOLVE, -3.5, 0.05, 1.25)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), center, Color(0.45, 0.92, 1.0), 8)
	_sync_barrier_visual()
	if _barrier_mat == null:
		queue_free()
		return
	var dur: float = maxf(dissolve_duration, 0.25)
	var tw: Tween = create_tween()
	tw.tween_method(
		func(v: float) -> void:
			if _barrier_mat != null:
				_barrier_mat.set_shader_parameter("dissolve", v),
		0.0, 1.0, dur
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		if get_parent() != null and is_inside_tree():
			HitSparks.spawn(get_parent(), center + Vector2(randf_range(-size.x * 0.25, size.x * 0.25), randf_range(-size.y * 0.25, size.y * 0.25)), Color(0.75, 0.98, 1.0), 5)
	).set_delay(dur * 0.42)
	tw.tween_callback(queue_free)


func hit_by_melee(_attacker: Node) -> void:
	if kind == Kind.CRATE:
		_break_container()
	elif kind == Kind.MAGIC_BARRIER and not _dissolving:
		_hit_flash = 0.15
		if _barrier_mat != null:
			_barrier_mat.set_shader_parameter("hit_flash", 1.0)


func take_skill_damage(_amount: int, _knockback: Vector2, _source: String = "skill", _attacker: Node = null) -> bool:
	if kind == Kind.CRATE:
		_break_container()
		return true
	return false


func _break_container() -> void:
	_drop_gold()
	if get_parent() != null:
		RelicPickup.try_spawn_from_breakable(get_parent(), global_position + Vector2(0, -6))
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -8), Color(0.85, 0.78, 0.55), 6)
	queue_free()


## Kırılan sandıktan altın saçılır
func _drop_gold() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	GoldCoin.burst(parent, global_position + Vector2(0, -6), randi_range(2, 4), 5)


func interact(_player: Node) -> void:
	if kind == Kind.SIGN:
		print("[Tabela] ", message)
		_hit_flash = 0.3
		var h: Node = get_tree().get_first_node_in_group("hud")
		if h != null and h.has_method("show_message"):
			h.show_message(message.replace("\n", " "), 3.0)


const OBJECTS_TEX: Texture2D = preload("res://Assets/Tiles/Objects.png")
const WALLS_TEX: Texture2D = preload("res://Assets/Tiles/walls_floor.png")
## Yalnızca sandıklar, fıçılar ve eski vazolar kırılabilir (Altın düşürür) — Dungeon_1/Objects.png
const CRATE_REGIONS: Array[Rect2] = [
	Rect2(55, 85, 19, 25),
	Rect2(82, 83, 13, 18),
	Rect2(96, 80, 17, 23),
	Rect2(112, 80, 16, 24),
	Rect2(135, 85, 19, 25),
	Rect2(162, 83, 13, 18),
	Rect2(190, 80, 18, 24),
	Rect2(207, 80, 16, 19),
	Rect2(226, 83, 11, 16),
	Rect2(244, 86, 9, 12),
	Rect2(257, 80, 14, 19),
	Rect2(274, 83, 11, 16),
	Rect2(292, 86, 9, 12),
]
## Dungeon_1/walls_floor.png: sütun üst taş şeridi (2,3 alt yarısı) ve koyu taş ön yüz (2,4)
const WALL_CAP_REGION: Rect2 = Rect2(32, 56, 16, 8)
const WALL_FACE_REGION: Rect2 = Rect2(32, 64, 16, 16)


func _crate_variant() -> int:
	# Konuma göre sabit seçim (editörde ve oyunda aynı görünsün)
	var h: int = absi(int(position.x) * 73856093 ^ int(position.y) * 19349663)
	return h % CRATE_REGIONS.size()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2(-size.x * 0.5, -size.y), size)
	var tint: Color = Color(1.6, 1.0, 1.0) if _hit_flash > 0.0 else Color.WHITE
	match kind:
		Kind.CRATE:
			var reg: Rect2 = CRATE_REGIONS[_crate_variant()]
			draw_rect(Rect2(-size.x * 0.5 - 1, -2, size.x + 2, 4), Color(0, 0, 0, 0.3))
			draw_texture_rect_region(OBJECTS_TEX, Rect2(Vector2(-reg.size.x * 0.5, -reg.size.y), reg.size), reg, tint)
		Kind.WALL:
			_draw_stone_wall(rect, tint)
		Kind.MAGIC_BARRIER:
			# Görsel efekt _barrier_rect üzerindeki shaders/magic_barrier.gdshader ile çizilir.
			pass
		Kind.SIGN:
			var wood: Color = Color(0.55, 0.38, 0.22) * tint
			draw_rect(Rect2(-1, -size.y, 2, size.y), Color(0.35, 0.24, 0.14))
			draw_rect(Rect2(rect.position, Vector2(size.x, size.y - 5)), wood)
			draw_rect(Rect2(rect.position, Vector2(size.x, size.y - 5)), Color(0.25, 0.16, 0.1), false, 1.0)
			draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(size.x - 6, 1)), Color(0.3, 0.2, 0.12))
			draw_rect(Rect2(rect.position + Vector2(3, 6), Vector2(size.x - 8, 1)), Color(0.3, 0.2, 0.12))


## Parke taşı duvar: üstte taş kenar, altında döşenmiş ön yüz
func _draw_stone_wall(rect: Rect2, tint: Color) -> void:
	draw_rect(Rect2(rect.position.x - 1, -2, rect.size.x + 2, 4), Color(0, 0, 0, 0.3))
	var cap_h: float = minf(WALL_CAP_REGION.size.y, rect.size.y)
	var x: float = rect.position.x
	while x < rect.end.x:
		var w: float = minf(TILE_W, rect.end.x - x)
		draw_texture_rect_region(WALLS_TEX, Rect2(x, rect.position.y, w, cap_h),
			Rect2(WALL_CAP_REGION.position, Vector2(w, cap_h)), tint)
		var y: float = rect.position.y + cap_h
		while y < rect.end.y:
			var h: float = minf(TILE_W, rect.end.y - y)
			draw_texture_rect_region(WALLS_TEX, Rect2(x, y, w, h),
				Rect2(WALL_FACE_REGION.position, Vector2(w, h)), tint)
			y += h
		x += w


const TILE_W: float = 16.0
