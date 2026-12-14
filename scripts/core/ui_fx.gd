extends Node

## Глобальный менеджер музыки (меню Гренни / игра Балди),
## звуков интерфейса (наведение, клик, клавиши) и плавных переходов между сценами.

const SaveServiceScript := preload("res://scripts/core/save_service.gd")
const WindowsBootOverlayScript := preload("res://scripts/ui/windows_boot_overlay.gd")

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
	_menu_stream = _load_audio_stream("res://assets/audio/menu_music.mp3")
	if _menu_stream == null:
		_menu_stream = _load_audio_stream("res://assets/audio/menu_music_cc0.ogg")
	_game_stream = _load_audio_stream("res://assets/audio/game_music_lofi.mp3")
	if _game_stream == null:
		_game_stream = _load_audio_stream("res://assets/audio/game_music_cc0.ogg")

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

	var save_d: Dictionary = SaveServiceScript.load_data()
	apply_sound_volume(float(SaveServiceScript.get_setting(save_d, "sound_volume", 1.0)))
	apply_ui_scale.call_deferred(float(SaveServiceScript.get_setting(save_d, "ui_scale", 1.0)))


func _load_audio_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as AudioStream
		if res != null:
			if res is AudioStreamOggVorbis:
				(res as AudioStreamOggVorbis).loop = true
			elif res is AudioStreamMP3:
				(res as AudioStreamMP3).loop = true
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		if res_path.ends_with(".mp3"):
			var mp3 := AudioStreamMP3.load_from_file(abs_path)
			if mp3 != null:
				mp3.loop = true
				return mp3
		else:
			var ogg := AudioStreamOggVorbis.load_from_file(abs_path)
			if ogg != null:
				ogg.loop = true
				return ogg
	return null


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


func apply_sound_volume(vol_linear: float) -> void:
	var clamped: float = clampf(vol_linear, 0.0, 1.0)
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(clamped, 0.0001)))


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
			_bind_button_motion(btn)
		elif child is LineEdit:
			var le := child as LineEdit
			if not le.text_changed.is_connected(_on_line_text_changed):
				le.text_changed.connect(_on_line_text_changed)
		bind_controls(child)


func _bind_button_motion(btn: BaseButton) -> void:
	if btn == null or btn.has_meta("_ui_fx_motion"):
		return
	btn.set_meta("_ui_fx_motion", true)
	btn.pivot_offset = btn.size * 0.5
	btn.resized.connect(func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5
	)
	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		_tween_btn_scale(btn, Vector2(1.04, 1.04), 0.13)
	)
	btn.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		_tween_btn_scale(btn, Vector2.ONE, 0.14)
	)
	btn.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		_tween_btn_scale(btn, Vector2(0.97, 0.97), 0.07)
	)
	btn.button_up.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		var target := Vector2(1.04, 1.04) if btn.is_hovered() else Vector2.ONE
		_tween_btn_scale(btn, target, 0.11)
	)


func _tween_btn_scale(btn: BaseButton, target: Vector2, dur: float) -> void:
	if btn.has_meta("_ui_fx_tw"):
		var old_tw = btn.get_meta("_ui_fx_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw := btn.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(btn, "scale", target, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	btn.set_meta("_ui_fx_tw", tw)


func _on_line_text_changed(_new_text: String) -> void:
	play_key()


func fade_to_scene(scene_path: String) -> void:
	if _transitioning:
		return
	_transitioning = true

	if scene_path.ends_with("game.tscn") and DisplayServer.get_name() != "headless":
		var existing := get_tree().get_first_node_in_group("windows_boot_overlay")
		if existing == null:
			var boot := WindowsBootOverlayScript.new()
			boot.name = "WindowsBootOverlay"
			add_child(boot)
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().paused = false
		get_tree().change_scene_to_file(scene_path)
		_transitioning = false
		return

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
