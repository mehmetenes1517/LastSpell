class_name TitleScreen
extends Control
## LastSpell Başlangıç Ekranı: Tam Zindan vs. Hızlı / Brainrot (1 oda/seviye) mod seçimi.

const START_SCENE: String = "res://scenes/wizard_house.tscn"
const DUNGEON_SCENE: String = "res://scenes/dungeon.tscn"

@onready var full_btn: Button = $Center/VBox/Buttons/FullButton
@onready var rush_btn: Button = $Center/VBox/Buttons/RushButton
@onready var boss_debug_btn: Button = $Center/VBox/Buttons/BossDebugButton
@onready var backdrop: Node2D = $Backdrop
@onready var mage_anim: AnimatedSprite2D = $Backdrop/MagePreview
@onready var warrior_anim: AnimatedSprite2D = $Backdrop/WarriorPreview

var _t: float = 0.0


func _ready() -> void:
	full_btn.pressed.connect(_on_full_pressed)
	rush_btn.pressed.connect(_on_rush_pressed)
	if boss_debug_btn != null:
		boss_debug_btn.pressed.connect(_on_boss_debug_pressed)
	rush_btn.grab_focus()
	if backdrop != null:
		backdrop.draw.connect(_draw_backdrop)
	if mage_anim != null:
		mage_anim.play("idle_right")
	if warrior_anim != null:
		warrior_anim.play("idle_left")


func _process(delta: float) -> void:
	_t += delta
	if backdrop != null:
		backdrop.queue_redraw()


func _on_full_pressed() -> void:
	GameConfig.dungeon_mode = GameConfig.DungeonMode.FULL
	get_tree().change_scene_to_file(START_SCENE)


func _on_rush_pressed() -> void:
	GameConfig.dungeon_mode = GameConfig.DungeonMode.RUSH
	get_tree().change_scene_to_file(START_SCENE)


func _on_boss_debug_pressed() -> void:
	GameConfig.dungeon_mode = GameConfig.DungeonMode.BOSS_DEBUG
	get_tree().change_scene_to_file(DUNGEON_SCENE)


func _draw_backdrop() -> void:
	# Arka planda Büyücü ile Overn arasında titreşen çift sarmallı Ruh Bağı şeridi
	if mage_anim == null or warrior_anim == null:
		return
	var pa: Vector2 = mage_anim.position + Vector2(18, -4)
	var pb: Vector2 = warrior_anim.position + Vector2(-18, -4)
	var pulse: float = 0.72 + 0.28 * sin(_t * 4.0)
	ChainDrawer.draw_chain(backdrop, ChainDrawer.WIZARD_OVERN_BOND, pa, pb, Color(1.0, 1.0, 1.0, 0.78 * pulse), 26.0, 8.5, 4.5, _t * 3.2)
