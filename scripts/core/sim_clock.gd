class_name SimClock
extends RefCounted

## Единое время симуляции.
## Все модули домена получают шаг времени отсюда, чтобы пауза и замедление
## действовали на таймер, учеников и экраны одновременно.

var time_scale: float = 1.0
var paused: bool = false
var elapsed: float = 0.0


## Ставит или снимает паузу часов симуляции.
func set_paused(value: bool) -> void:
	paused = value


## Задаёт множитель времени (не меньше нуля).
func set_time_scale(scale: float) -> void:
	time_scale = maxf(scale, 0.0)


## Возвращает эффективный шаг симуляции с учётом паузы и time_scale; накапливает elapsed.
func step(raw_delta: float) -> float:
	if paused or raw_delta <= 0.0:
		return 0.0
	var sim_dt: float = raw_delta * time_scale
	if sim_dt <= 0.0:
		return 0.0
	elapsed += sim_dt
	return sim_dt


## Сбрасывает масштаб, паузу и накопленное время.
func reset() -> void:
	time_scale = 1.0
	paused = false
	elapsed = 0.0
