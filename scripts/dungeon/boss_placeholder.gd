class_name BossPlaceholder
extends StaticBody2D
## Boss yer tutucusu: vurulabilir büyük blok. Overn, SoulTether ve BladeBound ile uyumlu.

signal damaged(enemy: Node2D, amount: int, source: String)
signal died(enemy: Node2D)
signal defeated()

@export var max_hp: int = 12
@export var size: Vector2 = Vector2(40, 36)

var hp: int = 0
var is_dead: bool = false
var _flash: float = 0.0


func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	queue_redraw()


func is_alive() -> bool:
	return not is_dead and hp > 0


func get_tether_anchor_pos() -> Vector2:
	return global_position + Vector2(0, -size.y * 0.5)


func hit_by_melee(_attacker: Node) -> void:
	_take_damage(2, "melee", false)


func hit_by_spell(_spell: Node) -> void:
	_take_damage(1, "spell", false)


func take_skill_damage(amount: int, _knockback: Vector2, source: String = "skill", _attacker: Node = null) -> bool:
	_take_damage(amount, source, false)
	return true


func take_mirrored_damage(amount: int, _from_pos: Vector2) -> void:
	_take_damage(amount, "tether_mirror", true)


func _take_damage(amount: int, source: String, is_mirrored: bool) -> void:
	if is_dead or amount <= 0:
		return
	hp = maxi(hp - amount, 0)
	_flash = 0.12
	if not is_mirrored:
		damaged.emit(self, amount, source)
	if hp <= 0:
		is_dead = true
		print("BOSS YENİLDİ!")
		var cam: GameCamera = GameCamera.get_current(self)
		if cam != null:
			cam.add_trauma(1.0)
			cam.hitstop(0.25, 0.05)
		died.emit(self)
		defeated.emit()
		queue_free()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2(-size.x * 0.5, -size.y), size)
	draw_rect(Rect2(-size.x * 0.5 - 2, -4, size.x + 4, 6), Color(0, 0, 0, 0.3))
	draw_rect(rect, Color(1, 0.7, 0.7) if _flash > 0.0 else Color(0.25, 0.08, 0.12))
	draw_rect(rect, Color(0.6, 0.1, 0.15), false, 1.0)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-size.x * 0.5, -size.y * 0.5 + 3), "BOSS", HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color.WHITE)
	# HP barı
	var ratio: float = float(maxi(hp, 0)) / float(max_hp)
	draw_rect(Rect2(-size.x * 0.5, -size.y - 6, size.x, 3), Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(-size.x * 0.5, -size.y - 6, size.x * ratio, 3), Color(0.85, 0.15, 0.2))
