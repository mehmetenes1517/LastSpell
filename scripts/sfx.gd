class_name Sfx
extends RefCounted
## Tek seferlik 2D ses çalar. Ses, çalan node silinse bile (ör. ölen düşman) sonuna kadar çalar.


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
