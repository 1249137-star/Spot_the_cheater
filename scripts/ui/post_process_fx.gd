class_name PostProcessFx
extends CanvasLayer

## Кинематографическая пост-обработка 3D-кадра (плёночная зернистость, виньетка,
## деликатная периферийная аберрация и мягкий цветовой контраст).
## Работает на слое 2 ниже всех UI-окон (ПК, HUD, меню паузы), не замыливая интерфейсы.

const SHADER_CODE := """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float grain_strength : hint_range(0.0, 0.30) = 0.175;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float time_sec = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist_sq = dot(centered, centered);

	vec3 col = texture(screen_tex, uv).rgb;

	// Деликатный кинематографический контраст без затемнения теней
	vec3 s_curve = col * col * (3.0 - 2.0 * col);
	col = mix(col, s_curve, 0.14);

	// Естественный тёплый баланс сцены с лёгким охлаждением теней
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadow_tint = vec3(0.95, 0.96, 1.03);
	vec3 high_tint = vec3(1.04, 1.00, 0.95);
	col *= mix(shadow_tint, high_tint, smoothstep(0.18, 0.86, luma));

	// Мягкая оптическая виньетка (не затемняет интерьер)
	float vig = 1.0 - dist_sq * vignette_strength * 0.95;
	col *= clamp(vig, 0.72, 1.0);

	// Живая трёхкомпонентная плёночная зернистость (24 fps фаза: микрозерно + кластеры + деликатный RGB-шум матрицы)
	vec2 px = uv / max(SCREEN_PIXEL_SIZE, vec2(0.0001));
	float frame_id = floor(time_sec * 24.0);
	float t_seed = fract(frame_id * 0.6180339) * 197.3;
	float n_fine = hash12(floor(px) + t_seed);
	float n_mid = hash12(floor(px * 0.5) + t_seed * 0.71 + 19.3);
	float n_r = hash12(floor(px * 0.85) + t_seed * 1.13 + 7.1);
	float n_b = hash12(floor(px * 0.85) + t_seed * 0.89 + 31.7);
	float mono_grain = (n_fine * 0.58 + n_mid * 0.42) - 0.5;
	vec3 chroma_grain = vec3(n_r - 0.5, mono_grain, n_b - 0.5);
	float shadow_weight = mix(1.32, 0.92, smoothstep(0.16, 0.90, luma));
	vec3 grain_vec = mix(vec3(mono_grain), chroma_grain, 0.22) * grain_strength * shadow_weight;
	col += grain_vec;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
"""

var _rect: ColorRect = null
var _mat: ShaderMaterial = null
var _t: float = 0.0


func _ready() -> void:
	layer = 2
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh

	_rect = ColorRect.new()
	_rect.name = "PostProcessRect"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)


func _process(delta: float) -> void:
	if _mat != null:
		_t += delta
		_mat.set_shader_parameter("time_sec", _t)
