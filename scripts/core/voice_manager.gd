class_name VoiceManager
extends Node

## Менеджер голосовой озвучки реплик преподавателя, учеников и диктора обучения.
## Автоматически загружает .mp3 или .wav из assets/audio/voices/ и разделяет каналы.

const NpcWalkerScript = preload("res://scripts/characters/npc_walker.gd")

var _players_by_channel: Dictionary = {}
var _one_shots: Array[AudioStreamPlayer] = []


func _ready() -> void:
	add_to_group("voice_manager")
	process_mode = Node.PROCESS_MODE_PAUSABLE


## Проигрывает реплику ученика, подбирая гендерный вариант (_f/_m) по месту place.
func play_student_voice(base_key: String, place: String, pitch: float = 1.0, channel: String = "") -> void:
	if base_key.is_empty():
		return
	var suffix := "_f" if NpcWalkerScript.is_female_place(place) else "_m"
	var gendered_key := base_key + suffix
	if _load_voice_stream(gendered_key) != null:
		play_voice(gendered_key, pitch, channel)
	else:
		play_voice(base_key, pitch, channel)


## Проигрывает озвучку по ключу; с channel заменяет предыдущую реплику на этом канале.
func play_voice(key: String, pitch: float = 1.0, channel: String = "") -> void:
	if key.is_empty():
		return
	var stream := _load_voice_stream(key)
	if stream == null:
		return

	if not channel.is_empty() and _players_by_channel.has(channel):
		var old_player = _players_by_channel[channel]
		if is_instance_valid(old_player):
			(old_player as AudioStreamPlayer).stop()
			(old_player as AudioStreamPlayer).queue_free()
		_players_by_channel.erase(channel)

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -1.5
	player.pitch_scale = pitch
	add_child(player)

	if not channel.is_empty():
		_players_by_channel[channel] = player
		player.finished.connect(func() -> void:
			if _players_by_channel.get(channel) == player:
				_players_by_channel.erase(channel)
			if is_instance_valid(player):
				player.queue_free()
		)
	else:
		_one_shots.append(player)
		player.finished.connect(func() -> void:
			_one_shots.erase(player)
			if is_instance_valid(player):
				player.queue_free()
		)

	player.play()


## Останавливает и освобождает плеер указанного канала.
func stop_channel(channel: String) -> void:
	if _players_by_channel.has(channel):
		var p = _players_by_channel[channel]
		if is_instance_valid(p):
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).queue_free()
		_players_by_channel.erase(channel)


func _load_voice_stream(key: String) -> AudioStream:
	for ext in [".mp3", ".wav"]:
		var path := "res://assets/audio/voices/%s%s" % [key, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res as AudioStream
	return null
