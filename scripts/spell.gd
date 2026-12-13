class_name Spell
extends Area2D
## Büyücünün baktığı yöne giden büyü mermisi.

const SFX_IMPACT: Array[AudioStream] = [
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 1.wav"),
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 2.wav"),
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 3.wav"),
]

@export var speed: float = 160.0
@export var lifetime: float = 2.0

var direction: Vector2 = Vector2.RIGHT


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime, false, true).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		return
	Sfx.play_random_at(self, global_position, SFX_IMPACT, -4.0, 0.06, 1.0, "spell_impact")
	if body.has_method("hit_by_spell"):
		body.hit_by_spell(self)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		# Hedef yok olduysa (ör. büyülü engel) daha güçlü patlama hissi
		var destroyed: bool = body.is_queued_for_deletion() or (body.has_method("is_dissolving") and body.is_dissolving())
		cam.add_trauma(0.5 if destroyed else 0.25)
		cam.kick(direction, 140.0 if destroyed else 70.0)
		if destroyed:
			cam.hitstop(0.05)
	queue_free()


func _draw() -> void:
	var pulse: float = 1.0 + 0.3 * sin(Time.get_ticks_msec() * 0.03)
	draw_circle(Vector2.ZERO, 4.0 * pulse, Color(0.4, 0.6, 1.0, 0.5))
	draw_circle(Vector2.ZERO, 2.5, Color.WHITE)
