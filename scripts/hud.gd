class_name HUD
extends CanvasLayer

@export var player: Player

@onready var form_label: Label = $Margin/VBox/FormLabel
@onready var darkness_bar: ProgressBar = $Margin/VBox/DarknessBar
@onready var level_label: Label = get_node_or_null("Margin/VBox/LevelLabel") as Label
@onready var health_bar: ProgressBar = get_node_or_null("Margin/VBox/HealthBar") as ProgressBar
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
	player.checkpoint_set.connect(func(_pos: Vector2) -> void: show_message("ATEŞ YAKILDI"))
	player.respawned.connect(func() -> void: show_message("Son ateşte uyandın"))
	player.health_changed.connect(_on_health_changed)
	player.died.connect(func() -> void: show_message("ÖLDÜN", 1.0))
	player.warrior_time_up.connect(func() -> void: show_message("RUH BEDENE ÇEKİLDİ", 1.0))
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


func _on_health_changed(value: int, max_value: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = max_value
	health_bar.value = value


func _on_darkness_changed(value: float, max_value: float) -> void:
	darkness_bar.max_value = max_value
	darkness_bar.value = value



