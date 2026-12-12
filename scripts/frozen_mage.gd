class_name FrozenMage
extends Node2D
## Savaşçı ruhu bedenden çıktığında geride kalan, olduğu yerde donmuş büyücü bedeni.
## Savaşçı geri dönene (Space/Shift) kadar burada bekler; savaşçıya ruh bağıyla bağlıdır.

const MAGE_FRAMES: SpriteFrames = preload("res://Assets/Animations/mage_frames.tres")
## Donmuş beden gri (renksiz) görünür
const GRAYSCALE_SHADER: String = "
shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float brightness = 0.85;
uniform float flash = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)) * brightness;
	vec3 rgb = mix(c.rgb, vec3(g), amount);
	COLOR = vec4(mix(rgb, vec3(1.0), flash), c.a);
}
"

## Ruh bağının çizileceği hedef (savaşçı)
var link_target: Node2D
## Savaşçının bedenden uzaklaşabileceği en fazla mesafe (bağ gerginliğini göstermek için)
var max_range: float = 140.0

var _material: ShaderMaterial

var _sprite: AnimatedSprite2D
var _t: float = 0.0
var _freeze_flash: float = 0.35


## facing_name: "down" / "up" / "left" / "right", x_offset: yön başına sprite hizası
func setup(facing_name: String, x_offset: float, frame: int) -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = MAGE_FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(x_offset, -15)
	_sprite.animation = "idle_" + facing_name
	_sprite.frame = frame
	_sprite.pause()   # Olduğu karede donsun
	var shader: Shader = Shader.new()
	shader.code = GRAYSCALE_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_sprite.material = _material
	add_child(_sprite)


## Gülümseyen Ayartıcı bedene sarılınca beden onun animasyonunda çizilir
func set_body_hidden(is_hidden: bool) -> void:
	if _sprite != null:
		_sprite.visible = not is_hidden


func _process(delta: float) -> void:
	_t += delta
	_freeze_flash = maxf(_freeze_flash - delta, 0.0)
	if _material != null:
		# Donma anında beyaz parlama, ardından renk hızla çekilip griye döner
		var k: float = clampf(1.0 - _freeze_flash / 0.35, 0.0, 1.0)
		_material.set_shader_parameter("amount", k)
		_material.set_shader_parameter("flash", _freeze_flash / 0.35 * 0.8)
		_material.set_shader_parameter("brightness", 0.82 + 0.04 * sin(_t * 3.0))
	queue_redraw()


func _draw() -> void:
	# Gölge
	draw_rect(Rect2(-6, -2, 12, 4), Color(0, 0, 0, 0.25))
	# Ayak altında soğuk hale
	var r: float = 9.0 + sin(_t * 3.0) * 0.8
	draw_arc(Vector2(0, -1), r, 0.0, TAU, 24, Color(0.75, 0.75, 0.78, 0.35), 1.0)
	# Menzil sınırı (savaşçı sınıra yaklaştıkça belirginleşir)
	var tension: float = 0.0
	if link_target != null and is_instance_valid(link_target):
		tension = clampf((global_position.distance_to(link_target.global_position) / max_range - 0.6) / 0.4, 0.0, 1.0)
	if tension > 0.0:
		draw_arc(Vector2.ZERO, max_range, 0.0, TAU, 96, Color(0.7, 0.45, 1.0, 0.35 * tension), 1.0)
	# Ruh bağı: bedenden savaşçıya kesik kesik akan çizgi
	if link_target == null or not is_instance_valid(link_target):
		return
	var from: Vector2 = Vector2(0, -12)
	var to: Vector2 = to_local(link_target.global_position) + Vector2(0, -12)
	var length: float = from.distance_to(to)
	if length < 12.0:
		return
	var dir: Vector2 = (to - from) / length
	const DASH: float = 4.0
	const GAP: float = 4.0
	var phase: float = fmod(_t * 24.0, DASH + GAP)
	var d: float = phase - (DASH + GAP)
	while d < length:
		var a: float = maxf(d, 0.0)
		var b: float = minf(d + DASH, length)
		if b > a:
			# Sınıra yaklaştıkça bağ gerilir: mor -> kırmızı, daha parlak
			var t: float = clampf(length / max_range, 0.0, 1.0)
			var col: Color = Color(0.7, 0.45, 1.0).lerp(Color(1.0, 0.25, 0.3), t * t)
			col.a = lerpf(0.35, 0.8, t * t)
			draw_line(from + dir * a, from + dir * b, col, 1.0)
		d += DASH + GAP
