extends CanvasLayer
## 全域色盤層（Autoload: Palette）
## 覆蓋在所有畫面最上層，把灰階畫面映射成 4 色階。按 palette_next 切換色盤。

signal palette_changed(index: int)

const PALETTES: Array[Dictionary] = [
	{"name": "CLASSIC GREEN", "colors": [Color("#9BBC0F"), Color("#8BAC0F"), Color("#306230"), Color("#0F380F")]},
	{"name": "POCKET GREY", "colors": [Color("#E0F8D0"), Color("#88C070"), Color("#346856"), Color("#081820")]},
	{"name": "AMBER TACTICAL", "colors": [Color("#F8D878"), Color("#D08828"), Color("#783810"), Color("#280800")]},
]

var current_index: int = 0
var _flash_tween: Tween

@onready var _rect: ColorRect = $Screen
@onready var _mat: ShaderMaterial = _rect.material as ShaderMaterial


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_palette(current_index)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("palette_next"):
		apply_palette((current_index + 1) % PALETTES.size())
		get_viewport().set_input_as_handled()


func apply_palette(index: int) -> void:
	current_index = index
	var colors: Array = PALETTES[index]["colors"]
	for i in 4:
		_mat.set_shader_parameter("shade%d" % i, colors[i])
	palette_changed.emit(index)


func get_palette_name() -> String:
	return PALETTES[current_index]["name"]


## 反色閃爍（例如受擊時）。times = 閃爍次數。
func flash_invert(times: int = 2, interval: float = 0.05) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	for i in times:
		_flash_tween.tween_callback(_mat.set_shader_parameter.bind("invert", true))
		_flash_tween.tween_interval(interval)
		_flash_tween.tween_callback(_mat.set_shader_parameter.bind("invert", false))
		_flash_tween.tween_interval(interval)
