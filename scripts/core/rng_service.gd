class_name RngService
extends RefCounted

## Сервис случайных чисел с общим seed сессии и отдельными потоками по тегам.
## Одинаковый seed и одинаковые действия дают воспроизводимую партию.

var session_seed: int = 1
var _streams: Dictionary = {}


func _init(initial_seed: int = 1) -> void:
	set_seed(initial_seed)


func set_seed(value: int) -> void:
	session_seed = value
	_streams.clear()


func stream(tag: String) -> RandomNumberGenerator:
	var key: String = tag if not tag.is_empty() else "global"
	if _streams.has(key):
		return _streams[key] as RandomNumberGenerator

	var rng := RandomNumberGenerator.new()
	# Смешиваем seed сессии и хеш тега, чтобы потоки разных модулей не влияли друг на друга.
	rng.seed = (session_seed * 1000003) ^ key.hash()
	_streams[key] = rng
	return rng


func randf(tag: String = "global") -> float:
	return stream(tag).randf()


func randf_range(from: float, to: float, tag: String = "global") -> float:
	return stream(tag).randf_range(from, to)


func randi_range(from: int, to: int, tag: String = "global") -> int:
	return stream(tag).randi_range(from, to)
