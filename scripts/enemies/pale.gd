class_name PaleEnemy
extends Enemy
## Solgun Yalvaran (The Pale Supplicant)
## Kambur, başı yere eğik, alt yarısı sis. Sakinken göz çukurları karanlık;
## oyuncuyu fark edince beyaz göz bebekleri belirir ve hafifçe titremeye başlar.
## Uzun, sivri parmaklı kollarıyla önündeki alanı keser.

enum State { IDLE, CHASE, WINDUP, SLASH, RECOVER, HURT }

const SFX_DETECT: AudioStream = preload("res://Assets/Animations/SUP_Eyes_Detect.wav")
const SFX_SLASH: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_HIT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_DEATH: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SFX_LAMENT: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")

@export_group("Saldırı")
@export var attack_range: float = 30.0        ## bu mesafede kesmeye hazırlanır
@export var windup_time: float = 0.5
@export var slash_reach: float = 30.0         ## uzun kollar: kesme menzili
@export var slash_arc_deg: float = 140.0      ## önündeki kesme yayı
@export var slash_step: float = 90.0          ## keserken öne atılma hızı
@export var recover_time: float = 0.7
@export var slash_damage: int = 1

var state: State = State.IDLE
var _state_timer: float = 0.0
var _slash_dir: Vector2 = Vector2.DOWN
var _slash_fx: float = 0.0
var _aware: bool = false            ## göz bebekleri görünür mü
var _lament_timer: float = 0.0
var _eyes: Node2D


func _enemy_ready() -> void:
	use_default_sfx = false
	_lament_timer = randf_range(4.0, 10.0)
	# Göz bebekleri sprite'ın ÜSTÜNE çizilmeli -> ayrı bir çocuk node
	_eyes = Node2D.new()
	add_child(_eyes)
	_eyes.draw.connect(_draw_eyes)


func _set_state(s: State, duration: float = 0.0) -> void:
	state = s
	_state_timer = duration


func _enemy_process(delta: float) -> void:
	_state_timer -= delta
	_slash_fx = maxf(_slash_fx - delta, 0.0)
	var to_p: Vector2 = to_target()
	var dist: float = to_p.length() if target_ok() else INF

	match state:
		State.IDLE:
			velocity = (home - global_position).limit_length(move_speed * 0.6) if global_position.distance_to(home) > 4.0 else Vector2.ZERO
			_lament_timer -= delta
			if _lament_timer <= 0.0:
				_lament_timer = randf_range(8.0, 16.0)
				play_sfx(SFX_LAMENT, -14.0)
			if target_ok() and dist < aggro_radius and can_see(_target.global_position):
				_become_aware()
				_set_state(State.CHASE)
		State.CHASE:
			if should_give_up(dist):
				_aware = false
				_set_state(State.IDLE)
			elif dist < attack_range:
				_set_state(State.WINDUP, windup_time)
			else:
				velocity = to_p.normalized() * move_speed
				face(to_p)
		State.WINDUP:
			# Kollarını geri çeker: hafif geri süzülme + yoğun titreme (oyuncuya kaçma payı)
			velocity = -to_p.normalized() * 10.0 if target_ok() else Vector2.ZERO
			face(to_p)
			if _state_timer <= 0.0:
				_slash_dir = to_p.normalized() if target_ok() else facing_vec
				_do_slash()
				_set_state(State.SLASH, 0.14)
		State.SLASH:
			velocity = _slash_dir * slash_step
			if _state_timer <= 0.0:
				_set_state(State.RECOVER, recover_time)
		State.RECOVER:
			velocity = velocity.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			if _state_timer <= 0.0:
				_set_state(State.CHASE)
		State.HURT:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_set_state(State.CHASE)

	# Fark ettikten sonra sürekli hafif titreme; hazırlıkta daha güçlü
	if state == State.WINDUP:
		_jitter = 1.0
	elif _aware:
		_jitter = 0.35
	else:
		_jitter = 0.0


func _become_aware() -> void:
	if _aware:
		return
	_aware = true
	play_sfx(SFX_DETECT, -4.0)


func _do_slash() -> void:
	_slash_fx = 0.18
	play_sfx(SFX_SLASH, -2.0)
	if not target_ok():
		return
	var to_p: Vector2 = _target.global_position - global_position
	var half_arc: float = deg_to_rad(slash_arc_deg) * 0.5
	if to_p.length() <= slash_reach and absf(_slash_dir.angle_to(to_p)) <= half_arc:
		_target.take_damage(slash_damage, global_position)


func _sprite_modulate() -> Color:
	if state == State.WINDUP:
		return Color(1.4, 0.8, 0.8)
	return Color.WHITE


func _on_hurt() -> void:
	play_sfx(SFX_HIT, -3.0)
	_become_aware()
	# Vurulunca kesmesi bölünür
	_set_state(State.HURT, 0.25)


func _on_death() -> void:
	play_sfx(SFX_DEATH, -2.0)
	_aware = false
	_eyes.queue_redraw()


func _on_reset() -> void:
	_aware = false
	_set_state(State.IDLE)


func _update_visuals() -> void:
	super._update_visuals()
	_eyes.position = sprite.position
	_eyes.queue_redraw()


# Sakinken göz çukurları karanlık; fark edince ön yüzde iki beyaz göz bebeği
func _draw_eyes() -> void:
	if dead or not _aware or facing_name != "down":
		return
	# walk_down karelerinde baş 1 piksel aşağı yukarı iner: kare 0/1 -> y 5, kare 2/3 -> y 4
	var y: float = 5.0 if sprite.frame < 2 else 4.0
	var o: Vector2 = sprite.offset - Vector2(16, 16)
	var col: Color = Color(1, 1, 1, 0.95)
	_eyes.draw_rect(Rect2(o + Vector2(16, y), Vector2(1, 1)), col)
	_eyes.draw_rect(Rect2(o + Vector2(18, y), Vector2(1, 1)), col)


func _draw() -> void:
	super._draw()
	# Pale-bone / blood-edged floor slash-arc telegraph during windup so attacks are readable
	if not dead and state == State.WINDUP and target_ok():
		var k: float = 1.0 - clampf(_state_timer / maxf(windup_time, 0.05), 0.0, 1.0)
		var base_w: float = to_target().angle()
		var half_w: float = deg_to_rad(slash_arc_deg) * 0.5
		var c_w: Vector2 = Vector2(0.0, -6.0)
		var col_w: Color = Color(0.96, 0.32, 0.36, 0.28 + 0.55 * k)
		draw_arc(c_w, slash_reach * (0.72 + 0.22 * k), base_w - half_w, base_w + half_w, 16, col_w, 1.4)
		draw_line(c_w, c_w + Vector2.from_angle(base_w - half_w) * slash_reach * 0.85, Color(col_w.r, col_w.g, col_w.b, col_w.a * 0.55), 1.0)
		draw_line(c_w, c_w + Vector2.from_angle(base_w + half_w) * slash_reach * 0.85, Color(col_w.r, col_w.g, col_w.b, col_w.a * 0.55), 1.0)
	# Uzun kolların kesme izi
	if _slash_fx > 0.0:
		var a: float = _slash_fx / 0.18
		var base: float = _slash_dir.angle()
		var half: float = deg_to_rad(slash_arc_deg) * 0.5
		draw_arc(Vector2(0, -8), slash_reach * 0.8, base - half, base + half, 18, Color(1, 1, 1, 0.75 * a), 2.0)
		draw_arc(Vector2(0, -8), slash_reach * 0.6, base - half * 0.7, base + half * 0.7, 14, Color(0.8, 0.85, 1.0, 0.5 * a), 1.0)
