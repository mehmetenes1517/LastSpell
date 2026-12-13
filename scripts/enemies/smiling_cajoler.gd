class_name SmilingCajoler
extends Enemy
## Gülümseyen Ayartıcı (The Smiling Cajoler)
## En insansı olanı; beyaz göz bebekli karanlık göz çukurları ve kocaman karanlık bir gülümseme.
## Büyücünün bedenine koşar ve ona sıkıca sarılır; sarıldıkça hasar verir.
## Büyü işlemez: onu yalnızca Overn (savaşçı) öldürebilir. Overn'i çağırınca beden donar ve
## savunmasız kalır — Ayartıcı donmuş bedene de sarılır, zamanlama önemlidir.

const SFX_DETECT: AudioStream = preload("res://Assets/Animations/SUP_Eyes_Detect.wav")
const SFX_GRAB: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")

enum State { IDLE, RUSH, HUG, STAGGER }

@export_group("Sarılma")
@export var hug_damage: int = 1
@export var hug_tick: float = 1.0             ## sarılırken kaç saniyede bir hasar
@export var grab_distance: float = 10.0
@export var stagger_time: float = 0.7         ## Overn vurunca sarılma kopar, sersemler
## Sarılma karesinde büyücü karenin solunda: düşmanı bedenin bu kadar sağına yerleştir
const HUG_OFFSET: Vector2 = Vector2(5, 1)
const HUG_SPRITE_OFFSET_Y: float = -15.0      ## sarılma satırında ayaklar karenin en altında

var state: State = State.IDLE
var _state_timer: float = 0.0
var _hug_timer: float = 0.0
var _hug_anchor: Node2D
var _spell_ping: float = 0.0


func _enemy_ready() -> void:
	sfx_pitch = 1.35


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


## Hedef her zaman büyücünün bedeni (Overn dışarıdaysa donmuş beden)
func _anchor() -> Node2D:
	return _target.get_mage_anchor() if target_ok() else null


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	_spell_ping = maxf(_spell_ping - delta, 0.0)
	var anchor: Node2D = _anchor()
	var to_a: Vector2 = anchor.global_position - global_position if anchor != null else Vector2.ZERO
	var dist: float = to_a.length() if anchor != null else INF

	match state:
		State.IDLE:
			velocity = (home - global_position).limit_length(move_speed * 0.5) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			if anchor != null and dist < aggro_radius and can_see(anchor.global_position):
				Sfx.play_at(self, global_position, SFX_DETECT, -4.0, 0.06, 1.42)
				_set_state(State.RUSH)
		State.RUSH:
			if anchor == null or global_position.distance_to(home) > leash_radius * 1.5:
				_set_state(State.IDLE)
				return
			velocity = to_a.normalized() * move_speed
			face(to_a)
			if dist < grab_distance + 4.0:
				_start_hug(anchor)
		State.HUG:
			velocity = Vector2.ZERO
			# Beden değiştiyse (Overn çıktı / döndü) yeni bedene geç
			var current: Node2D = _anchor()
			if current == null:
				_release_hug()
				_set_state(State.IDLE)
				return
			if current != _hug_anchor:
				_hug_anchor = current
			global_position = _hug_anchor.global_position + HUG_OFFSET
			_hug_timer -= delta
			if _hug_timer <= 0.0:
				_hug_timer = hug_tick
				_target.take_damage(hug_damage, global_position, false, "GRAB")
		State.STAGGER:
			velocity = Vector2.ZERO   # sadece savrulma hareket ettirir
			if _state_timer <= 0.0:
				_set_state(State.RUSH)


func _start_hug(anchor: Node2D) -> void:
	_hug_anchor = anchor
	_hug_timer = 0.35   # ilk sıkış hemen
	_set_state(State.HUG)
	Sfx.play_at(self, global_position, SFX_GRAB, -4.5, 0.05, 1.3)
	_target.set_held(self)
	global_position = anchor.global_position + HUG_OFFSET
	reset_physics_interpolation()


func _release_hug() -> void:
	if target_ok() and _target.held_by == self:
		_target.set_held(null)
	_hug_anchor = null


func _custom_animation() -> String:
	return "hug" if state == State.HUG else ""


func _update_visuals() -> void:
	super._update_visuals()
	sprite.offset.y = HUG_SPRITE_OFFSET_Y if state == State.HUG else base_sprite_offset.y


func _sprite_modulate() -> Color:
	# Büyü işlemediğini göster: soluk mavi parıltı
	return Color(0.75, 0.85, 1.3) if _spell_ping > 0.0 else Color.WHITE


## Büyü işlemez; sadece Overn'in vuruşu
func _filter_damage(amount: int, source: String, _hit_dir: Vector2, _attacker: Node) -> int:
	if source == "spell":
		_spell_ping = 0.25
		return -1
	return amount


func _on_hurt() -> void:
	_release_hug()
	_set_state(State.STAGGER, stagger_time)


func _on_death() -> void:
	_release_hug()


func _on_reset() -> void:
	_release_hug()
	_set_state(State.IDLE)


func _exit_tree() -> void:
	_release_hug()
