class_name Player
extends CharacterBody2D
## İki ruh, tek beden: Büyücü <-> Savaşçı.
## Görseller: MageSprite / WarriorSprite (AnimatedSprite2D), forma göre biri görünür.

enum Form { WIZARD, WARRIOR }

signal form_changed(form: Form)
signal darkness_changed(value: float, max_value: float)
signal interacted(target: Node)
signal respawned()
signal health_changed(health: int, max_health: int)
signal stamina_changed(value: float, max_value: float)
signal dashed()
signal gold_changed(total: int)
signal inventory_changed()
signal checkpoint_set(position: Vector2)
signal damaged(amount: int)
signal died()
## Karanlık barı doldu, savaşçı zorla bedene çekildi
signal warrior_time_up()
## Yozlaşma barı tamamen dolunca kilit açılır, 0'a inene kadar Overn çağrılamaz
signal darkness_lock_changed(locked: bool)
signal warrior_summon_blocked()
signal soul_orb_changed(active: bool)
signal soul_orb_blocked(reason: String)
signal relic_buffs_changed(has_health: bool, has_stamina: bool, has_corruption: bool)

@export_group("Can")
@export var max_health: int = 6
@export var invulnerable_time: float = 0.8    ## hasar sonrası dokunulmazlık
@export var hurt_knockback: float = 170.0
@export var death_delay: float = 1.4         ## ölüm animasyonu -> yeniden doğma

@export_group("Stamina / Koşu / Dash")
## Büyücü yaşlı: az, savaşçı (Overn) dayanıklı: çok. Her form kendi havuzunu kullanır.
@export var mage_stamina_max: float = 40.0
@export var warrior_stamina_max: float = 100.0
@export var mage_sprint_drain: float = 16.0       ## saniyede (koşarken)
@export var warrior_sprint_drain: float = 16.0
@export var mage_regen: float = 14.0              ## saniyede
@export var warrior_regen: float = 28.0
@export var regen_delay: float = 0.7              ## harcamadan sonra dolum başlamadan bekleme
@export var sprint_multiplier: float = 1.45       ## hafif koşu
@export var exhaustion_recover_ratio: float = 0.3 ## tükenince tekrar koşabilmek için gereken oran
@export var mage_dash_cost: float = 22.0
@export var warrior_dash_cost: float = 20.0
@export var mage_dash_speed: float = 240.0
@export var warrior_dash_speed: float = 330.0
@export var mage_dash_time: float = 0.16
@export var warrior_dash_time: float = 0.18
@export var dash_cooldown: float = 0.3

@export_group("Büyücü")
@export var wizard_speed: float = 55.0
@export var spell_cooldown: float = 0.6

@export_group("Ruh Küresi (Uçuş)")
@export var soul_orb_speed: float = 185.0
@export var soul_orb_soul_duration: float = 4.0

@export_group("Savaşçı")
@export var warrior_speed: float = 115.0
@export var melee_cooldown: float = 0.35
@export var melee_active_time: float = 0.12
@export var melee_reach: float = 10.0

@export_group("Vuruş Hissi (kamera)")
## Not: sarsıntı trauma^2 ile ölçeklenir (0.5 -> %25, 0.7 -> %49 şiddet)
@export var melee_hit_trauma: float = 0.65    ## kırılan obje / boss
@export var melee_hit_kick: float = 260.0
@export var melee_hitstop: float = 0.06
@export var melee_wall_trauma: float = 0.38   ## duvar / kırılmaz blok
@export var melee_wall_kick: float = 130.0
@export var melee_miss_kick: float = 35.0     ## boşa savurma (sarsıntı yok)

@export_group("Karanlık Barı (savaşçı süresi)")
@export var darkness_max: float = 100.0
## Bar boşken savaşçı en fazla bu kadar saniye dışarıda kalabilir; dolunca bedene geri çekilir
@export var warrior_time_limit: float = 8.0
## Bar büyücüyken bu kadar saniyede tamamen boşalır
@export var darkness_recover_time: float = 6.0
## Yozlaşma barı tamamen dolduğunda uygulanan geri tepme cezası (can kaybı + yavaşlama)
@export var corruption_penalty_damage: int = 1
@export var corruption_slow_mult: float = 0.68

@export_group("Ruh Ayrılması")
## Savaşçı donmuş bedenden en fazla bu kadar uzaklaşabilir (piksel)
@export var tether_range: float = 140.0
## Savaşçı bedenden çıkarken baktığı yöne bu hızla fırlar
@export var emerge_push: float = 230.0
@export var emerge_fade_time: float = 0.20

const SFX_RIPOUT: AudioStream = preload("res://Assets/Animations/SUP_LongArm_Slash.wav")
const SFX_YANK: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SFX_HURT: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
## Form geçiş sesleri (Assets/SFX/Switch/)
const SFX_WIZARD_TO_WARRIOR: Array[AudioStream] = [
	preload("res://Assets/SFX/Switch/SFX_01_Dark_Possession_A.wav"),
	preload("res://Assets/SFX/Switch/SFX_02_Black_Armor_B.wav"),
	preload("res://Assets/SFX/Switch/SFX_03_Two_Souls_Collide_C.wav"),
]
const SFX_WARRIOR_TO_WIZARD: AudioStream = preload("res://Assets/SFX/Switch/SFX_04_Warrior_to_Wizard.wav")

## Savaşçı (Overn) kılıç sesleri
const SFX_SWORD_ATTACK: Array[AudioStream] = [
	preload("res://Assets/SFX/SwordSounds/Sword Attack 1.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Attack 2.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Attack 3.wav"),
]
const SFX_SWORD_HIT: Array[AudioStream] = [
	preload("res://Assets/SFX/SwordSounds/Sword Impact Hit 1.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Impact Hit 2.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Impact Hit 3.wav"),
]
const SFX_SWORD_BLOCKED: Array[AudioStream] = [
	preload("res://Assets/SFX/SwordSounds/Sword Blocked 1.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Blocked 2.wav"),
	preload("res://Assets/SFX/SwordSounds/Sword Blocked 3.wav"),
]

## Büyücü adım sesleri (zemin: stone / wood / dirt — normal sesler, her adımda rastgele çalar)
const SFX_FOOTSTEPS: Dictionary = {
	"stone": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Stone/Stone Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Stone/Stone Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Run 5.wav"),
		],
	},
	"wood": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Wood/Wood Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Wood/Wood Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Run 5.wav"),
		],
	},
	"dirt": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Run 5.wav"),
		],
	},
}

## Savaşçı (Overn) zincirli adım sesleri (zemin: stone / wood / dirt — her adımda rastgele çalar)
const SFX_CHAIN_FOOTSTEPS: Dictionary = {
	"stone": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Stone/Stone Chain Run 5.wav"),
		],
	},
	"wood": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Wood/Wood Chain Run 5.wav"),
		],
	},
	"dirt": {
		"walk": [
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Walk 1.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Walk 2.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Walk 3.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Walk 4.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Walk 5.wav"),
		],
		"run": [
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Run 1.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Run 2.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Run 3.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Run 4.wav"),
			preload("res://Assets/SFX/Footsteps/Dirt/Dirt Chain Run 5.wav"),
		],
	},
}

## Karakterlerin karanlık zindan zemininde net okunması için temiz parlaklık yükseltici (atlas taşması yok)
const RIM_SHADER_CODE: String = """
shader_type canvas_item;
uniform float lift = 1.22;
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb * lift, c.a) * v_modulate;
}
"""

var form: Form = Form.WIZARD
var facing: Vector2 = Vector2.DOWN
var darkness: float = 0.0
var darkness_locked: bool = false
var health: int = 0
var is_dead: bool = false
var is_soul_orb: bool = false
var _orb_fuel: float = 0.0
var _orb_t: float = 0.0
var _orb_exit_t: float = -1.0
var _orb_trail_timer: float = 0.0
var _orb_trail: Array[Dictionary] = []
var _orb_sheet: Texture2D = null
var _orb_trail_sheet: Texture2D = null

var _invuln_timer: float = 0.0
var _knockback: Vector2 = Vector2.ZERO

var _attack_timer: float = 0.0
var _attack_buffer: float = 0.0
var _skill_buffer: float = 0.0
var _slash_flip: float = 1.0
## Savaşçı dışarıdayken geride kalan donmuş büyücü bedeni
var _frozen_mage: FrozenMage
## Toplanan altın ve Zindan 1 düşüşleri (seviyeler arası ve ölümde korunur; yeni oyunda sıfırlanır)
var gold: int = 0
var hollow_shards: int = 0
var hollow_souls: int = 0
## Boss çekirdekleri (core_id -> görünen ad). Tüccarda harcanmaz, kalıcı kalır!
var boss_cores: Dictionary = {}
## Spendable Boss Cores for the Grimoire's Bond Tree (+1 per core picked up)
var core_charges: int = 0
## Bond Tree "Unbroken Vessel": frozen body takes half damage + shield on Rip-Out
var vessel_enabled: bool = false
const VESSEL_SHIELD_TIME: float = 1.5
var _vessel_shield: float = 0.0
var _vessel_debt: float = 0.0
## Seviye geçişi gibi anlarda girdiyi kapatır
var controls_locked: bool = false
## Güvenli bölgelerde (ör. Köy) büyü, yetenek ve savaşçıya dönüşümü kapatır
var peaceful_zone: bool = false
## Büyücü bedenine sarılan düşman (Gülümseyen Ayartıcı). Doluyken büyücü kıpırdayamaz.
var held_by: Node = null
## Durağan Karşılıkçı'nın kafası çarpınca oyuncuyu kendine çeker
var _pull_target: Vector2 = Vector2.ZERO
var _pull_time: float = 0.0
var _emerge_tween: Tween
var _emerge_trail_timer: float = 0.0
var _yanking_back: bool = false
var _yank_t: float = 0.0
var _yank_duration: float = 0.11
var _yank_start: Vector2 = Vector2.ZERO
var _yank_end: Vector2 = Vector2.ZERO
var _betrayal_active: bool = false
var _betrayal_t: float = 0.0
var _betrayal_duration: float = 0.22
var _betrayal_start: Vector2 = Vector2.ZERO
var _betrayal_target: Vector2 = Vector2.ZERO
var _overdrive_aura: PvfxBurst = null
var _attack_flash: float = 0.0
var _hurt_flash: float = 0.0
var _hurt_arc_dir: Vector2 = Vector2.DOWN
var _hurt_arc_timer: float = 0.0

## Ölünce / R'ye basınca dönülecek nokta (seviyenin başlangıcı veya son yakılan kontrol noktası)
var respawn_point: Vector2 = Vector2.ZERO

@onready var melee_hitbox: Area2D = $MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D
@onready var interact_area: Area2D = $InteractArea
@onready var mage_sprite: AnimatedSprite2D = $MageSprite
@onready var warrior_sprite: AnimatedSprite2D = $WarriorSprite
@onready var hollow_skills: HollowSkills = $HollowSkills

## Sprite sheet'lerde karakter her satırda hücrenin tam ortasında değil; yöne göre düzeltme
const MAGE_X_OFFSET: Dictionary = {"down": 3.0, "up": -1.0, "left": 1.0, "right": 0.0}
const WARRIOR_X_OFFSET: Dictionary = {"down": 1.0, "up": 1.0, "left": -1.0, "right": 2.0}
## Saldırı/büyü animasyonu oynarken yürüme/bekleme animasyonu araya girmesin
var _is_casting: bool = false
var _is_attacking: bool = false

## Stamina havuzları (form -> değer)
var _stamina: Dictionary = {}
var _regen_wait: Dictionary = {}
var _exhausted: Dictionary = {}
var _sprinting: bool = false
var _dash_timer: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir: Vector2 = Vector2.DOWN
var _fx_timer: float = 0.0
var _footstep_timer: float = 0.0
var _melee_blocked_this_swing: bool = false
var _last_stamina_emit: float = -1.0


func _ready() -> void:
	melee_shape.disabled = true
	respawn_point = global_position
	mage_sprite.animation_finished.connect(_on_mage_animation_finished)
	warrior_sprite.animation_finished.connect(_on_warrior_animation_finished)
	_update_facing_nodes()
	health = max_health
	_refill_stamina()
	add_to_group("player")
	if hollow_skills != null:
		hollow_skills.setup(self)
	form_changed.emit(form)
	darkness_changed.emit(darkness, darkness_max)
	health_changed.emit(health, max_health)
	_emit_stamina(true)
	gold_changed.emit(gold)
	_setup_overdrive_aura()
	_setup_contrast_rims()
	if ResourceLoader.exists("res://Assets/Animations/soul_orb_sheet_128x96.png"):
		_orb_sheet = load("res://Assets/Animations/soul_orb_sheet_128x96.png") as Texture2D
	if ResourceLoader.exists("res://Assets/VFX/soul_orb_trail_64x16.png"):
		_orb_trail_sheet = load("res://Assets/VFX/soul_orb_trail_64x16.png") as Texture2D


func _setup_contrast_rims() -> void:
	var sh: Shader = Shader.new()
	sh.code = RIM_SHADER_CODE
	if mage_sprite != null:
		var mat_m: ShaderMaterial = ShaderMaterial.new()
		mat_m.shader = sh
		mat_m.set_shader_parameter("lift", 1.22)
		mage_sprite.material = mat_m
	if warrior_sprite != null:
		var mat_w: ShaderMaterial = ShaderMaterial.new()
		mat_w.shader = sh
		mat_w.set_shader_parameter("lift", 1.20)
		warrior_sprite.material = mat_w


func _setup_overdrive_aura() -> void:
	_overdrive_aura = PvfxBurst.new()
	_overdrive_aura.sheet = PvfxBurst.TEX_BERSERK
	_overdrive_aura.frame_size = Vector2(56, 64)
	_overdrive_aura.pivot = Vector2(28, 61)
	_overdrive_aura.frame_count = 16
	_overdrive_aura.fps = 18.0
	_overdrive_aura.looping = true
	_overdrive_aura.scale_mult = 0.82
	_overdrive_aura.tint = Color(1.0, 0.72, 0.78, 0.72)
	_overdrive_aura.z_index = -1
	_overdrive_aura.visible = false
	add_child(_overdrive_aura)


func is_overdrive() -> bool:
	return form == Form.WARRIOR and darkness >= darkness_max * 0.55


func overdrive_ratio() -> float:
	if form != Form.WARRIOR:
		return 0.0
	return clampf((darkness / maxf(darkness_max, 1.0) - 0.50) / 0.50, 0.0, 1.0)


func get_overdrive_bonus_damage() -> int:
	return 1 if is_overdrive() else 0


func get_frozen_body_danger() -> float:
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		return _frozen_mage.danger_intensity
	return 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_C:
			if not peaceful_zone:
				toggle_soul_orb()
				get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)
	_skill_buffer = maxf(_skill_buffer - delta, 0.0)
	_attack_flash = maxf(_attack_flash - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - delta * 4.5, 0.0)
	_hurt_arc_timer = maxf(_hurt_arc_timer - delta, 0.0)
	_invuln_timer = maxf(_invuln_timer - delta, 0.0)
	_dash_timer = maxf(_dash_timer - delta, 0.0)
	_vessel_shield = maxf(_vessel_shield - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)

	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# %100 Yozlaşma İhaneti: Overn dönüp kendi Büyücüsüne saldırır!
	if _betrayal_active:
		_process_betrayal(delta)
		return

	# Şiddetli geri çekilme (Yank-Back): bağ aniden gerilip Overn'i ekran boyunca bedene çeker!
	if _yanking_back:
		_process_yank_back(delta)
		return

	if controls_locked:
		velocity = Vector2.ZERO
		move_and_slide()
		_update_sprites()
		return

	_emerge_trail_timer = maxf(_emerge_trail_timer - delta, 0.0)
	_update_soul_orb(delta)
	_process_input(delta)
	_apply_hold_and_pull(delta)

	# Geri savrulma: girdinin üstüne eklenir, hızla söner
	velocity += _knockback
	_knockback = _knockback.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))

	_process_darkness(delta)
	_update_stamina(delta)
	if form == Form.WARRIOR:
		_apply_leash(delta)
	if is_soul_orb:
		_break_crates_as_orb()
	move_and_slide()
	if is_soul_orb:
		_break_orb_slide_collisions()
	_update_movement_fx(delta)
	_update_footsteps(delta)
	_update_sprites()
	# Dokunulmazlıkta yanıp sönme
	modulate.a = 0.35 if _invuln_timer > 0.0 and int(_invuln_timer * 20.0) % 2 == 0 else 1.0
	queue_redraw()


## Düşmanlar çağırır. from_pos: vuranın konumu (geri savrulma yönü için).
## knockback=false: savrulma yok (ör. sis bulutu, donmuş bedene sarılma)
func take_damage(amount: int, from_pos: Vector2, knockback: bool = true) -> void:
	# Dash, şiddetli Yank-Back veya İhanet atılışı sırasında dokunulmazsın
	if is_dead or _invuln_timer > 0.0 or _dash_timer > 0.0 or _yanking_back or _betrayal_active:
		return
	if is_soul_orb:
		exit_soul_orb(false)
	var body_hit: bool = _is_body_hit(from_pos)
	if vessel_enabled and body_hit:
		amount = _vessel_filter(amount)
		if amount <= 0:
			return
	health = maxi(health - amount, 0)
	_invuln_timer = invulnerable_time
	_hurt_flash = 1.0
	var hit_origin: Vector2 = _frozen_mage.global_position if (body_hit and _frozen_mage != null and is_instance_valid(_frozen_mage)) else global_position
	var to_src: Vector2 = (from_pos - hit_origin).normalized()
	if to_src == Vector2.ZERO:
		to_src = facing
	_hurt_arc_dir = to_src
	_hurt_arc_timer = 0.36
	var dir: Vector2 = (global_position - from_pos).normalized()
	if dir == Vector2.ZERO:
		dir = -facing
	if knockback:
		_knockback = dir * hurt_knockback
	health_changed.emit(health, max_health)
	damaged.emit(amount)
	# Crisp audible hurt feedback (distinct lower thud on body hit / mist sting)
	Sfx.play_at(self, hit_origin, SFX_HURT, -1.5, 0.04, 0.56 if body_hit else 0.72)
	if body_hit and _frozen_mage != null and is_instance_valid(_frozen_mage):
		_frozen_mage.trigger_hurt_flash()
	if get_parent() != null:
		DamageNumber.spawn(get_parent(), hit_origin + Vector2(0, -14), "-%d" % amount, Color(1.0, 0.22, 0.26), 11, Color(1.0, 1.0, 1.0))
		HitSparks.spawn(get_parent(), hit_origin + Vector2(0, -10), Color(1.0, 0.28, 0.32), 7)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.55)
		cam.kick(dir, 140.0)
		cam.hitstop(0.05)
	if health <= 0:
		_die()


## Is this hit aimed at the frozen Wizard body (Overn out, source closer to the body)?
func _is_body_hit(from_pos: Vector2) -> bool:
	if form != Form.WARRIOR or _frozen_mage == null or not is_instance_valid(_frozen_mage):
		return false
	return from_pos.distance_to(_frozen_mage.global_position) < from_pos.distance_to(global_position)


## Unbroken Vessel: shield right after Rip-Out, otherwise half damage. Fractions carry over,
## so a stream of 1-damage hits only costs every second hit.
func _vessel_filter(amount: int) -> int:
	var body_pos: Vector2 = _frozen_mage.global_position
	if _vessel_shield > 0.0:
		if get_parent() != null:
			HitSparks.spawn(get_parent(), body_pos + Vector2(0, -14), Color(1.0, 0.9, 0.55), 5)
		return 0
	_vessel_debt += float(amount) * 0.5
	var dealt: int = floori(_vessel_debt)
	_vessel_debt -= float(dealt)
	if dealt <= 0 and get_parent() != null:
		HitSparks.spawn(get_parent(), body_pos + Vector2(0, -14), Color(1.0, 0.9, 0.55), 3)
		_invuln_timer = invulnerable_time * 0.5
	return dealt


## Büyücünün bedeni: büyücü kontroldeyse oyuncunun kendisi, Overn dışarıdaysa donmuş beden.
func get_mage_anchor() -> Node2D:
	if form == Form.WARRIOR and _frozen_mage != null and is_instance_valid(_frozen_mage):
		return _frozen_mage
	return self


## Büyücü bedenine sarılma başlat/bitir (by = null bitirir)
func set_held(by: Node) -> void:
	held_by = by
	_refresh_held_visual()


func _refresh_held_visual() -> void:
	var held: bool = held_by != null and is_instance_valid(held_by)
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		_frozen_mage.set_body_hidden(held)
	# mage_sprite görünürlüğü _update_sprites içinde ayarlanır


## Oyuncuyu bir noktaya doğru kısa süre çeker (Karşılıkçı'nın kafası)
func apply_pull(toward: Vector2, duration: float = 0.35) -> void:
	_pull_target = toward
	_pull_time = duration


## Kalkana çarpan kargı geri seker
func bounce_back(dir: Vector2, strength: float = 230.0) -> void:
	_melee_blocked_this_swing = true
	_knockback = dir.normalized() * strength
	play_sword_blocked_sfx(-2.0)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.3)
		cam.kick(dir, 120.0)


func play_sword_attack_sfx(pitch: float = 1.0, volume_db: float = -3.5) -> void:
	Sfx.play_random_at(self, global_position, SFX_SWORD_ATTACK, volume_db, 0.06, pitch, "sword_attack")


func play_sword_hit_sfx(pitch: float = 1.0, volume_db: float = -2.0) -> void:
	Sfx.play_random_at(self, global_position, SFX_SWORD_HIT, volume_db, 0.06, pitch, "sword_hit")


func play_sword_blocked_sfx(volume_db: float = -2.5, pitch: float = 1.0) -> void:
	Sfx.play_random_at(self, global_position, SFX_SWORD_BLOCKED, volume_db, 0.06, pitch, "sword_blocked")


func _apply_hold_and_pull(delta: float) -> void:
	if held_by != null and not is_instance_valid(held_by):
		set_held(null)
	# Sarılan düşman büyücünün kendisini tutuyorsa kıpırdayamaz (Overn dışarıdaysa serbest)
	if held_by != null and form == Form.WIZARD:
		velocity = Vector2.ZERO
	if _pull_time > 0.0:
		_pull_time -= delta
		var to: Vector2 = _pull_target - global_position
		if to.length() > 14.0:
			velocity = to.normalized() * 240.0
		else:
			_pull_time = 0.0


func heal_full() -> void:
	health = max_health
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	_knockback = Vector2.ZERO
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.8)
	var sprite: AnimatedSprite2D = mage_sprite if form == Form.WIZARD else warrior_sprite
	sprite.modulate = Color.WHITE
	sprite.play("death")
	modulate.a = 1.0
	died.emit()
	await get_tree().create_timer(death_delay, false).timeout
	if is_dead:
		respawn()


func _facing_name() -> String:
	if facing == Vector2.UP:
		return "up"
	if facing == Vector2.LEFT:
		return "left"
	if facing == Vector2.RIGHT:
		return "right"
	return "down"


func _update_sprites() -> void:
	var dir_name: String = _facing_name()
	var dashing: bool = _dash_timer > 0.0
	var moving: bool = velocity.length() > 1.0 or dashing
	var fast: bool = _sprinting or dashing
	var is_wizard: bool = form == Form.WIZARD
	# Ruh Küresi uçuşunda büyücü ve savaşçı sprite'ları gizlenir (_draw küreyi çizer)
	mage_sprite.visible = is_wizard and held_by == null and not is_soul_orb
	warrior_sprite.visible = not is_wizard and not is_soul_orb

	if is_wizard:
		_is_attacking = false
		mage_sprite.offset.x = MAGE_X_OFFSET[dir_name]
		if not _is_casting:
			_play_if_changed(mage_sprite, _move_anim(mage_sprite, moving, fast, dir_name))
		if darkness_locked:
			var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
			mage_sprite.modulate = Color(0.72 + 0.22 * pulse, 0.52, 0.92)
		elif _emerge_tween == null or not _emerge_tween.is_running():
			mage_sprite.modulate = Color.WHITE
		if _overdrive_aura != null:
			_overdrive_aura.visible = false
	else:
		_is_casting = false
		warrior_sprite.offset.x = WARRIOR_X_OFFSET[dir_name]
		if not _is_attacking:
			_play_if_changed(warrior_sprite, _move_anim(warrior_sprite, moving, fast, dir_name))
		var od: float = overdrive_ratio()
		if _overdrive_aura != null:
			_overdrive_aura.visible = is_overdrive() or _betrayal_active
			_overdrive_aura.scale_mult = lerpf(0.78, 1.05, od)
		if _emerge_tween == null or not _emerge_tween.is_running():
			var grow: float = lerpf(1.0, 1.28, od)
			warrior_sprite.scale = Vector2(grow, grow)
			warrior_sprite.modulate = Color(1.0 + od * 0.22, 1.0 - od * 0.48, 1.0 - od * 0.54)
	_apply_run_pose(mage_sprite if is_wizard else warrior_sprite, fast, dashing)


## Koşarken "run_<yön>" animasyonu varsa onu, yoksa yürüme animasyonunu hızlandırarak kullanır.
func _move_anim(sprite: AnimatedSprite2D, moving: bool, fast: bool, dir_name: String) -> String:
	if not moving:
		sprite.speed_scale = 1.0
		return "idle_" + dir_name
	if fast and sprite.sprite_frames.has_animation("run_" + dir_name):
		sprite.speed_scale = 1.0
		return "run_" + dir_name
	sprite.speed_scale = 1.7 if fast else 1.0
	return "walk_" + dir_name


## Koşu/dash duruşu: hareket yönüne hafif eğilme
func _apply_run_pose(sprite: AnimatedSprite2D, fast: bool, dashing: bool) -> void:
	var target: float = 0.0
	if fast and (facing == Vector2.LEFT or facing == Vector2.RIGHT):
		target = facing.x * (0.17 if dashing else 0.08)
	sprite.rotation = lerp_angle(sprite.rotation, target, 1.0 - exp(-18.0 * get_physics_process_delta_time()))


func _play_if_changed(sprite: AnimatedSprite2D, anim: String) -> void:
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _on_mage_animation_finished() -> void:
	if String(mage_sprite.animation).begins_with("cast_"):
		_is_casting = false


func _on_warrior_animation_finished() -> void:
	if String(warrior_sprite.animation).begins_with("attack_"):
		_is_attacking = false


func _process_input(delta: float) -> void:
	# Dash sürerken yön ve girdi kilitli
	if _dash_timer > 0.0:
		velocity = _dash_dir * _dash_speed()
		_sprinting = false
		return
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var holding_sprint: bool = Input.is_action_pressed("sprint")
	# Shift'e yürümeden basmak = dash (Ruh Küresi uçuşunda kapalı)
	if not is_soul_orb and Input.is_action_just_pressed("sprint") and input_dir == Vector2.ZERO:
		_try_dash()
		if _dash_timer > 0.0:
			velocity = _dash_dir * _dash_speed()
			return
	# Shift basılı + hareket = koşu (çevrede düşman yoksa stamina düşmez!)
	var in_combat: bool = has_enemies_nearby()
	_sprinting = not is_soul_orb and holding_sprint and input_dir != Vector2.ZERO and (not in_combat or (not _exhausted[form] and _stamina[form] > 0.0))
	var speed: float = _current_speed()
	if _sprinting:
		speed *= sprint_multiplier
		if in_combat:
			_stamina[form] = maxf(_stamina[form] - _sprint_drain() * delta, 0.0)
			_regen_wait[form] = regen_delay
			if _stamina[form] <= 0.0:
				_exhausted[form] = true
				_sprinting = false
	velocity = input_dir * speed
	if input_dir != Vector2.ZERO:
		_set_facing(input_dir)

	if not peaceful_zone:
		if Input.is_action_just_pressed("switch_form"):
			if is_soul_orb:
				exit_soul_orb(false)
			switch_form()
		if Input.is_action_just_pressed("attack"):
			if is_soul_orb:
				exit_soul_orb(false)
			_attack_buffer = 0.12
		if _attack_buffer > 0.0 and _attack_timer <= 0.0:
			_attack_buffer = 0.0
			attack()
		if Input.is_action_just_pressed("secondary_skill"):
			if is_soul_orb:
				exit_soul_orb(false)
			_skill_buffer = 0.12
		if _skill_buffer > 0.0 and use_secondary_skill():
			_skill_buffer = 0.0
		if Input.is_action_just_pressed("combo_finisher"):
			use_combo_finisher()
	if Input.is_action_just_pressed("interact") and not _is_dialogue_blocking_interact():
		interact()


## Karanlık barı = savaşçının süresi. Savaşçı dışarıdayken dolar, büyücüyken boşalır.
## Dolunca yozlaşma cezası uygulanır ve bar 0'a inene kadar Overn tekrar çağrılamaz.
func _process_darkness(delta: float) -> void:
	var prev: float = darkness
	if form == Form.WARRIOR:
		darkness = minf(darkness + darkness_max / maxf(warrior_time_limit, 0.1) * delta, darkness_max)
	else:
		darkness = maxf(darkness - darkness_max / maxf(darkness_recover_time, 0.1) * delta, 0.0)
	if darkness != prev:
		darkness_changed.emit(darkness, darkness_max)
	if form == Form.WARRIOR and darkness >= darkness_max:
		_trigger_corruption_overload()
	elif darkness_locked and darkness <= 0.0:
		_clear_darkness_lock()


func _trigger_corruption_overload() -> void:
	if _betrayal_active:
		return
	darkness_locked = true
	darkness_lock_changed.emit(true)
	warrior_time_up.emit()
	# %100 YOZLAŞMA İHANETİ: Overn dönüp kendi donmuş Büyücüsüne saldırır!
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		_betrayal_active = true
		_betrayal_t = 0.0
		_betrayal_start = global_position
		_betrayal_target = _frozen_mage.global_position
		var to_body: Vector2 = (_betrayal_target - _betrayal_start).normalized()
		if to_body.length_squared() > 0.01:
			face_aim_dir(to_body)
		velocity = Vector2.ZERO
		_knockback = Vector2.ZERO
		_yanking_back = false
		Sfx.play_at(self, global_position, SFX_RIPOUT, -1.0, 0.03, 0.44)
		var cam: GameCamera = GameCamera.get_current(self)
		if cam != null:
			cam.add_trauma(0.55)
			cam.hitstop(0.08, 0.12)
		return
	_finish_betrayal(global_position)


func _process_betrayal(delta: float) -> void:
	_betrayal_t += delta / maxf(_betrayal_duration, 0.08)
	var k: float = clampf(_betrayal_t, 0.0, 1.0)
	var target_pos: Vector2 = _frozen_mage.global_position if (_frozen_mage != null and is_instance_valid(_frozen_mage)) else _betrayal_target
	# İlk %30 anlık dönüp gerilme, kalan %70'te Büyücüye şiddetli kızıl atılış!
	if k > 0.25:
		var lunge_k: float = clampf((k - 0.25) / 0.75, 0.0, 1.0)
		var ease_k: float = lunge_k * lunge_k
		global_position = _betrayal_start.lerp(target_pos, ease_k)
		_spawn_afterimage()
	_update_sprites()
	queue_redraw()
	if _betrayal_t >= 1.0:
		_finish_betrayal(target_pos)


func _finish_betrayal(body_pos: Vector2) -> void:
	_betrayal_active = false
	_betrayal_t = 0.0
	var strike_dir: Vector2 = (body_pos - _betrayal_start).normalized()
	if strike_dir == Vector2.ZERO:
		strike_dir = Vector2.DOWN
	global_position = body_pos
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		_frozen_mage.queue_free()
	_frozen_mage = null
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	_is_attacking = false
	form = Form.WIZARD
	_attack_timer = 0.0
	warrior_sprite.scale = Vector2.ONE
	warrior_sprite.modulate = Color.WHITE
	form_changed.emit(form)
	_play_emerge_fx()

	# Kendi kargısı Büyücünün göğsünden geçer (blood-slash + blood-nova + slow-mo!)
	PvfxBurst.spawn_blood_slash(get_parent(), body_pos + Vector2(0, -10), strike_dir, 0.95)
	PvfxBurst.spawn_blood_nova(get_parent(), body_pos + Vector2(0, -10), 0.92)
	HitSparks.spawn(get_parent(), body_pos + Vector2(0, -10), Color(1.0, 0.14, 0.2), 14)
	Sfx.play_at(self, body_pos, SFX_RIPOUT, 1.0, 0.02, 0.42)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.95)
		cam.kick(strike_dir, 240.0)
		cam.hitstop(0.24, 0.08)

	# Ağır ihanet hasarı (can <= 2 ise Overn Yaşlı Büyücüyü öldürür!)
	if not is_dead:
		_invuln_timer = 0.0
		_dash_timer = 0.0
		var dmg: int = maxi(corruption_penalty_damage + 1, 2)
		take_damage(dmg, body_pos - strike_dir * 20.0, true)


func _clear_darkness_lock() -> void:
	if not darkness_locked:
		return
	darkness_locked = false
	mage_sprite.modulate = Color.WHITE
	darkness_lock_changed.emit(false)


## Kalan savaşçı süresi (saniye)
func get_warrior_time_left() -> float:
	return (darkness_max - darkness) / darkness_max * warrior_time_limit


## Savaşçıyı bedenin etrafındaki menzilde tutar (sadece mesafe; oda sınırı yok).
## Hızın dışarı doğru bileşenini keser (duvar gibi davranır, ışınlamaz).
func _apply_leash(delta: float) -> void:
	if _frozen_mage == null or not is_instance_valid(_frozen_mage):
		return
	var anchor: Vector2 = _frozen_mage.global_position
	var off: Vector2 = global_position - anchor
	var dist: float = off.length()
	if dist > 0.001:
		var n: Vector2 = off / dist
		var next_dist: float = (global_position + velocity * delta - anchor).length()
		if next_dist > tether_range:
			var outward: float = velocity.dot(n)
			if outward > 0.0:
				velocity -= n * outward
		if dist > tether_range:
			# Savrulma vb. ile dışarı taştıysa yumuşakça içeri çek
			velocity -= n * minf((dist - tether_range) * 8.0, 200.0)


# ---------- Stamina / dash ----------

func _stamina_max_for(f: Form) -> float:
	return warrior_stamina_max if f == Form.WARRIOR else mage_stamina_max


func _regen_for(f: Form) -> float:
	return warrior_regen if f == Form.WARRIOR else mage_regen


func _sprint_drain() -> float:
	return warrior_sprint_drain if form == Form.WARRIOR else mage_sprint_drain


func _dash_cost() -> float:
	return warrior_dash_cost if form == Form.WARRIOR else mage_dash_cost


func _dash_speed() -> float:
	return warrior_dash_speed if form == Form.WARRIOR else mage_dash_speed


func _dash_duration() -> float:
	return warrior_dash_time if form == Form.WARRIOR else mage_dash_time


func _refill_stamina() -> void:
	for f: Form in [Form.WIZARD, Form.WARRIOR]:
		_stamina[f] = _stamina_max_for(f)
		_regen_wait[f] = 0.0
		_exhausted[f] = false
	_emit_stamina(true)


func get_stamina() -> float:
	return _stamina[form]


var relic_health: bool = false
var relic_stamina: bool = false
var relic_corruption: bool = false


func has_relic(kind: int) -> bool:
	match kind:
		0:
			return relic_health
		1:
			return relic_stamina
		2:
			return relic_corruption
	return false


func apply_relic_buff(kind: int) -> bool:
	match kind:
		0: # RelicPickup.Kind.HEALTH -> +2 Max HP & heal +2
			if relic_health:
				return false
			relic_health = true
			max_health += 2
			health = mini(health + 2, max_health)
			health_changed.emit(health, max_health)
			relic_buffs_changed.emit(relic_health, relic_stamina, relic_corruption)
			return true
		1: # RelicPickup.Kind.STAMINA -> +30% Max Stamina & +35% Regen
			if relic_stamina:
				return false
			relic_stamina = true
			mage_stamina_max = roundf(mage_stamina_max * 1.30)
			warrior_stamina_max = roundf(warrior_stamina_max * 1.30)
			mage_regen *= 1.35
			warrior_regen *= 1.35
			for f: Form in [Form.WIZARD, Form.WARRIOR]:
				_stamina[f] = _stamina_max_for(f)
				_exhausted[f] = false
			_emit_stamina(true)
			relic_buffs_changed.emit(relic_health, relic_stamina, relic_corruption)
			return true
		2: # RelicPickup.Kind.CORRUPTION -> +2.5s Overn time & 25% faster purge
			if relic_corruption:
				return false
			relic_corruption = true
			warrior_time_limit += 2.5
			darkness_recover_time = maxf(darkness_recover_time * 0.75, 2.5)
			drain_darkness(35.0)
			relic_buffs_changed.emit(relic_health, relic_stamina, relic_corruption)
			return true
	return false


func _emit_stamina(force: bool = false) -> void:
	var v: float = _stamina[form]
	if force or absf(v - _last_stamina_emit) > 0.05:
		_last_stamina_emit = v
		stamina_changed.emit(v, _stamina_max_for(form))


## Çevrede (aynı odada veya 220px içinde) hayatta düşman var mı? Yoksa stamina harcanmaz!
func has_enemies_nearby() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var d: Dungeon = tree.get_first_node_in_group("dungeon") as Dungeon
	var my_cell: Vector2i = d.world_to_cell(global_position) if d != null else Vector2i.ZERO
	for n: Node in tree.get_nodes_in_group("enemy"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e):
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		if d != null:
			if d.world_to_cell(e.global_position) == my_cell:
				return true
		elif global_position.distance_to(e.global_position) <= 220.0:
			return true
	return false


## Harcama beklemesi bitince her iki havuz da (donmuş beden dahil) dolar
func _update_stamina(delta: float) -> void:
	var combat_sprint: bool = _sprinting and has_enemies_nearby()
	for f: Form in [Form.WIZARD, Form.WARRIOR]:
		var maxv: float = _stamina_max_for(f)
		if not (f == form and combat_sprint):
			_regen_wait[f] = maxf(_regen_wait[f] - delta, 0.0)
			if _regen_wait[f] <= 0.0:
				_stamina[f] = minf(_stamina[f] + _regen_for(f) * delta, maxv)
		if _exhausted[f] and _stamina[f] >= maxv * exhaustion_recover_ratio:
			_exhausted[f] = false
	_emit_stamina()


func _try_dash() -> void:
	if _dash_cd > 0.0 or is_dead or controls_locked:
		return
	# Sarılırken dash atılamaz
	if held_by != null and is_instance_valid(held_by) and form == Form.WIZARD:
		return
	var in_combat: bool = has_enemies_nearby()
	if in_combat:
		if _stamina[form] < _dash_cost():
			return
		_stamina[form] -= _dash_cost()
		_regen_wait[form] = regen_delay
	_dash_dir = facing
	_dash_timer = _dash_duration()
	_dash_cd = _dash_duration() + dash_cooldown
	_fx_timer = 0.0
	_spawn_dust(3)
	_play_footstep_sfx(true)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.kick(_dash_dir, 55.0)
		cam.add_trauma(0.08)
	dashed.emit()
	_emit_stamina(true)


## Koşu tozu ve dash/rip-out artçı görüntüleri
func _update_movement_fx(delta: float) -> void:
	_fx_timer -= delta
	if _fx_timer > 0.0:
		return
	if _dash_timer > 0.0 or _emerge_trail_timer > 0.0:
		_fx_timer = 0.032
		_spawn_afterimage()
	elif is_overdrive() and velocity.length() > 1.0:
		_fx_timer = 0.055
		_spawn_afterimage()
	elif _sprinting and velocity.length() > 1.0:
		_fx_timer = 0.09
		_spawn_dust(1)


func _update_footsteps(delta: float) -> void:
	var moving_on_ground: bool = not is_soul_orb and _dash_timer <= 0.0 and not (held_by != null and is_instance_valid(held_by) and form == Form.WIZARD)
	if not moving_on_ground or get_real_velocity().length() < 12.0:
		# Durunca bir sonraki hareket başlangıcında adım gecikmeden gelsin
		_footstep_timer = minf(_footstep_timer, 0.06)
		return
	_footstep_timer -= delta
	if _footstep_timer > 0.0:
		return
	_play_footstep_sfx(_sprinting)
	if form == Form.WARRIOR:
		var base_step: float = 0.23 if _sprinting else 0.32
		_footstep_timer = base_step * (0.86 if is_overdrive() else 1.0)
	else:
		_footstep_timer = 0.30 if _sprinting else 0.42


func _get_footstep_surface() -> String:
	var scene: Node = get_tree().current_scene
	if scene != null:
		if scene.has_method("get_footstep_surface"):
			return String(scene.call("get_footstep_surface", global_position))
		if scene.get_node_or_null("Ground") != null and not scene.is_in_group("dungeon"):
			return "dirt"
	return "stone"


func _play_footstep_sfx(running: bool) -> void:
	var surface: String = _get_footstep_surface()
	var mode_key: String = "run" if running else "walk"
	var bank_root: Dictionary = SFX_CHAIN_FOOTSTEPS if form == Form.WARRIOR else SFX_FOOTSTEPS
	var surface_bank: Dictionary = bank_root.get(surface, bank_root["stone"]) as Dictionary
	var streams: Array = surface_bank.get(mode_key, []) as Array
	var vol: float = (-6.5 if running else -8.5) if form == Form.WARRIOR else (-8.0 if running else -10.0)
	var group_tag: String = ("step_warrior_" if form == Form.WARRIOR else "step_mage_") + surface + "_" + mode_key
	Sfx.play_random_at(self, global_position, streams, vol, 0.05, 1.0, group_tag)


func _spawn_dust(count: int) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for i: int in count:
		var puff: DustPuff = DustPuff.new()
		puff.radius = randf_range(2.0, 3.2)
		puff.drift = -velocity.normalized() * 8.0 + Vector2(randf_range(-6.0, 6.0), randf_range(-5.0, 1.0))
		puff.global_position = global_position + Vector2(randf_range(-3.0, 3.0), -1.0)
		parent.add_child(puff)


func _spawn_afterimage() -> void:
	var sprite: AnimatedSprite2D = mage_sprite if form == Form.WIZARD else warrior_sprite
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null or get_parent() == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.offset = sprite.offset
	ghost.rotation = sprite.rotation
	ghost.scale = sprite.scale
	ghost.modulate = Color(0.65, 0.85, 1.0, 0.45) if form == Form.WIZARD else Color(1.0, 0.42, 0.44, 0.45)
	ghost.global_position = sprite.global_position
	get_parent().add_child(ghost)
	ghost.reset_physics_interpolation()
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ghost.queue_free)


func _current_speed() -> float:
	if is_soul_orb:
		return soul_orb_speed
	if form == Form.WARRIOR:
		return warrior_speed * (1.22 if is_overdrive() else 1.0)
	return wizard_speed * (corruption_slow_mult if darkness_locked else 1.0)


# ---------- Wizard Soul-Orb Flight Form (Out-of-Combat Fast Traversal) ----------

func get_soul_orb_fuel() -> float:
	return _orb_fuel if is_soul_orb else 0.0


func toggle_soul_orb() -> void:
	if is_dead or controls_locked or _yanking_back or _betrayal_active:
		return
	if is_soul_orb:
		exit_soul_orb(false)
		return
	if peaceful_zone:
		return
	_try_enter_soul_orb()


func _try_enter_soul_orb() -> void:
	if form != Form.WIZARD:
		soul_orb_blocked.emit("WIZARD ONLY")
		return
	if held_by != null and is_instance_valid(held_by):
		soul_orb_blocked.emit("HELD")
		return
	if has_enemies_nearby():
		soul_orb_blocked.emit("ENEMIES NEARBY")
		if get_parent() != null:
			DamageNumber.spawn(get_parent(), global_position + Vector2(0, -26), "ENEMIES!", Color(1.0, 0.45, 0.45), 7)
		Sfx.play_at(self, global_position, SFX_YANK, -8.0, 0.03, 0.65)
		return
	if hollow_souls < 1:
		soul_orb_blocked.emit("NEED SOUL")
		if get_parent() != null:
			DamageNumber.spawn(get_parent(), global_position + Vector2(0, -26), "NEED SOUL", Color(0.75, 0.85, 1.0), 7)
		Sfx.play_at(self, global_position, SFX_YANK, -8.0, 0.03, 0.72)
		return
	spend_hollow_souls(1)
	is_soul_orb = true
	_orb_fuel = soul_orb_soul_duration
	_orb_t = 0.0
	_orb_exit_t = -1.0
	_orb_trail_timer = 0.0
	_orb_trail.clear()
	_dash_timer = 0.0
	_sprinting = false
	Sfx.play_at(self, global_position, SFX_YANK, -4.0, 0.04, 1.65)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -12), Color(0.55, 0.96, 1.0), 8)
	soul_orb_changed.emit(true)


func exit_soul_orb(forced_by_combat: bool = false) -> void:
	if not is_soul_orb:
		return
	is_soul_orb = false
	_orb_fuel = 0.0
	_orb_exit_t = 0.0
	_orb_trail.clear()
	Sfx.play_at(self, global_position, SFX_YANK, -5.0, 0.03, 1.15 if forced_by_combat else 1.35)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -12), Color(0.72, 0.96, 1.0), 6)
		if forced_by_combat:
			DamageNumber.spawn(get_parent(), global_position + Vector2(0, -28), "COMBAT!", Color(1.0, 0.52, 0.42), 7)
	if forced_by_combat:
		var cam: GameCamera = GameCamera.get_current(self)
		if cam != null:
			cam.add_trauma(0.14)
	soul_orb_changed.emit(false)


func _update_soul_orb(delta: float) -> void:
	if _orb_exit_t >= 0.0:
		_orb_exit_t += delta
		if _orb_exit_t >= 0.24:
			_orb_exit_t = -1.0
	var i: int = _orb_trail.size() - 1
	while i >= 0:
		_orb_trail[i]["life"] = float(_orb_trail[i]["life"]) - delta * 4.5
		if float(_orb_trail[i]["life"]) <= 0.0:
			_orb_trail.remove_at(i)
		i -= 1
	if not is_soul_orb:
		return
	if form != Form.WIZARD or is_dead or controls_locked or (held_by != null and is_instance_valid(held_by)):
		exit_soul_orb(false)
		return
	if has_enemies_nearby():
		exit_soul_orb(true)
		return
	_orb_t += delta
	_orb_fuel -= delta
	if _orb_fuel <= 0.0:
		exit_soul_orb(false)
		return
	_orb_trail_timer -= delta
	if _orb_trail_timer <= 0.0:
		_orb_trail_timer = 0.025
		var bob_y: float = -13.0 + sin(_orb_t * 6.5) * 2.4
		_orb_trail.append({
			"pos": global_position + Vector2(randf_range(-1.5, 1.5), bob_y + randf_range(-1.5, 1.5)),
			"life": 1.0,
		})
		if _orb_trail.size() > 10:
			_orb_trail.pop_front()


## Ruh Küresi (uçuş) halindeyken kırılabilir sandık/vazoların içinden geçerek anında kırar
func _break_crates_as_orb() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var orb_pos: Vector2 = global_position + Vector2(0.0, -6.0)
	for n: Node in tree.get_nodes_in_group("breakable_crates"):
		var tb: TestBlock = n as TestBlock
		if tb == null or not is_instance_valid(tb) or tb.is_queued_for_deletion():
			continue
		if tb.kind != TestBlock.Kind.CRATE:
			continue
		var crate_center: Vector2 = tb.global_position + Vector2(0.0, -tb.size.y * 0.5)
		if orb_pos.distance_to(crate_center) <= 18.0:
			_smash_orb_crate(tb, crate_center)


func _break_orb_slide_collisions() -> void:
	for k: int in get_slide_collision_count():
		var col: KinematicCollision2D = get_slide_collision(k)
		if col == null:
			continue
		var tb: TestBlock = col.get_collider() as TestBlock
		if tb != null and is_instance_valid(tb) and not tb.is_queued_for_deletion() and tb.kind == TestBlock.Kind.CRATE:
			_smash_orb_crate(tb, tb.global_position + Vector2(0.0, -tb.size.y * 0.5))


func _smash_orb_crate(tb: TestBlock, crate_center: Vector2) -> void:
	tb.hit_by_spell(self)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), crate_center, Color(0.55, 0.96, 1.0), 6)
	Sfx.play_random_at(self, crate_center, SoulTetherSkill.SFX_SPELL_IMPACT, -5.5, 0.06, 1.12, "spell_impact")
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.16)


## 4 yönlü bakış: baskın eksene göre.
func _set_facing(dir: Vector2) -> void:
	var new_facing: Vector2
	if absf(dir.x) > absf(dir.y):
		new_facing = Vector2(signf(dir.x), 0.0)
	else:
		new_facing = Vector2(0.0, signf(dir.y))
	if new_facing != facing:
		facing = new_facing
		_update_facing_nodes()


func _update_facing_nodes() -> void:
	# Ayak hizasına (y=-5) hizalı geniş kargı alanı: dip dibe (0px) düşmanları da kaçırmaz
	melee_hitbox.position = Vector2(0, -5) + facing * melee_reach
	interact_area.position = Vector2(0, -8) + facing * 9.0


func switch_form() -> void:
	if peaceful_zone and form == Form.WIZARD:
		return
	_sprinting = false
	if form == Form.WIZARD:
		_release_warrior()
	else:
		_return_to_mage()


## Savaşçı ruhu büyücünün içinden çıkar; büyücü olduğu yerde donar.
## Oyuncu kontrolü savaşçıya geçer (Player node'u savaşçı olur, kamera onu izler).
func _release_warrior() -> void:
	# Yozlaşma cezası aktifken (bar 0'a inene kadar) veya bar doluyken Overn çıkamaz
	if darkness_locked or darkness >= darkness_max:
		warrior_summon_blocked.emit()
		var cam_reject: GameCamera = GameCamera.get_current(self)
		if cam_reject != null:
			cam_reject.add_trauma(0.14)
		return
	_is_casting = false
	_clear_frozen_mage()
	var burst_dir: Vector2 = get_aim_dir()
	face_aim_dir(burst_dir)
	var body_pos: Vector2 = global_position
	_frozen_mage = FrozenMage.new()
	_frozen_mage.setup(_facing_name(), MAGE_X_OFFSET[_facing_name()], mage_sprite.frame)
	_frozen_mage.global_position = body_pos
	_frozen_mage.link_target = self
	_frozen_mage.max_range = tether_range
	get_parent().add_child(_frozen_mage)
	_frozen_mage.reset_physics_interpolation()
	_refresh_held_visual()
	if vessel_enabled:
		_vessel_shield = VESSEL_SHIELD_TIME

	form = Form.WARRIOR
	_attack_timer = 0.0
	form_changed.emit(form)
	# Şiddetli göğüs yırtılışı (Rip-Out): fırlama + kızıl iz + patlama + hitstop + çığlık
	_knockback = burst_dir * emerge_push
	_emerge_trail_timer = 0.24
	_play_emerge_fx()
	RipoutBurstFx.spawn(get_parent(), body_pos + Vector2(0, -12), false)
	HitSparks.spawn(get_parent(), body_pos + Vector2(0, -12), Color(1.0, 0.28, 0.32), 10)
	HitSparks.spawn(get_parent(), body_pos + Vector2(0, -12), Color(0.6, 1.0, 1.0), 6)
	Sfx.play_random_at(self, body_pos, SFX_WIZARD_TO_WARRIOR, -1.5, 0.03)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.58)
		cam.kick(burst_dir, 175.0)
		cam.hitstop(0.055, 0.06)


## Savaşçı donmuş bedene şiddetle geri çekilir (Yank-Back): bağ gerilip Overn'i ekran boyunca çeker!
func _return_to_mage() -> void:
	if _yanking_back:
		return
	Sfx.play_at(self, global_position, SFX_WARRIOR_TO_WIZARD, -1.5, 0.03)
	if _frozen_mage == null or not is_instance_valid(_frozen_mage):
		_finish_yank_back(global_position)
		return
	_yank_start = global_position
	_yank_end = _frozen_mage.global_position
	if _yank_start.distance_to(_yank_end) < 10.0:
		_finish_yank_back(_yank_end)
		return
	_yanking_back = true
	_yank_t = 0.0
	_is_attacking = false
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	var yank_dir: Vector2 = (_yank_end - _yank_start).normalized()
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.26)
		cam.kick(yank_dir, 110.0)


func _process_yank_back(delta: float) -> void:
	_yank_t += delta / maxf(_yank_duration, 0.04)
	var k: float = clampf(_yank_t, 0.0, 1.0)
	# Hızlanan kırbaç çekişi (cubic ease-in)
	var ease_k: float = k * k * (2.2 - 1.2 * k)
	var target_pos: Vector2 = _frozen_mage.global_position if (_frozen_mage != null and is_instance_valid(_frozen_mage)) else _yank_end
	global_position = _yank_start.lerp(target_pos, ease_k)
	_fx_timer -= delta
	if _fx_timer <= 0.0:
		_fx_timer = 0.035
		_spawn_afterimage()
	_update_sprites()
	queue_redraw()
	if _yank_t >= 1.0:
		_finish_yank_back(target_pos)


func _finish_yank_back(body_pos: Vector2) -> void:
	_yanking_back = false
	_yank_t = 0.0
	global_position = body_pos
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		_frozen_mage.queue_free()
	_frozen_mage = null
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	_is_attacking = false
	form = Form.WIZARD
	_attack_timer = 0.0
	form_changed.emit(form)
	_play_emerge_fx()

	RipoutBurstFx.spawn(get_parent(), body_pos + Vector2(0, -12), true)
	HitSparks.spawn(get_parent(), body_pos + Vector2(0, -12), Color(0.65, 1.0, 1.0), 10)

	# Son saniye kurtarışı (Snap-Recall Shock): donmuş bedene yaklaşan düşmanları savurur!
	var close_call_hits: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e):
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		var d: float = body_pos.distance_to(e.global_position)
		if d <= 46.0:
			var push_dir: Vector2 = (e.global_position - body_pos).normalized()
			if push_dir == Vector2.ZERO:
				push_dir = Vector2.DOWN
			if e.has_method("take_skill_damage"):
				e.take_skill_damage(1, push_dir * 210.0, "yank_shock", self)
			close_call_hits += 1

	var cam: GameCamera = GameCamera.get_current(self)
	if close_call_hits > 0:
		# BÜYÜK RİSK / BÜYÜK ÖDÜL: Bedeni son anda kurtardın -> Stamina + Karanlık iadesi!
		_stamina[Form.WIZARD] = minf(_stamina[Form.WIZARD] + 20.0, mage_stamina_max)
		_emit_stamina(true)
		drain_darkness(18.0)
		if cam != null:
			cam.add_trauma(0.55)
			cam.hitstop(0.06, 0.1)
	elif cam != null:
		cam.add_trauma(0.28)


func _clear_frozen_mage() -> void:
	if _frozen_mage != null and is_instance_valid(_frozen_mage):
		_frozen_mage.queue_free()
	_frozen_mage = null


func _play_emerge_fx() -> void:
	var sprite: AnimatedSprite2D = warrior_sprite if form == Form.WARRIOR else mage_sprite
	if _emerge_tween != null:
		_emerge_tween.kill()
	sprite.modulate = Color(1.8, 1.4, 2.2, 0.0)
	sprite.scale = Vector2(0.7, 1.25)
	_emerge_tween = create_tween().set_parallel(true)
	_emerge_tween.tween_property(sprite, "modulate", Color.WHITE, emerge_fade_time)
	_emerge_tween.tween_property(sprite, "scale", Vector2.ONE, emerge_fade_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func attack() -> void:
	if peaceful_zone or _attack_timer > 0.0:
		return
	if form == Form.WARRIOR:
		_attack_timer = melee_cooldown * (0.76 if is_overdrive() else 1.0)
		_do_melee()
	else:
		# Lore uyumlu: Eski dünya ateş/buz/rüzgar küreleri Hollow'lara işlemez -> Hollow Ruh Bağı!
		if hollow_skills != null and hollow_skills.use_wizard_primary():
			_attack_timer = 0.14


func _do_melee() -> void:
	var aim: Vector2 = get_aim_dir()
	face_aim_dir(aim)
	melee_hitbox.position = Vector2(0, -5) + aim * melee_reach
	SlashArc.spawn(get_parent(), global_position + Vector2(0, -8), aim, _slash_flip)
	if is_overdrive():
		PvfxBurst.spawn_blood_slash(get_parent(), global_position + Vector2(0, -8) + aim * 12.0, aim, 0.65)
	_slash_flip = -_slash_flip
	_attack_flash = melee_active_time
	_is_attacking = true
	_melee_blocked_this_swing = false
	warrior_sprite.play("attack_" + _facing_name())
	warrior_sprite.frame = 0
	play_sword_attack_sfx(0.92 if is_overdrive() else 1.0)
	# Anlık fizik sorgusu: vuruş aynı karede çözülür
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = melee_shape.shape
	query.transform = melee_shape.global_transform
	query.collision_mask = melee_hitbox.collision_mask
	query.exclude = [get_rid()]
	var results: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 16)
	# 0 = boşa, 1 = duvar/kırılmaz/kalkan, 2 = gerçek hedef (kırılan obje / düşman / boss)
	var impact: int = 0
	for hit: Dictionary in results:
		var body: Object = hit.get("collider")
		if body == null:
			continue
		var was_blocked: bool = _melee_blocked_this_swing
		if body.has_method("hit_by_melee"):
			body.hit_by_melee(self)
			if _melee_blocked_this_swing and not was_blocked:
				impact = maxi(impact, 1)
			else:
				var n: Node = body as Node
				var real_target: bool = n.is_queued_for_deletion() or n.is_in_group("enemy")
				impact = maxi(impact, 2 if real_target else 1)
		else:
			impact = maxi(impact, 1)
	if impact == 2:
		play_sword_hit_sfx(0.92 if is_overdrive() else 1.0)
	elif impact == 1 and not _melee_blocked_this_swing:
		play_sword_blocked_sfx(-5.5, 0.92)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam == null:
		return
	match impact:
		2:
			cam.add_trauma(melee_hit_trauma)
			cam.kick(aim, melee_hit_kick)
			cam.hitstop(melee_hitstop)
		1:
			cam.add_trauma(melee_wall_trauma)
			cam.kick(aim, melee_wall_kick)
		_:
			cam.kick(aim, melee_miss_kick)


# ---------- Hollow Yetenek Arayüzü (OOP) ----------

func use_secondary_skill() -> bool:
	if peaceful_zone:
		return false
	if hollow_skills != null:
		return hollow_skills.use_current_secondary()
	return false


func use_combo_finisher() -> void:
	if peaceful_zone:
		return
	if hollow_skills != null:
		hollow_skills.use_combo_finisher()


func get_world_container() -> Node:
	return get_parent()


## 360° fare imleci nişan yönü (tüm saldırı ve Hollow yetenekleri için)
func get_aim_dir() -> Vector2:
	var origin: Vector2 = global_position + Vector2(0, -10)
	var to_mouse: Vector2 = get_global_mouse_position() - origin
	if to_mouse.length_squared() < 4.0:
		return facing
	return to_mouse.normalized()


## Verilen 360° nişan yönüne en yakın 4 yönlü sprite bakışına döner
func face_aim_dir(aim: Vector2) -> void:
	if aim != Vector2.ZERO:
		_set_facing(aim)


func has_frozen_mage() -> bool:
	return _frozen_mage != null and is_instance_valid(_frozen_mage)


func get_frozen_mage_pos() -> Vector2:
	return _frozen_mage.global_position if has_frozen_mage() else global_position


func play_cast_animation() -> void:
	_attack_flash = 0.1
	_is_casting = true
	mage_sprite.play("cast_" + _facing_name())


func play_attack_animation() -> void:
	_attack_flash = melee_active_time
	_is_attacking = true
	warrior_sprite.play("attack_" + _facing_name())
	warrior_sprite.frame = 0


func spend_stamina(cost: float) -> bool:
	if not has_enemies_nearby():
		return true
	if _stamina[form] < cost:
		return false
	_stamina[form] -= cost
	_regen_wait[form] = regen_delay
	_emit_stamina(true)
	return true


func drain_darkness(amount: float) -> void:
	if amount <= 0.0:
		return
	var prev: float = darkness
	darkness = maxf(darkness - amount, 0.0)
	if darkness != prev:
		darkness_changed.emit(darkness, darkness_max)
	if darkness_locked and darkness <= 0.0:
		_clear_darkness_lock()


func grant_invulnerability(duration: float) -> void:
	_invuln_timer = maxf(_invuln_timer, duration)


## BladeBound atılmasında duvar içinden geçmeden hedefe güvenli ışınlama
func perform_zip_to(target_pos: Vector2) -> void:
	var motion: Vector2 = target_pos - global_position
	var col: KinematicCollision2D = move_and_collide(motion)
	if col != null:
		velocity = Vector2.ZERO
	reset_physics_interpolation()


func _is_dialogue_blocking_interact() -> bool:
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if h.dialogue_ui != null and h.dialogue_ui.blocks_interact():
			return true
	return false


func interact() -> void:
	# Anlık fizik sorgusu (teleport/yeniden doğma sonrası da güvenilir)
	var ishape: CollisionShape2D = interact_area.get_node("CollisionShape2D") as CollisionShape2D
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = ishape.shape
	query.transform = ishape.global_transform
	query.collision_mask = interact_area.collision_mask
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	var targets: Array[Node] = []
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var node: Node = hit.get("collider") as Node
		if node != null:
			targets.append(node)
	for t: Node in targets:
		if t != self and t.has_method("interact"):
			t.interact(self)
			interacted.emit(t)
			return


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)
	inventory_changed.emit()


func set_gold(amount: int) -> void:
	gold = amount
	gold_changed.emit(gold)
	inventory_changed.emit()


func add_hollow_shards(amount: int) -> void:
	if amount <= 0:
		return
	hollow_shards += amount
	inventory_changed.emit()


func spend_hollow_shards(amount: int) -> bool:
	if amount < 0 or hollow_shards < amount:
		return false
	hollow_shards -= amount
	inventory_changed.emit()
	return true


func add_hollow_souls(amount: int) -> void:
	if amount <= 0:
		return
	hollow_souls += amount
	inventory_changed.emit()


func spend_hollow_souls(amount: int) -> bool:
	if amount < 0 or hollow_souls < amount:
		return false
	hollow_souls -= amount
	inventory_changed.emit()
	return true


func add_boss_core(core_id: String, display_name: String = "") -> void:
	if core_id == "":
		return
	boss_cores[core_id] = display_name if display_name != "" else core_id
	core_charges += 1
	inventory_changed.emit()


func spend_core_charges(amount: int) -> bool:
	if amount < 0 or core_charges < amount:
		return false
	core_charges -= amount
	inventory_changed.emit()
	return true


func is_vessel_shielded() -> bool:
	return vessel_enabled and _vessel_shield > 0.0 and has_frozen_mage()


func has_boss_core(core_id: String) -> bool:
	return core_id == "" or boss_cores.has(core_id)


func reset_inventory() -> void:
	gold = 0
	hollow_shards = 0
	hollow_souls = 0
	boss_cores.clear()
	core_charges = 0
	gold_changed.emit(gold)
	inventory_changed.emit()


## Seviyeye ilk gelişte (giriş portalından çıkarken) oynatılan efekt
func arrive() -> void:
	_play_emerge_fx()
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.12)


## Kontrol noktası yakılınca çağrılır: doğma noktası bu olur, can ve karanlık barı dolar/sıfırlanır.
func set_checkpoint(pos: Vector2) -> void:
	respawn_point = pos
	darkness = 0.0
	_clear_darkness_lock()
	darkness_changed.emit(darkness, darkness_max)
	heal_full()
	checkpoint_set.emit(pos)


## Son kontrol noktasında yeniden doğ (ölünce de çağrılır).
func respawn() -> void:
	is_dead = false
	_invuln_timer = 0.0
	_knockback = Vector2.ZERO
	modulate.a = 1.0
	_is_casting = false
	_is_attacking = false
	heal_full()
	held_by = null
	_pull_time = 0.0
	_dash_timer = 0.0
	_dash_cd = 0.0
	_sprinting = false
	_yanking_back = false
	_betrayal_active = false
	if is_soul_orb:
		is_soul_orb = false
		_orb_fuel = 0.0
		_orb_trail.clear()
		soul_orb_changed.emit(false)
	_emerge_trail_timer = 0.0
	if _overdrive_aura != null:
		_overdrive_aura.visible = false
	_clear_frozen_mage()
	global_position = respawn_point
	velocity = Vector2.ZERO
	darkness = 0.0
	_clear_darkness_lock()
	form = Form.WIZARD
	facing = Vector2.DOWN
	_update_facing_nodes()
	_refill_stamina()
	form_changed.emit(form)
	darkness_changed.emit(darkness, darkness_max)
	warrior_sprite.modulate = Color.WHITE
	mage_sprite.modulate = Color.WHITE
	warrior_sprite.scale = Vector2.ONE
	mage_sprite.scale = Vector2.ONE
	var cam: GameCamera = GameCamera.get_current(self)
	# Işınlanma: ara kare yumuşatması eski konumdan kaydırmasın
	reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	respawned.emit()


# --- Gölge + Ruh Küresi uçuş görseli ---
func _draw() -> void:
	if is_soul_orb:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		draw_rect(Rect2(-4, -1, 8, 3), Color(0.15, 0.5, 0.65, 0.28))
		for pt: Dictionary in _orb_trail:
			var lp: Vector2 = to_local(pt["pos"])
			var life: float = clampf(float(pt["life"]), 0.0, 1.0)
			if _orb_trail_sheet != null:
				var tf: int = clampi(int(floor((1.0 - life) * 4.0)), 0, 3)
				var tsrc: Rect2 = Rect2(float(tf * 16), 0.0, 16.0, 16.0)
				draw_texture_rect_region(_orb_trail_sheet, Rect2(lp - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), tsrc, Color(1.0, 1.0, 1.0, 0.85 * life))
			else:
				var r: float = lerpf(1.2, 4.2, life)
				draw_circle(lp, r, Color(0.45, 0.92, 1.0, 0.48 * life))
				draw_rect(Rect2(lp - Vector2(1, 1), Vector2(2, 2)), Color(0.88, 1.0, 1.0, 0.7 * life))
		var bob_y: float = -13.0 + sin(_orb_t * 6.5) * 2.4
		var center: Vector2 = Vector2(0.0, bob_y)
		if _orb_sheet != null:
			# soul_orb_sheet_128x96.png: 4x3 kare (32x32). Satır 0 = dönüşüm (ilk 0.28s), Satır 1 = uçuş döngüsü!
			var row_y: float = 0.0 if _orb_t < 0.28 else 32.0
			var f_idx: int = mini(int(floor(_orb_t / 0.07)), 3) if _orb_t < 0.28 else (int(floor(_orb_t * 10.0)) % 4)
			var src: Rect2 = Rect2(float(f_idx * 32), row_y, 32.0, 32.0)
			draw_texture_rect_region(_orb_sheet, Rect2(center - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), src)
		else:
			var pulse: float = 0.85 + 0.15 * sin(_orb_t * 14.0)
			draw_circle(center, 9.5 * pulse, Color(0.32, 0.86, 1.0, 0.2))
			draw_circle(center, 6.2 * pulse, Color(0.5, 0.95, 1.0, 0.58))
			draw_circle(center, 3.6, Color(0.88, 1.0, 1.0, 0.96))
			draw_rect(Rect2(center - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE)
		var ratio: float = clampf(_orb_fuel / maxf(soul_orb_soul_duration, 0.1), 0.0, 1.0)
		draw_arc(center, 13.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 20, Color(0.65, 0.98, 1.0, 0.52), 1.0)
		return
	draw_rect(Rect2(-6, -2, 12, 4), Color(0, 0, 0, 0.25))
	# Crisp directional crimson arc pointing toward the damage source so hits are never mysterious
	if _hurt_arc_timer > 0.0:
		var ha: float = clampf(_hurt_arc_timer / 0.36, 0.0, 1.0)
		var ang: float = _hurt_arc_dir.angle()
		draw_arc(Vector2(0, -10), 15.0 + (1.0 - ha) * 4.0, ang - 0.55, ang + 0.55, 12, Color(1.0, 0.22, 0.28, 0.90 * ha), 2.2)
		var tip: Vector2 = Vector2(0, -10) + _hurt_arc_dir * (19.0 + (1.0 - ha) * 4.0)
		var orth: Vector2 = _hurt_arc_dir.orthogonal()
		var tri: PackedVector2Array = PackedVector2Array([
			tip,
			tip - _hurt_arc_dir * 4.0 + orth * 2.8,
			tip - _hurt_arc_dir * 4.0 - orth * 2.8,
		])
		draw_colored_polygon(tri, Color(1.0, 0.32, 0.36, 0.92 * ha))
	if _orb_exit_t >= 0.0 and _orb_sheet != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ef: int = clampi(int(floor(_orb_exit_t / 0.06)), 0, 3)
		var esrc: Rect2 = Rect2(float(ef * 32), 64.0, 32.0, 32.0)
		draw_texture_rect_region(_orb_sheet, Rect2(Vector2(-16.0, -29.0), Vector2(32.0, 32.0)), esrc)
