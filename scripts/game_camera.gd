class_name GameCamera
extends Camera2D
## Yumuşak takip + bakış yönüne look-ahead + trauma tabanlı ekran sarsıntısı,
## yönlü "kick" (geri tepme) ve hitstop.
## Her yerden erişim: GameCamera.get_current(self)

@export_group("Takip")
## Takip hızı k: her adımda mesafenin (1 - e^(-k*dt)) kadarı kapanır.
## Kare hızından bağımsız üstel yumuşatma. Düşük = daha yumuşak/gecikmeli.
@export var follow_smoothing: float = 5.0
## Hedef: oyuncunun ayak noktasından bu kadar yukarısı (gövde merkezi)
@export var follow_offset: Vector2 = Vector2(0, -8)
@export var look_ahead_distance: float = 18.0
@export var look_ahead_smoothing: float = 3.0

@export_group("Sarsıntı")
@export var max_shake_offset: Vector2 = Vector2(6, 5)
@export var max_shake_rotation: float = 0.008
@export var trauma_decay: float = 2.2
@export var shake_noise_speed: float = 45.0

@export_group("Kick")
@export var kick_stiffness: float = 260.0
@export var kick_damping: float = 18.0

var trauma: float = 0.0
## 0..1 arası; sürekli sarsıntı tabanı (ör. karanlık ruh kontrolünde)
var sustained_trauma: float = 0.0

var _noise: FastNoiseLite = FastNoiseLite.new()
var _noise_t: float = 0.0
var _look_ahead: Vector2 = Vector2.ZERO
var _kick_offset: Vector2 = Vector2.ZERO
var _kick_velocity: Vector2 = Vector2.ZERO
var _hitstop_active: bool = false


static func get_current(from: Node) -> GameCamera:
	return from.get_viewport().get_camera_2d() as GameCamera


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 0.5
	# Godot'nun yerleşik smoothing'i yerine kendi 1 - e^(-k*dt) takibimiz
	position_smoothing_enabled = false
	ignore_rotation = false
	# Oyuncuyu kendimiz takip edeceğiz; ebeveynin hareketini doğrudan miras almasın
	top_level = true
	global_position = _follow_target()
	# Oyuncu _physics_process'te hareket ediyor; kamera da aynı adımda güncellenmeli.
	# Aksi halde (idle vs physics) monitör yenileme hızı 60 Hz değilse takılma olur.
	# Physics interpolation (proje ayarı) ara kareleri yumuşatır.
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


## Işınlanmadan sonra çağır: kamera eski konumdan kayarak gelmesin
func snap_to_target() -> void:
	global_position = _follow_target()
	reset_physics_interpolation()


func _follow_target() -> Vector2:
	var p: Node2D = get_parent() as Node2D
	return p.global_position + follow_offset if p != null else global_position


func _physics_process(delta: float) -> void:
	# Fizik adımında delta sabit (1/60). Hitstop'ta time_scale düşünce fizik adımları
	# seyrekleşir ama delta yine 1/60 kalır; o yüzden time_scale'e BÖLMÜYORUZ
	# (bölmek dt'yi 20 kat büyütüp yay simülasyonunu patlatıyordu -> aşırı sallanma).
	var real_delta: float = minf(delta, 1.0 / 30.0)

	# Üstel takip: alpha = 1 - e^(-k*dt)
	var alpha: float = 1.0 - exp(-follow_smoothing * real_delta)
	global_position = global_position.lerp(_follow_target(), alpha)

	# Look-ahead: oyuncunun baktığı/ilerlediği yöne doğru hafif kayma
	var target_ahead: Vector2 = Vector2.ZERO
	var owner_body: Player = get_parent() as Player
	if owner_body != null:
		var moving: bool = owner_body.velocity.length() > 1.0
		target_ahead = owner_body.facing * look_ahead_distance * (1.0 if moving else 0.4)
	_look_ahead = _look_ahead.lerp(target_ahead, 1.0 - exp(-look_ahead_smoothing * real_delta))

	# Kick: yay-sönüm (spring) ile sıfıra dönen yönlü itme
	var accel: Vector2 = -_kick_offset * kick_stiffness - _kick_velocity * kick_damping
	_kick_velocity += accel * real_delta
	_kick_offset += _kick_velocity * real_delta

	# Trauma tabanlı noise sarsıntısı
	trauma = maxf(trauma - trauma_decay * real_delta, 0.0)
	var t: float = maxf(trauma, sustained_trauma)
	var shake: float = t * t
	_noise_t += real_delta * shake_noise_speed
	var shake_offset: Vector2 = Vector2(
		max_shake_offset.x * shake * _noise.get_noise_2d(_noise_t, 0.0),
		max_shake_offset.y * shake * _noise.get_noise_2d(0.0, _noise_t)
	)
	rotation = max_shake_rotation * shake * _noise.get_noise_2d(_noise_t, 100.0)

	offset = _look_ahead + _kick_offset + shake_offset


## amount: 0..1 arası eklenen trauma
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## Kamerayı bir yöne anlık iter, yay gibi geri döner
func kick(direction: Vector2, strength: float) -> void:
	_kick_velocity += direction.normalized() * strength


## Kısa donma: vuruşa ağırlık katar
func hitstop(duration: float, time_scale: float = 0.05) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false
