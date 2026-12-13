class_name HollowHuskSkill
extends SkillBase
## Yaşlı Büyücü İkincil Hollow Yeteneği (RMB / Q): RUH KABUĞU (Hollow Husk)
## Büyücü olduğu yerde titreyen, soluk bir ruh kabuğu bırakır (stamina harcar).
## Yakındaki Hollow'ları (StillWitness kalkanı dahil!) kendine çeker — SmilingCajoler hariç!

@export var husk_duration: float = 4.5
@export var husk_taunt_radius: float = 145.0
@export var stamina_cost: float = 14.0

var active_husk: HollowHusk = null


func _on_setup() -> void:
	cooldown = 3.5


func can_activate() -> bool:
	if not super.can_activate():
		return false
	if owner_player.has_enemies_nearby() and owner_player.get_stamina() < stamina_cost:
		return false
	return true


func _execute() -> bool:
	var world: Node = owner_player.get_world_container()
	if world == null:
		return false
	if not owner_player.spend_stamina(stamina_cost):
		return false
	_clear_husk()
	owner_player.play_cast_animation()

	var husk: HollowHusk = HollowHusk.new()
	husk.duration = husk_duration
	husk.taunt_radius = husk_taunt_radius
	husk.global_position = owner_player.global_position
	var dir_name: String = _facing_to_name(owner_player.facing)
	var x_off: float = float(Player.MAGE_X_OFFSET.get(dir_name, 0.0))
	var pose_frame: int = owner_player.mage_sprite.frame if owner_player.mage_sprite != null else 0
	husk.setup(dir_name, x_off, pose_frame)
	husk.expired.connect(_on_husk_expired)
	world.add_child(husk)
	active_husk = husk

	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.16)
	return true


func _on_husk_expired(husk: HollowHusk) -> void:
	if active_husk == husk:
		active_husk = null
		state_changed.emit()


func _clear_husk() -> void:
	if active_husk != null and is_instance_valid(active_husk):
		active_husk.queue_free()
	active_husk = null


func _on_reset() -> void:
	_clear_husk()


func get_hud_label() -> String:
	if active_husk != null and is_instance_valid(active_husk):
		return "[RMB/Q] Hollow Husk: ACTIVE"
	if _cooldown_timer > 0.0:
		return "[RMB/Q] Hollow Husk (%.1fs)" % _cooldown_timer
	return "[RMB/Q] Hollow Husk"


func _facing_to_name(dir: Vector2) -> String:
	if absf(dir.x) > absf(dir.y):
		return "right" if dir.x > 0.0 else "left"
	return "up" if dir.y < 0.0 else "down"


class HollowHusk extends Node2D:
	signal expired(husk: HollowHusk)

	const MAGE_FRAMES: SpriteFrames = preload("res://Assets/Animations/mage_frames.tres")
	const GHOST_SHADER: String = """
shader_type canvas_item;
uniform float brightness = 1.05;
uniform float alpha = 0.62;
uniform float flash = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114)) * brightness;
	vec3 ghost = vec3(g * 0.92, g * 0.96, g * 1.04);
	vec3 rgb = mix(ghost, vec3(0.9, 0.96, 1.0), flash);
	COLOR = vec4(rgb, c.a * alpha);
}
"""

	var duration: float = 4.5
	var taunt_radius: float = 145.0
	var _timer: float = 0.0
	var _t: float = 0.0
	var _spawn_flash: float = 0.28
	var _sprite: AnimatedSprite2D = null
	var _material: ShaderMaterial = null

	func setup(p_facing_name: String, p_x_offset: float, p_frame: int) -> void:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = MAGE_FRAMES
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.offset = Vector2(p_x_offset, -15.0)
		_sprite.animation = "idle_" + p_facing_name
		_sprite.frame = p_frame
		_sprite.pause()
		var shader: Shader = Shader.new()
		shader.code = GHOST_SHADER
		_material = ShaderMaterial.new()
		_material.shader = shader
		_sprite.material = _material
		add_child(_sprite)

	func _ready() -> void:
		add_to_group("hollow_bait")
		_timer = duration

	func _process(delta: float) -> void:
		_t += delta
		_spawn_flash = maxf(_spawn_flash - delta, 0.0)
		_timer -= delta
		if _timer <= 0.0:
			_shatter()
			return
		var fade_out: float = clampf(_timer / 0.6, 0.0, 1.0)
		if _material != null:
			_material.set_shader_parameter("alpha", (0.56 + 0.10 * sin(_t * 6.0)) * fade_out)
			_material.set_shader_parameter("brightness", 1.02 + 0.08 * sin(_t * 5.0))
			_material.set_shader_parameter("flash", clampf(_spawn_flash / 0.28, 0.0, 1.0) * 0.75)
		if _sprite != null:
			_sprite.position = Vector2(sin(_t * 19.0) * 0.6, -1.5 + sin(_t * 4.5) * 1.3)
		queue_redraw()

	func _shatter() -> void:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -12), Color(0.75, 0.84, 0.92), 6)
		remove_from_group("hollow_bait")
		expired.emit(self)
		queue_free()

	func _draw() -> void:
		var pulse: float = 0.65 + 0.35 * sin(_t * 7.5)
		var fade_out: float = clampf(_timer / 0.6, 0.0, 1.0)
		draw_arc(Vector2(0, -3), 12.0 + sin(_t * 6.0) * 1.8, 0.0, TAU, 20, Color(0.72, 0.80, 0.88, 0.36 * pulse * fade_out), 1.0)
		draw_rect(Rect2(-6, -2, 12, 3), Color(0, 0, 0, 0.22 * fade_out))
		for i: int in 3:
			var ph: float = fmod(_t * 0.75 + float(i) / 3.0, 1.0)
			var wx: float = sin(_t * 3.5 + float(i) * 2.1) * 5.0
			var wy: float = -4.0 - ph * 22.0
			draw_rect(Rect2(wx - 0.5, wy - 0.5, 1.5, 1.5), Color(0.78, 0.86, 0.94, (1.0 - ph) * 0.45 * fade_out))
