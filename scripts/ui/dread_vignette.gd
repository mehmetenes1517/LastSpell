class_name DreadVignette
extends ColorRect
## Karanlık barı doldukça ve hasar alındıkça ekran kenarlarını sıkıştıran hafif dehşet vinyeti (WebGL uyumlu).

const SHADER_CODE: String = """
shader_type canvas_item;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.15, 1.0));
	float base_vig = smoothstep(0.36, 0.86, dist) * (0.28 + darkness * 0.42 + pulse * 0.08 * darkness);
	vec3 dark_col = mix(vec3(0.03, 0.02, 0.06), vec3(0.14, 0.03, 0.16), darkness);
	float hurt_ring = smoothstep(0.28, 0.78, dist) * hurt * 0.55;
	vec3 final_col = mix(dark_col, vec3(0.65, 0.06, 0.08), clamp(hurt_ring * 2.0, 0.0, 1.0));
	float alpha = clamp(base_vig + hurt_ring, 0.0, 0.82);
	COLOR = vec4(final_col, alpha);
}
"""

var _mat: ShaderMaterial
var _darkness: float = 0.0
var _hurt: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat


func set_darkness_ratio(r: float) -> void:
	_darkness = clampf(r, 0.0, 1.0)


func trigger_hurt() -> void:
	_hurt = 1.0


func _process(delta: float) -> void:
	_t += delta
	_hurt = maxf(_hurt - delta * 2.8, 0.0)
	if _mat != null:
		_mat.set_shader_parameter("darkness", _darkness)
		_mat.set_shader_parameter("hurt", _hurt)
		_mat.set_shader_parameter("pulse", 0.5 + 0.5 * sin(_t * 6.5))
