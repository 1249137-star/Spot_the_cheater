extends Node

## Глобальная шина событий (автозагрузка Bus).
## Нужна для связи домена и интерфейса без прямых ссылок.

var start_in_tutorial: bool = false
var use_daily_seed: bool = false

@warning_ignore("unused_signal")
signal phase_changed(old_phase: String, new_phase: String)
@warning_ignore("unused_signal")
signal setting_changed(key: String, value: Variant)
@warning_ignore("unused_signal")
signal time_changed(seconds_left: float)
@warning_ignore("unused_signal")
signal evidence_added(entry: Dictionary)
@warning_ignore("unused_signal")
signal sanction_applied(place: String, kind: String, ok: bool, reason: String)
@warning_ignore("unused_signal")
signal variant_changed(place: String)
@warning_ignore("unused_signal")
signal question_raised(place: String)
@warning_ignore("unused_signal")
signal question_answered(place: String, quality: String)
@warning_ignore("unused_signal")
signal event_ended(event_id: String)
@warning_ignore("unused_signal")
signal session_result(result: Dictionary)
