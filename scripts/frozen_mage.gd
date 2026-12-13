class_name FrozenMage
extends Node2D
## Savaşçı ruhu bedenden çıktığında geride kalan, olduğu yerde donmuş büyücü bedeni.
## - Yozlaşma %50'yi geçince bağ kızıl-mor yozlaşmış şeride (wizard_overn_bond_corrupted_32x8.png) döner.
## - Düşmanlar donmuş bedene yaklaştığında beden titrer, kalp atışı hızlanır ve ünlem uyarısı çıkar!

const MAGE_FRAMES: SpriteFrames = preload("res://Assets/Animations/mage_frames.tres")
const SFX_HEARTBEAT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")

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
var danger_intensity: float = 0.0

var _material: ShaderMaterial
var _sprite: AnimatedSprite2D
var _t: float = 0.0
var _freeze_flash: float = 0.35
var _hurt_flash: float = 0.0
var _heartbeat_timer: float = 0.0
var _alert_timer: float = 0.0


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


func trigger_hurt_flash() -> void:
	_hurt_flash = 1.0


func _process(delta: float) -> void:
	_t += delta
	_freeze_flash = maxf(_freeze_flash - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - delta * 3.2, 0.0)
	_update_danger(delta)
	if _material != null:
		# Donma anında beyaz parlama, ardından renk hızla çekilip griye döner
		var k: float = clampf(1.0 - _freeze_flash / 0.35, 0.0, 1.0)
		_material.set_shader_parameter("amount", k)
		_material.set_shader_parameter("flash", maxf(_freeze_flash / 0.35 * 0.8, _hurt_flash * 0.65))
		_material.set_shader_parameter("brightness", 0.82 + 0.04 * sin(_t * 3.0))
	if _sprite != null:
		_sprite.modulate = Color.WHITE.lerp(Color(1.0, 0.32, 0.34), _hurt_flash)
		if danger_intensity > 0.15 or _hurt_flash > 0.1:
			var j: float = maxf(danger_intensity * 1.4, _hurt_flash * 2.2)
			_sprite.position = Vector2(randf_range(-j, j), randf_range(-j * 0.5, j * 0.5))
		else:
			_sprite.position = Vector2.ZERO
	queue_redraw()


func _update_danger(delta: float) -> void:
	var best_d: float = 0.0
	var p: Player = link_target as Player
	if p != null and is_instance_valid(p) and p.held_by != null and is_instance_valid(p.held_by):
		best_d = 1.0
	else:
		var tree: SceneTree = get_tree()
		if tree != null:
			for n: Node in tree.get_nodes_in_group("enemy"):
				var e: Node2D = n as Node2D
				if e == null or not is_instance_valid(e):
					continue
				if e.has_method("is_alive") and not e.is_alive():
					continue
				var dist: float = global_position.distance_to(e.global_position)
				if dist < 58.0:
					best_d = maxf(best_d, clampf(1.0 - (dist - 16.0) / 42.0, 0.25, 1.0))
	danger_intensity = lerpf(danger_intensity, best_d, 1.0 - exp(-10.0 * delta))

	if danger_intensity > 0.25:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			var interval: float = lerpf(0.62, 0.28, danger_intensity)
			_heartbeat_timer = interval
			var vol: float = lerpf(-12.0, -3.5, danger_intensity)
			Sfx.play_at(self, global_position, SFX_HEARTBEAT, vol, 0.02, 0.42)
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			_alert_timer = 0.65
			PvfxBurst.spawn(
				get_parent(),
				global_position + Vector2(0, -30),
				PvfxBurst.TEX_DANGER_EXCLAIM,
				Vector2(48, 48),
				Vector2(24, 28),
				12,
				22.0,
				0.55,
				Color(1.0, 0.85, 0.85, 0.95),
				0.0,
				28
			)
	else:
		_heartbeat_timer = 0.0
		_alert_timer = 0.0


func _draw() -> void:
	# Gölge
	draw_rect(Rect2(-6, -2, 12, 4), Color(0, 0, 0, 0.25))
	# Ayak altında soğuk hale (tehlikede kızarır; Unbroken Vessel kalkanı aktifken altın-camgöbeği parlar)
	var r: float = 9.0 + sin(_t * 3.0) * 0.8
	var ring_col: Color = Color(0.75, 0.75, 0.78, 0.35).lerp(Color(1.0, 0.2, 0.25, 0.85), danger_intensity)
	draw_arc(Vector2(0, -1), r, 0.0, TAU, 24, ring_col, 1.0 + danger_intensity * 1.2)
	if link_target is Player and (link_target as Player).is_vessel_shielded():
		var pulse: float = 0.7 + 0.3 * sin(_t * 14.0)
		draw_arc(Vector2(0, -14), 14.0 + pulse * 1.2, 0.0, TAU, 28, Color(1.0, 0.9, 0.55, 0.78 * pulse), 1.6)
		draw_arc(Vector2(0, -14), 11.5, 0.0, TAU, 24, Color(0.55, 0.96, 1.0, 0.45 * pulse), 1.0)
	# Menzil sınırı (savaşçı sınıra yaklaştıkça belirginleşir)
	var tension: float = 0.0
	var corr_ratio: float = 0.0
	if link_target != null and is_instance_valid(link_target):
		tension = clampf((global_position.distance_to(link_target.global_position) / max_range - 0.6) / 0.4, 0.0, 1.0)
		if link_target is Player:
			var p: Player = link_target as Player
			corr_ratio = clampf(p.darkness / maxf(p.darkness_max, 1.0), 0.0, 1.0)
	if tension > 0.0:
		var lim_col: Color = Color(0.7, 0.45, 1.0, 0.35 * tension).lerp(Color(1.0, 0.2, 0.25, 0.55 * tension), corr_ratio)
		draw_arc(Vector2(0, -14), max_range + 24.0, 0.0, TAU, 96, lim_col, 1.0)
	# Ruh bağı: %50+ Yozlaşmada alevli kızıl-mor şeride döner!
	if link_target == null or not is_instance_valid(link_target):
		return
	var from: Vector2 = Vector2(0, -12)
	var to: Vector2 = to_local(link_target.global_position) + Vector2(0, -12)
	var length: float = from.distance_to(to)
	if length < 12.0:
		return
	var t_norm: float = clampf(length / max_range, 0.0, 1.0)
	var is_corrupted: bool = corr_ratio >= 0.5
	var bond_tex: Texture2D = ChainDrawer.WIZARD_OVERN_BOND_CORRUPTED if is_corrupted else ChainDrawer.WIZARD_OVERN_BOND
	var thick: float = lerpf(7.5, 10.5, corr_ratio) if is_corrupted else 7.5
	var wave: float = (2.8 + corr_ratio * 2.0) if is_corrupted else 2.2 * (1.0 - t_norm * 0.6)
	var col: Color = Color(1.0, 1.0, 1.0, lerpf(0.78, 1.0, maxf(t_norm, corr_ratio)))
	ChainDrawer.draw_chain(self, bond_tex, from, to, col, 22.0, thick, wave, _t * (8.0 if is_corrupted else 4.5))
