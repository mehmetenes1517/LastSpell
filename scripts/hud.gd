class_name HUD
extends CanvasLayer

@export var player: Player

@onready var form_label: Label = $Margin/VBox/FormLabel
@onready var darkness_bar: ProgressBar = $Margin/VBox/DarknessBar
@onready var level_label: Label = get_node_or_null("Margin/VBox/LevelLabel") as Label
@onready var gold_label: Label = get_node_or_null("Margin/VBox/GoldLabel") as Label
@onready var stamina_bar: ProgressBar = get_node_or_null("Margin/VBox/StaminaBar") as ProgressBar
@onready var health_bar: ProgressBar = get_node_or_null("Margin/VBox/HealthBar") as ProgressBar
@onready var skill_label: Label = get_node_or_null("Margin/VBox/SkillLabel") as Label
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var message_label: Label = get_node_or_null("MessageLabel") as Label
@onready var minimap: Minimap = get_node_or_null("Minimap") as Minimap

var _message_tween: Tween


func _ready() -> void:
	add_to_group("hud")
	if message_label != null:
		message_label.modulate.a = 0.0
	if player != null:
		bind_player(player)


func bind_player(p: Player) -> void:
	player = p
	player.form_changed.connect(_on_form_changed)
	player.darkness_changed.connect(_on_darkness_changed)
	player.checkpoint_set.connect(func(_pos: Vector2) -> void: show_message("KONTROL NOKTASI YAKILDI"))
	player.respawned.connect(func() -> void: show_message("Son kontrol noktasında uyandın"))
	player.health_changed.connect(_on_health_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.gold_changed.connect(_on_gold_changed)
	_on_gold_changed(player.gold)
	player.died.connect(func() -> void: show_message("ÖLDÜN", 1.0))
	player.warrior_time_up.connect(func() -> void: show_message("RUH BEDENE ÇEKİLDİ", 1.0))
	player.interacted.connect(_on_player_interacted)
	if player.hollow_skills != null:
		player.hollow_skills.hint_changed.connect(_on_skill_hint_changed)
		_on_skill_hint_changed(player.hollow_skills.get_current_hint())
	_on_health_changed(player.health, player.max_health)
	_on_form_changed(player.form)
	_on_darkness_changed(player.darkness, player.darkness_max)
	status_label.text = ""


func set_level(level: int, max_level: int) -> void:
	if level_label != null:
		level_label.text = "Seviye %d / %d" % [level, max_level]


## Ekranın ortasında kısa süre görünen mesaj (ör. "ATEŞ YAKILDI")
func show_message(text: String, duration: float = 1.6) -> void:
	if message_label == null:
		print(text)
		return
	message_label.text = text
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_property(message_label, "modulate:a", 1.0, 0.25)
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(message_label, "modulate:a", 0.0, 0.6)


func _on_form_changed(form: Player.Form) -> void:
	form_label.text = "Form: BÜYÜCÜ" if form == Player.Form.WIZARD else "Form: OVERN"
	status_label.text = "" if form == Player.Form.WIZARD else "Beden donmuş ve savunmasız  [Space: geri dön]"


var _gold_shown: int = 0
var _gold_tween: Tween


func _on_gold_changed(total: int) -> void:
	if gold_label == null:
		return
	gold_label.text = "Altın: %d" % total
	# Kazanınca küçük parlama
	if total > _gold_shown:
		if _gold_tween != null:
			_gold_tween.kill()
		gold_label.modulate = Color(1.6, 1.5, 0.8)
		_gold_tween = create_tween()
		_gold_tween.tween_property(gold_label, "modulate", Color.WHITE, 0.25)
	_gold_shown = total


func _on_stamina_changed(value: float, max_value: float) -> void:
	if stamina_bar == null:
		return
	stamina_bar.max_value = max_value
	stamina_bar.value = value


func _on_health_changed(value: int, max_value: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = max_value
	health_bar.value = value


func _on_darkness_changed(value: float, max_value: float) -> void:
	darkness_bar.max_value = max_value
	darkness_bar.value = value


func _on_skill_hint_changed(text: String) -> void:
	if skill_label != null:
		skill_label.text = text


func _on_player_interacted(target: Node) -> void:
	if target is TestBlock:
		var tb: TestBlock = target as TestBlock
		if tb.kind == TestBlock.Kind.SIGN:
			show_message(tb.message, 3.0)



