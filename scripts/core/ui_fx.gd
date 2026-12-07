extends Node

## Глобальный менеджер музыки (меню Гренни / игра Балди),
## звуков интерфейса (наведение, клик, клавиши) и плавных переходов между сценами.

var _music_player: AudioStreamPlayer = null
var _sfx_hover: AudioStreamPlayer = null
var _sfx_click: AudioStreamPlayer = null
var _sfx_key: AudioStreamPlayer = null

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _current_track: String = ""
var _transitioning: bool = false

var _menu_stream: AudioStream = null
var _game_stream: AudioStream = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu_stream = load("res://assets/audio/menu_music.mp3") as AudioStream
	_game_stream = load("res://assets/audio/game_music.wav") as AudioStream

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -12.0
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

	_sfx_hover = _make_sfx("res://assets/audio/ui_hover.ogg", -10.0)
	_sfx_click = _make_sfx("res://assets/audio/ui_click.ogg", -6.0)
	_sfx_key = _make_sfx("res://assets/audio/ui_key.ogg", -8.0)

	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _make_sfx(path: String, vol: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path) as AudioStream
	p.volume_db = vol
	add_child(p)
	return p


func _on_music_finished() -> void:
	if _music_player != null and _music_player.stream != null:
		_music_player.play()


func play_menu_music() -> void:
	_switch_music("menu", _menu_stream, -10.0)


func play_game_music() -> void:
	_switch_music("game", _game_stream, -14.0)


func _switch_music(tag: String, stream: AudioStream, target_db: float) -> void:
	if _current_track == tag and _music_player.playing:
		return
	if stream == null:
		return

	_current_track = tag
	if _music_player.playing:
		var tw_out := create_tween()
		tw_out.tween_property(_music_player, "volume_db", -45.0, 0.25)
		await tw_out.finished

	_music_player.stream = stream
	_music_player.volume_db = -45.0
	_music_player.play()
	var tw_in := create_tween()
	tw_in.tween_property(_music_player, "volume_db", target_db, 0.45)


func play_hover() -> void:
	if _sfx_hover != null and _sfx_hover.stream != null:
		_sfx_hover.play()


func play_click() -> void:
	if _sfx_click != null and _sfx_click.stream != null:
		_sfx_click.play()


func play_key() -> void:
	if _sfx_key != null and _sfx_key.stream != null:
		_sfx_key.play()


func play_alert(tag: String, subtitle_text: String = "") -> void:
	if tag in ["question", "key"]:
		if _sfx_key != null and _sfx_key.stream != null:
			_sfx_key.pitch_scale = 1.15 if tag == "question" else 1.0
			_sfx_key.play()
			_sfx_key.pitch_scale = 1.0
	else:
		if _sfx_click != null and _sfx_click.stream != null:
			_sfx_click.pitch_scale = 0.85 if tag in ["bell", "event"] else 1.05
			_sfx_click.play()
			_sfx_click.pitch_scale = 1.0

	if not subtitle_text.is_empty() and is_inside_tree():
		var sub := get_tree().get_first_node_in_group("subtitle_overlay")
		if sub != null and sub.has_method("show_subtitle"):
			sub.show_subtitle(subtitle_text)


func apply_ui_scale(scale_val: float) -> void:
	if not is_inside_tree():
		return
	var r := get_tree().root
	if r != null:
		r.content_scale_factor = clampf(scale_val, 0.8, 1.5)


func bind_controls(root: Node) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is BaseButton:
			var btn := child as BaseButton
			if not btn.mouse_entered.is_connected(play_hover):
				btn.mouse_entered.connect(play_hover)
			if not btn.pressed.is_connected(play_click):
				btn.pressed.connect(play_click)
		elif child is LineEdit:
			var le := child as LineEdit
			if not le.text_changed.is_connected(_on_line_text_changed):
				le.text_changed.connect(_on_line_text_changed)
		bind_controls(child)


func _on_line_text_changed(_new_text: String) -> void:
	play_key()


func fade_to_scene(scene_path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	var tw_out := create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.35)
	await tw_out.finished

	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)

	var tw_in := create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.4)
	await tw_in.finished

	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false
