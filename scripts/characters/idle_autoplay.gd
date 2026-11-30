extends Node3D
## Plays the idle animation that ships inside an imported seated-character glTF.
## A random start offset and playback speed keep the students out of sync.

@export var animation_name: String = "Idle"
@export var speed_min: float = 0.94
@export var speed_max: float = 1.06

func _ready() -> void:
	var player := _find_animation_player(self)
	if player == null:
		push_warning("IdleAutoplay: no AnimationPlayer under %s" % name)
		return

	var anim_name := animation_name
	var names := player.get_animation_list()
	if names.is_empty():
		return
	if not player.has_animation(anim_name):
		anim_name = names[0]

	var anim := player.get_animation(anim_name)
	if anim == null:
		return
	anim.loop_mode = Animation.LOOP_LINEAR

	player.speed_scale = randf_range(speed_min, speed_max)
	player.play(anim_name)
	if anim.length > 0.0:
		player.seek(randf() * anim.length, true)

func _find_animation_player(root: Node) -> AnimationPlayer:
	for child in root.get_children():
		if child is AnimationPlayer:
			return child
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
