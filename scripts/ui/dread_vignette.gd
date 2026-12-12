class_name DreadVignette
extends ColorRect
## Karanlık barı doldukça siyah-mor damarları (corruption_veins_320x180.png),
## donmuş Büyücü bedeni tehlikedeyken kızıl çatlakları (danger_cracks_320x180.png) gösteren ekran katmanı.

const VEINS_TEX: Texture2D = preload("res://Assets/HUD/corruption_veins_320x180.png")
const CRACKS_TEX: Texture2D = preload("res://Assets/HUD/danger_cracks_320x180.png")

const SHADER_CODE: String = """
shader_type canvas_item;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.15, 1.0));
	float base_vig = smoothstep(0.36, 0.86, dist) * (0.24 + darkness * 0.42 + pulse * 0.08 * darkness);
	vec3 dark_col = mix(vec3(0.03, 0.02, 0.06), vec3(0.16, 0.02, 0.16), darkness);
	float hurt_ring = smoothstep(0.28, 0.78, dist) * max(hurt * 0.6, danger * (0.28 + pulse * 0.25));
	vec3 final_col = mix(dark_col, vec3(0.7, 0.05, 0.08), clamp(hurt_ring * 2.0, 0.0, 1.0));
	float alpha = clamp(base_vig + hurt_ring, 0.0, 0.84);
	COLOR = vec4(final_col, alpha);
}
"""

var _mat: ShaderMaterial
var _veins_rect: TextureRect
var _cracks_rect: TextureRect
var _darkness: float = 0.0
var _hurt: float = 0.0
var _danger: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat

	_veins_rect = TextureRect.new()
	_veins_rect.texture = VEINS_TEX
	_veins_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_veins_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_veins_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_veins_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veins_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veins_rect.modulate = Color(1, 1, 1, 0)
	add_child(_veins_rect)

	_cracks_rect = TextureRect.new()
	_cracks_rect.texture = CRACKS_TEX
	_cracks_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cracks_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cracks_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_cracks_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cracks_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cracks_rect.modulate = Color(1, 1, 1, 0)
	add_child(_cracks_rect)


func set_darkness_ratio(r: float) -> void:
	_darkness = clampf(r, 0.0, 1.0)


func set_body_danger(d: float) -> void:
	_danger = clampf(d, 0.0, 1.0)


func trigger_hurt() -> void:
	_hurt = 1.0


func _process(delta: float) -> void:
	_t += delta
	_hurt = maxf(_hurt - delta * 2.6, 0.0)
	var hb_speed: float = lerpf(6.0, 13.0, _danger)
	var pulse: float = 0.5 + 0.5 * sin(_t * hb_speed)
	if _mat != null:
		_mat.set_shader_parameter("darkness", _darkness)
		_mat.set_shader_parameter("hurt", _hurt)
		_mat.set_shader_parameter("danger", _danger)
		_mat.set_shader_parameter("pulse", pulse)
	if _veins_rect != null:
		# Yozlaşma %45'i geçince siyah-mor damarlar kenarlardan hafifçe içeri sürünür
		var vk: float = clampf((_darkness - 0.45) / 0.55, 0.0, 1.0)
		_veins_rect.modulate.a = vk * (0.48 + 0.16 * pulse)
	if _cracks_rect != null:
		# Donmuş büyücü bedeni tehlikedeyken veya ağır darbede kızıl çatlaklar kalp atışıyla yanıp söner
		var ck: float = maxf(_danger * (0.38 + 0.30 * pulse), _hurt * 0.48)
		_cracks_rect.modulate.a = clampf(ck, 0.0, 0.72)
