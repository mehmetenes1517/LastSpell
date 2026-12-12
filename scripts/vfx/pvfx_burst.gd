class_name PvfxBurst
extends Node2D
## PVFX ızgara (grid) tabanlı piksel-art efekt oynatıcı (tek atımlık veya takip eden döngüsel aura).

const TEX_BERSERK: Texture2D = preload("res://Assets/VFX/pvfx/berserk.png")
const TEX_BLOOD_NOVA: Texture2D = preload("res://Assets/VFX/pvfx/blood-nova.png")
const TEX_BLOOD_SLASH: Texture2D = preload("res://Assets/VFX/pvfx/blood-slash.png")
const TEX_BOSS_ROAR: Texture2D = preload("res://Assets/VFX/pvfx/boss-roar-wave.png")
const TEX_COMBO_FLASH: Texture2D = preload("res://Assets/VFX/pvfx/combo-flash.png")
const TEX_DANGER_EXCLAIM: Texture2D = preload("res://Assets/VFX/pvfx/danger-exclamation.png")
const TEX_FROST_EXPLOSION: Texture2D = preload("res://Assets/VFX/pvfx/frost-explosion.png")
const TEX_GRAPPLE_SNAP: Texture2D = preload("res://Assets/VFX/pvfx/grapple-snap.png")
const TEX_SPIN_SLASH: Texture2D = preload("res://Assets/VFX/pvfx/spin-slash.png")

var sheet: Texture2D
var frame_size: Vector2 = Vector2(48, 48)
var pivot: Vector2 = Vector2(24, 24)
var frame_count: int = 1
var fps: float = 24.0
var looping: bool = false
var scale_mult: float = 1.0
var tint: Color = Color.WHITE

var _age: float = 0.0
var _cols: int = 1


static func spawn(
	parent: Node,
	world_pos: Vector2,
	p_sheet: Texture2D,
	p_frame_size: Vector2,
	p_pivot: Vector2,
	p_frame_count: int,
	p_fps: float = 26.0,
	p_scale: float = 1.0,
	p_tint: Color = Color.WHITE,
	p_rot: float = 0.0,
	p_z: int = 26
) -> PvfxBurst:
	if parent == null or p_sheet == null:
		return null
	var fx: PvfxBurst = PvfxBurst.new()
	fx.sheet = p_sheet
	fx.frame_size = p_frame_size
	fx.pivot = p_pivot
	fx.frame_count = maxi(p_frame_count, 1)
	fx.fps = maxf(p_fps, 1.0)
	fx.scale_mult = p_scale
	fx.tint = p_tint
	fx.rotation = p_rot
	fx.z_index = p_z
	fx.global_position = world_pos
	parent.add_child(fx)
	fx.reset_physics_interpolation()
	return fx


static func spawn_blood_slash(parent: Node, world_pos: Vector2, dir: Vector2, p_scale: float = 0.72) -> PvfxBurst:
	return spawn(parent, world_pos, TEX_BLOOD_SLASH, Vector2(80, 80), Vector2(40, 42), 15, 32.0, p_scale, Color(1.0, 0.92, 0.92, 0.95), dir.angle(), 27)


static func spawn_blood_nova(parent: Node, world_pos: Vector2, p_scale: float = 0.78) -> PvfxBurst:
	return spawn(parent, world_pos, TEX_BLOOD_NOVA, Vector2(96, 96), Vector2(48, 48), 16, 30.0, p_scale, Color(1.0, 0.94, 0.94, 0.95), 0.0, 27)


static func spawn_spin_slash(parent: Node, world_pos: Vector2, p_scale: float = 0.85) -> PvfxBurst:
	return spawn(parent, world_pos, TEX_SPIN_SLASH, Vector2(120, 72), Vector2(60, 34), 14, 30.0, p_scale, Color(1.0, 0.85, 0.85, 0.92), 0.0, 26)


static func spawn_boss_roar(parent: Node, world_pos: Vector2, p_scale: float = 1.15, p_tint: Color = Color(0.92, 0.98, 1.0, 0.95)) -> PvfxBurst:
	return spawn(parent, world_pos, TEX_BOSS_ROAR, Vector2(128, 104), Vector2(64, 58), 15, 22.0, p_scale, p_tint, 0.0, 28)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet != null and frame_size.x > 0.0:
		_cols = maxi(1, int(floor(float(sheet.get_width()) / frame_size.x)))


func _process(delta: float) -> void:
	_age += delta
	var idx: int = int(floor(_age * fps))
	if not looping and idx >= frame_count:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if sheet == null or frame_count <= 0:
		return
	var idx: int = int(floor(_age * fps))
	if looping:
		idx = idx % frame_count
	else:
		idx = clampi(idx, 0, frame_count - 1)
	var col: int = idx % _cols
	var row: int = idx / _cols
	var src: Rect2 = Rect2(float(col) * frame_size.x, float(row) * frame_size.y, frame_size.x, frame_size.y)
	var dst_pos: Vector2 = -pivot * scale_mult
	var dst_sz: Vector2 = frame_size * scale_mult
	draw_texture_rect_region(sheet, Rect2(dst_pos, dst_sz), src, tint)
