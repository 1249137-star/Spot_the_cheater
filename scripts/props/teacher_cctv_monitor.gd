extends StaticBody3D

## Монитор преподавателя с рабочим столом ПК.
## Картинка рисуется в SubViewport и выводится на экран 3D-модели.
## Состояние приложений синхронизируется с полноэкранным экраном.

@onready var viewport: SubViewport = $SubViewport
@onready var screen: MeshInstance3D = $Screen
@onready var desktop: Control = $SubViewport/Desktop

var app: String = "none"
var _off_material: StandardMaterial3D = null
var _on_material: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("teacher_monitor")
	_off_material = StandardMaterial3D.new()
	_off_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_off_material.albedo_color = Color(0.0, 0.0, 0.0, 1.0)

	_on_material = StandardMaterial3D.new()
	_on_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_on_material.albedo_texture = viewport.get_texture()

	set_powered(false)
	set_app("none")


func set_powered(powered: bool) -> void:
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if powered else SubViewport.UPDATE_DISABLED
	if screen == null:
		return
	screen.material_override = _on_material if powered else _off_material


func set_app(value: String) -> void:
	app = value
	desktop.apply_app(value)
	print("[ПК] приложение: %s" % value)
