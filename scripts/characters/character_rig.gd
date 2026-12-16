class_name CharacterRig
extends RefCounted

## Общие операции над 3D-ригом ученика: поиск скелета и аниматора, а также
## расчёт поворотов костей в глобальных координатах. Используется
## idle_autoplay.gd и npc_walker.gd, чтобы не дублировать математику рига.


static func find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := find_skeleton(child)
		if found != null:
			return found
	return null


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := find_animation_player(child)
		if found != null:
			return found
	return null


## Глобальный поворот родителя кости с учётом локальных overrides.
static func bone_parent_global(skeleton: Skeleton3D, bname: String, overrides: Dictionary) -> Quaternion:
	if skeleton == null:
		return Quaternion.IDENTITY
	var idx: int = skeleton.find_bone(bname)
	if idx < 0:
		return Quaternion.IDENTITY
	var chain: Array[int] = []
	var p: int = skeleton.get_bone_parent(idx)
	while p >= 0:
		chain.append(p)
		p = skeleton.get_bone_parent(p)
	var q := Quaternion.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		var c_idx: int = chain[i]
		var cname: String = skeleton.get_bone_name(c_idx)
		var loc_q: Quaternion = overrides[cname] if overrides.has(cname) else skeleton.get_bone_rest(c_idx).basis.get_rotation_quaternion()
		q = (q * loc_q).normalized()
	return q


## Поворот кости так, чтобы направление от неё к дочерней кости смотрело в target_skel_dir.
static func align_limb_bone(
	skeleton: Skeleton3D,
	rest_rot: Dictionary,
	bname: String,
	child_name: String,
	overrides: Dictionary,
	target_skel_dir: Vector3
) -> Quaternion:
	if skeleton == null or not rest_rot.has(bname):
		return Quaternion.IDENTITY
	var r_q: Quaternion = rest_rot[bname]
	var parent_q: Quaternion = bone_parent_global(skeleton, bname, overrides)
	var local_axis := Vector3.UP
	var ch_idx: int = skeleton.find_bone(child_name)
	if ch_idx >= 0:
		var ch_orig: Vector3 = skeleton.get_bone_rest(ch_idx).origin
		if ch_orig.length() > 0.001:
			local_axis = ch_orig.normalized()
	var want_in_parent: Vector3 = (parent_q.inverse() * target_skel_dir.normalized()).normalized()
	var cur_in_parent: Vector3 = (r_q * local_axis).normalized()
	if cur_in_parent.dot(want_in_parent) < -0.999:
		var ortho: Vector3 = cur_in_parent.cross(Vector3.FORWARD)
		if ortho.length() < 0.01:
			ortho = cur_in_parent.cross(Vector3.RIGHT)
		return (Quaternion(ortho.normalized(), PI) * r_q).normalized()
	return (Quaternion(cur_in_parent, want_in_parent) * r_q).normalized()
