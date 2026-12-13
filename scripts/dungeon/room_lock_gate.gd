class_name RoomLockGate
extends StaticBody2D
## Oda kilidi kapısı (Enter the Gungeon tarzı): Oyuncu düşmanlı bir odaya girince
## koridor ağızlarını demir parmaklık (Metal Portcullis) ile mühürler, tüm düşmanlar ölünce açılır.
## Opsiyonel olarak (ör. post-boss Tüccar kısayolu) magic_barrier = true ile büyülü bariyer kullanabilir.

const DOORS_TEX: Texture2D = preload("res://Assets/Tiles/doors_lever_chest_animation.png")
const BARRIER_SHADER: Shader = preload("res://shaders/magic_barrier.gdshader")
const SFX_DISSOLVE: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

var gate_size: Vector2 = Vector2(48, 16)
var is_boss_gate: bool = false
var use_magic_barrier: bool = false

var _t: float = 0.0
var _frame_f: float = 4.0
var _unlocking: bool = false
var _alpha: float = 1.0
var _col: CollisionShape2D = null
var _barrier_rect: ColorRect = null
var _barrier_mat: ShaderMaterial = null


func configure(p_size: Vector2, boss: bool = false, magic_barrier: bool = false) -> void:
	gate_size = p_size
	is_boss_gate = boss
	use_magic_barrier = magic_barrier


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 1
	collision_mask = 0
	z_index = 1

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = gate_size
	_col.shape = rect
	add_child(_col)

	if use_magic_barrier:
		_barrier_rect = ColorRect.new()
		_barrier_rect.name = "MagicBarrierShader"
		_barrier_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_barrier_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_barrier_rect.position = -gate_size * 0.5
		_barrier_rect.size = gate_size
		_barrier_mat = ShaderMaterial.new()
		_barrier_mat.shader = BARRIER_SHADER
		_barrier_mat.set_shader_parameter("rect_size", gate_size)
		_barrier_mat.set_shader_parameter("dissolve", 0.0)
		_barrier_mat.set_shader_parameter("hit_flash", 0.0)
		_barrier_mat.set_shader_parameter("seed_offset", fmod(absf(position.x * 0.17 + position.y * 0.31), 50.0))
		_barrier_rect.material = _barrier_mat
		add_child(_barrier_rect)
	else:
		# 5 kareli demir parmaklık inişi (kare 4 -> 0)
		_frame_f = 4.0
		var tw: Tween = create_tween()
		tw.tween_property(self, "_frame_f", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_on_slam_impact)


func _on_slam_impact() -> void:
	if not is_inside_tree():
		return
	var spark_col: Color = Color(1.0, 0.45, 0.45) if is_boss_gate else Color(0.75, 0.82, 0.92)
	HitSparks.spawn(get_parent(), global_position, spark_col, 5)


func _process(delta: float) -> void:
	_t += delta
	if not use_magic_barrier:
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
	if use_magic_barrier and _barrier_mat != null:
		Sfx.play_at(self, global_position, SFX_DISSOLVE, -3.5, 0.06, 1.05)
		var tw_b: Tween = create_tween()
		tw_b.tween_method(
			func(v: float) -> void:
				if _barrier_mat != null:
					_barrier_mat.set_shader_parameter("dissolve", v),
			0.0,
			1.0,
			0.65
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_b.tween_callback(queue_free)
		return
	# Demir parmaklıkların yukarı kalkması (kare 0 -> 4)
	var tw: Tween = create_tween()
	tw.tween_property(self, "_frame_f", 4.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_alpha", 0.0, 0.08)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if use_magic_barrier:
		return
	var f_idx: int = clampi(roundi(_frame_f), 0, 4)
	var src_h: float = 22.0 if f_idx == 0 else 18.0
	var src_reg: Rect2 = Rect2(73.0, float(f_idx * 48 + 19), 15.0, src_h)

	var horizontal: bool = gate_size.x >= gate_size.y
	var pulse: float = 0.75 + 0.25 * sin(_t * 5.0)
	var seal_col: Color = Color(0.95, 0.25, 0.30, 0.55 * pulse * _alpha) if is_boss_gate else Color(0.38, 0.88, 0.95, 0.38 * pulse * _alpha)
	var iron_post: Color = Color(0.14, 0.15, 0.20, 0.96 * _alpha)
	var iron_rim: Color = Color(0.34, 0.37, 0.46, 0.92 * _alpha)
	var bar_mod: Color = Color(1.0, 0.82, 0.84, _alpha) if is_boss_gate else Color(0.94, 0.97, 1.0, _alpha)

	if horizontal:
		# Zemin eşik plakası + hafif mühür parıltısı
		draw_rect(Rect2(-24.0, -3.0, 48.0, 8.0), Color(0.08, 0.09, 0.12, 0.72 * _alpha))
		draw_line(Vector2(-22.0, 2.0), Vector2(22.0, 2.0), seal_col, 1.5)
		# 3 yan yana demir parmaklık paneli (-24..+24)
		for i: int in 3:
			var x0: float = -24.0 + float(i) * 16.0
			draw_texture_rect_region(DOORS_TEX, Rect2(x0, -17.0, 16.0, src_h), src_reg, bar_mod)
		# Üst demir lento ve yan direkler
		draw_rect(Rect2(-25.0, -19.0, 50.0, 3.0), iron_post)
		draw_line(Vector2(-25.0, -19.0), Vector2(25.0, -19.0), iron_rim, 1.0)
		draw_rect(Rect2(-25.0, -19.0, 3.0, 25.0), iron_post)
		draw_rect(Rect2(22.0, -19.0, 3.0, 25.0), iron_post)
		draw_line(Vector2(-24.0, -18.0), Vector2(-24.0, 5.0), iron_rim, 1.0)
		draw_line(Vector2(23.0, -18.0), Vector2(23.0, 5.0), iron_rim, 1.0)
	else:
		# Dikey eşik oluğu + hafif mühür parıltısı
		draw_rect(Rect2(-5.0, -24.0, 10.0, 48.0), Color(0.08, 0.09, 0.12, 0.72 * _alpha))
		draw_line(Vector2(0.0, -22.0), Vector2(0.0, 22.0), seal_col, 1.5)
		# Üst direk + 3/4 bakışla yukarıdan aşağı 3 dikey demir parmaklık paneli + alt direk
		draw_rect(Rect2(-8.0, -26.0, 16.0, 4.0), iron_post)
		draw_line(Vector2(-8.0, -26.0), Vector2(8.0, -26.0), iron_rim, 1.0)
		for i: int in 3:
			var yc: float = -16.0 + float(i) * 16.0
			draw_texture_rect_region(DOORS_TEX, Rect2(-8.0, yc - 14.0, 16.0, src_h), src_reg, bar_mod)
		draw_rect(Rect2(-8.0, 21.0, 16.0, 4.0), iron_post)
		draw_line(Vector2(-8.0, 21.0), Vector2(8.0, 21.0), iron_rim, 1.0)
