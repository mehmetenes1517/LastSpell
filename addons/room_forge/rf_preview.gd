@tool
extends RefCounted
## Off-screen rendering of a room into a PNG (used by the dock and the CLI batch).

## Creates a SubViewport sized to the room * scale and adds the room to it. Caller must free the viewport.
static func make_viewport(host: Node, room: Node2D, scale: int = 2) -> SubViewport:
	var meta: Dictionary = room.get_meta("room_forge", {})
	var tiles: Array = meta.get("size_tiles", [28, 20])
	var tile_size := int(meta.get("tile_size", 16))
	var vp := SubViewport.new()
	vp.size = Vector2i(int(tiles[0]) * tile_size * scale, int(tiles[1]) * tile_size * scale)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	room.scale = Vector2(scale, scale)
	vp.add_child(room)
	host.add_child(vp)
	return vp


## Waits for rendering and saves the viewport to a PNG. Returns the Error code.
static func capture(vp: SubViewport, path: String, frames: int = 3) -> int:
	for i in range(frames):
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return img.save_png(path)


static func grab(vp: SubViewport, frames: int = 2) -> Image:
	for i in range(frames):
		await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


## Renders one room twice, `gap_sec` apart, and returns the mean pixel difference between the two images.
## > 0 proves that animated sprites are really playing.
static func animation_delta(host: Node, room: Node2D, gap_sec: float = 0.5) -> float:
	var vp := make_viewport(host, room, 1)
	var a := await grab(vp, 3)
	await host.get_tree().create_timer(gap_sec).timeout
	var b := await grab(vp, 2)
	vp.free()
	var m := a.compute_image_metrics(b, false)
	return float(m.get("mean", 0.0))
