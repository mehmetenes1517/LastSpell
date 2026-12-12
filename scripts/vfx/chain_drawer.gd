class_name ChainDrawer
extends RefCounted
## Piksel-art zincir/bağ şeridini (16x8) iki nokta arasında düzgün veya hafif dalgalı olarak döşer (OOP VFX yardımcısı).

const SPECTRAL_CHAIN: Texture2D = preload("res://Assets/VFX/spectral_chain_16x8.png")
const RECIPROCANT_CHAIN: Texture2D = preload("res://Assets/VFX/reciprocant_chain_16x8.png")
const SOUL_TETHER_STRAND: Texture2D = preload("res://Assets/VFX/soul_tether_strand_32x8.png")
const WIZARD_OVERN_BOND: Texture2D = preload("res://Assets/VFX/wizard_overn_bond_32x8.png")
const WIZARD_OVERN_BOND_CORRUPTED: Texture2D = preload("res://Assets/VFX/wizard_overn_bond_corrupted_32x8.png")


static func draw_chain(
	canvas: CanvasItem,
	tex: Texture2D,
	from: Vector2,
	to: Vector2,
	modulate: Color = Color.WHITE,
	link_len: float = 12.0,
	thickness: float = 6.0,
	wave_amp: float = 0.0,
	wave_phase: float = 0.0
) -> void:
	var diff: Vector2 = to - from
	var total_len: float = diff.length()
	if total_len < 2.0 or tex == null:
		return
	var dir: Vector2 = diff / total_len
	var normal: Vector2 = dir.orthogonal()
	var seg_count: int = maxi(1, int(ceil(total_len / maxf(link_len, 4.0))))
	var prev_p: Vector2 = from
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i: int in range(1, seg_count + 1):
		var frac: float = float(i) / float(seg_count)
		var next_p: Vector2 = from.lerp(to, frac)
		if wave_amp > 0.01 and i < seg_count:
			var env: float = sin(frac * PI)
			next_p += normal * (sin(wave_phase + frac * 6.5) * wave_amp * env)
		var seg: Vector2 = next_p - prev_p
		var seg_len: float = seg.length()
		if seg_len > 0.5:
			var mid: Vector2 = (prev_p + next_p) * 0.5
			var ang: float = seg.angle()
			canvas.draw_set_transform(mid, ang, Vector2.ONE)
			# Zincir halkalarını hafif üst üste bindirerek kesintisiz piksel zincir elde et
			var draw_w: float = seg_len + 1.5
			canvas.draw_texture_rect(tex, Rect2(-draw_w * 0.5, -thickness * 0.5, draw_w, thickness), false, modulate)
		prev_p = next_p
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
