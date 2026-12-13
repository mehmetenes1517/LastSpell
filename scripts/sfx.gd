class_name Sfx
extends RefCounted
## Tek seferlik 2D ses çalar. Ses, çalan node silinse bile (ör. ölen düşman) sonuna kadar çalar.

static var _last_indices: Dictionary = {}  ## String -> int (aynı sesin üst üste gelmesini önler)


static func play_at(from: Node, pos: Vector2, stream: AudioStream, volume_db: float = 0.0, pitch_variation: float = 0.08, pitch: float = 1.0) -> void:
	if stream == null or from == null or not from.is_inside_tree():
		return
	var player: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + randf_range(-pitch_variation, pitch_variation))
	player.max_distance = 600.0
	player.attenuation = 1.5
	var parent: Node = from.get_tree().current_scene
	if parent == null:
		parent = from.get_tree().root
	parent.add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()


## Verilen ses listesinden rastgele birini çalar (aynı anahtar için üst üste aynı sesi seçmez).
static func play_random_at(from: Node, pos: Vector2, streams: Array, volume_db: float = 0.0, pitch_variation: float = 0.06, pitch: float = 1.0, group_key: String = "") -> void:
	if streams.is_empty():
		return
	var idx: int = randi() % streams.size()
	if streams.size() > 1 and group_key != "":
		var prev: int = int(_last_indices.get(group_key, -1))
		if idx == prev:
			idx = (idx + 1 + (randi() % (streams.size() - 1))) % streams.size()
		_last_indices[group_key] = idx
	var stream: AudioStream = streams[idx] as AudioStream
	play_at(from, pos, stream, volume_db, pitch_variation, pitch)
