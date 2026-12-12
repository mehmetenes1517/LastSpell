extends Node2D
## Ambient drifting fireflies and autumn/twilight leaves for the Outer Village.
## Pure _draw() particles — no mist/fog overlays, no external textures.

@export var area_size: Vector2 = Vector2(1024.0, 704.0)
@export var firefly_count: int = 30
@export var leaf_count: int = 18

var _bounds: Vector2 = Vector2(1024.0, 704.0)
var _fireflies: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _t: float = 0.0


func configure(map_pixel_size: Vector2, p_firefly_count: int = 30, p_leaf_count: int = 18) -> void:
	_bounds = map_pixel_size
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261213
	_fireflies.clear()
	for _i: int in p_firefly_count:
		_fireflies.append({
			"home": Vector2(rng.randf_range(48.0, _bounds.x - 48.0), rng.randf_range(48.0, _bounds.y - 48.0)),
			"amp": Vector2(rng.randf_range(8.0, 22.0), rng.randf_range(6.0, 16.0)),
			"freq": Vector2(rng.randf_range(0.4, 0.9), rng.randf_range(0.5, 1.1)),
			"phase": rng.randf_range(0.0, TAU),
			"blink_speed": rng.randf_range(1.6, 3.2),
			"cyan": rng.randf() < 0.22,
		})
	_leaves.clear()
	for _i: int in p_leaf_count:
		_leaves.append({
			"pos": Vector2(rng.randf_range(0.0, _bounds.x), rng.randf_range(0.0, _bounds.y)),
			"vx": rng.randf_range(7.0, 15.0),
			"vy": rng.randf_range(4.0, 9.0),
			"phase": rng.randf_range(0.0, TAU),
			"col": Color(0.32, 0.56, 0.28, 0.72) if rng.randf() < 0.65 else Color(0.68, 0.52, 0.24, 0.72),
		})


func _ready() -> void:
	z_index = 25
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _fireflies.is_empty():
		configure(area_size, firefly_count, leaf_count)


func _process(delta: float) -> void:
	_t += delta
	for leaf: Dictionary in _leaves:
		var p: Vector2 = leaf["pos"] as Vector2
		p.x += float(leaf["vx"]) * delta
		p.y += (float(leaf["vy"]) + sin(_t * 2.4 + float(leaf["phase"])) * 4.5) * delta
		if p.x > _bounds.x + 12.0:
			p.x = -12.0
		if p.y > _bounds.y + 12.0:
			p.y = -12.0
		leaf["pos"] = p
	queue_redraw()


func _draw() -> void:
	for f: Dictionary in _fireflies:
		var home: Vector2 = f["home"] as Vector2
		var amp: Vector2 = f["amp"] as Vector2
		var freq: Vector2 = f["freq"] as Vector2
		var ph: float = float(f["phase"])
		var pos: Vector2 = home + Vector2(sin(_t * freq.x + ph) * amp.x, cos(_t * freq.y + ph * 1.3) * amp.y)
		var blink: float = 0.25 + 0.75 * maxf(0.0, sin(_t * float(f["blink_speed"]) + ph))
		var base_col: Color = Color(0.55, 0.95, 1.0) if bool(f["cyan"]) else Color(1.0, 0.90, 0.48)
		draw_circle(pos, 2.6, Color(base_col.r, base_col.g, base_col.b, 0.18 * blink))
		draw_rect(Rect2(pos - Vector2(0.75, 0.75), Vector2(1.5, 1.5)), Color(base_col.r, base_col.g, base_col.b, 0.85 * blink))

	for leaf: Dictionary in _leaves:
		var lp: Vector2 = leaf["pos"] as Vector2
		var col: Color = leaf["col"] as Color
		var w: float = 2.0 if sin(_t * 3.5 + float(leaf["phase"])) > 0.0 else 1.5
		draw_rect(Rect2(lp, Vector2(w, 1.5)), col)
