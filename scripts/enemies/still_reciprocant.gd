class_name StillReciprocant
extends Enemy
## Durağan Karşılıkçı (The Still Reciprocant)
## Üst üste iki çığlık atan kafa. Mesafeli durur; üst kafasını oyuncuya fırlatır,
## çarparsa oyuncuyu kendine çeker. Her atıştan sonra kafa yavaşça yeniden büyür.

const SFX_THROW: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_REGROW: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")

enum State { IDLE, POSITION, AIM, HEADLESS, REGROW, HURT }

@export_group("Saldırı")
@export var throw_range: float = 150.0
@export var preferred_distance: float = 95.0  ## bu mesafeyi korumaya çalışır
@export var aim_time: float = 0.5
@export var head_speed: float = 150.0
@export var headless_time: float = 2.6        ## kafasız bekleme
@export var regrow_time: float = 2.2          ## kafa yavaşça büyür

var state: State = State.IDLE
var _state_timer: float = 0.0
var _strafe_sign: float = 1.0
var _head_gone: bool = false


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


func _enemy_ready() -> void:
	sfx_pitch = 0.85
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	var to_p: Vector2 = to_target()
	var dist: float = to_p.length() if target_ok() else INF
	_jitter = 0.0

	match state:
		State.IDLE:
			velocity = (home - global_position).limit_length(move_speed * 0.6) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			if target_ok() and dist < aggro_radius and can_see(_target.global_position):
				_set_state(State.POSITION)
		State.POSITION:
			if should_give_up(dist):
				_set_state(State.IDLE)
				return
			face(to_p)
			var dir: Vector2 = to_p.normalized()
			if dist > preferred_distance + 20.0:
				velocity = dir * move_speed
			elif dist < preferred_distance - 25.0:
				velocity = -dir * move_speed
			else:
				# Mesafedeyken yavaşça yan yan kayar
				velocity = dir.orthogonal() * _strafe_sign * move_speed * 0.5
			if dist < throw_range and can_see(_target.global_position):
				_set_state(State.AIM, aim_time)
		State.AIM:
			velocity = Vector2.ZERO
			face(to_p)
			_jitter = 0.6
			if _state_timer <= 0.0:
				_throw_head()
				_set_state(State.HEADLESS, headless_time)
		State.HEADLESS:
			# Kafasızken uzak durmaya çalışır
			var away: Vector2 = -to_p.normalized() if target_ok() and dist < preferred_distance else Vector2.ZERO
			velocity = away * move_speed * 0.7
			if _state_timer <= 0.0:
				_set_state(State.REGROW, regrow_time)
				Sfx.play_at(self, global_position, SFX_REGROW, -9.0, 0.06, 0.78)
				sprite.play("regrow")
		State.REGROW:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_head_gone = false
				_strafe_sign = -_strafe_sign
				_set_state(State.POSITION)
		State.HURT:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				if _head_gone:
					_set_state(State.HEADLESS, 1.0)
				else:
					_set_state(State.POSITION)


func _throw_head() -> void:
	if not target_ok():
		return
	var head: ReciprocantHead = ReciprocantHead.new()
	var start: Vector2 = global_position + Vector2(0, -24)
	head.global_position = start
	head.direction = ((_target.global_position + Vector2(0, -10)) - start).normalized()
	head.speed = head_speed
	head.max_distance = throw_range + 20.0
	head.owner_enemy = self
	head.target = _target
	get_parent().add_child(head)
	_head_gone = true
	Sfx.play_at(self, global_position, SFX_THROW, -4.0, 0.06, 0.82)
	sprite.play("throw")


func _custom_animation() -> String:
	match state:
		State.AIM:
			return ""
		State.HEADLESS:
			return "throw" if sprite.animation == "throw" and sprite.is_playing() else "headless"
		State.REGROW:
			return "regrow"
		State.HURT:
			return "headless" if _head_gone else ""
	return ""


func _sprite_modulate() -> Color:
	return Color(1.3, 0.85, 0.85) if state == State.AIM else Color.WHITE


func _on_hurt() -> void:
	_set_state(State.HURT, 0.25)


func _on_reset() -> void:
	_head_gone = false
	_set_state(State.IDLE)
