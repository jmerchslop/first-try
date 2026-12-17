class_name ArmHold
extends RefCounted

## Puts a viewmodel hand on a held prop by posing the arm bones in code.
## The forearm and hand move together as one rigid piece, so the baked wrist and finger grip
## from the rest pose never bend or break. The upper arm then points from the elbow back toward
## a shoulder spot off screen, and the shoulder root bone slides to meet it.
## Works on any arms rig with the humanoid names <Side>Shoulder, <Side>UpperArm, <Side>LowerArm,
## <Side>Hand, <Side>IndexProximal, <Side>LittleProximal and <Side>MiddleDistal.


static func has_arm(sk: Skeleton3D, side: String) -> bool:
	if sk == null:
		return false
	for part in ["Shoulder", "UpperArm", "LowerArm", "Hand", "IndexProximal", "LittleProximal", "MiddleDistal"]:
		if sk.find_bone(side + part) < 0:
			return false
	return true


# The grip frame in hand space, read from the rest pose (the hand already wraps the rifle).
# Origin: the middle of the fist. -Z: along the knuckles, little finger to index finger.
# +X: from the palm out through the middle of the fist.
static func grip_frame(sk: Skeleton3D, side: String) -> Transform3D:
	var hand := sk.get_bone_global_rest(sk.find_bone(side + "Hand"))
	var index := sk.get_bone_global_rest(sk.find_bone(side + "IndexProximal")).origin
	var little := sk.get_bone_global_rest(sk.find_bone(side + "LittleProximal")).origin
	var tip := sk.get_bone_global_rest(sk.find_bone(side + "MiddleDistal")).origin
	var center := (hand.origin + index + little + tip) * 0.25
	var axis := (index - little).normalized()
	var out := center - hand.origin
	out = (out - axis * out.dot(axis)).normalized()
	var z := -axis
	var y := z.cross(out).normalized()
	var world := Transform3D(Basis(out, y, z), center)
	return hand.affine_inverse() * world


# Moves the arm so the hand bone ends at hand_target (skeleton space).
# shoulder_dir is the direction from the elbow toward the shoulder, in skeleton space.
static func place_hand(sk: Skeleton3D, side: String, hand_target: Transform3D, shoulder_dir: Vector3) -> void:
	var i_sh := sk.find_bone(side + "Shoulder")
	var i_up := sk.find_bone(side + "UpperArm")
	var i_lo := sk.find_bone(side + "LowerArm")
	var i_ha := sk.find_bone(side + "Hand")
	var sh_rest := sk.get_bone_global_rest(i_sh)
	var up_rest := sk.get_bone_global_rest(i_up)
	var lo_rest := sk.get_bone_global_rest(i_lo)
	var ha_rest := sk.get_bone_global_rest(i_ha)
	var upper_len := up_rest.origin.distance_to(lo_rest.origin)
	var turn := hand_target.basis.orthonormalized() * ha_rest.basis.orthonormalized().inverse()
	var lo_basis := turn * lo_rest.basis.orthonormalized()
	var elbow := hand_target.origin - turn * (ha_rest.origin - lo_rest.origin)
	var up_dir := -shoulder_dir.normalized()
	var root := elbow - up_dir * upper_len
	var fore_dir := (hand_target.origin - elbow).normalized()
	var rest_up_dir := (lo_rest.origin - up_rest.origin).normalized()
	var rest_fore_dir := (ha_rest.origin - lo_rest.origin).normalized()
	var up_basis := _map_frame(rest_up_dir, rest_fore_dir, up_dir, fore_dir) * up_rest.basis.orthonormalized()
	var sh_basis := sh_rest.basis.orthonormalized()
	var up_local_pos := sk.get_bone_rest(i_up).origin
	sk.set_bone_pose_position(i_sh, root - sh_basis * up_local_pos)
	sk.set_bone_pose_rotation(i_sh, sk.get_bone_rest(i_sh).basis.get_rotation_quaternion())
	sk.set_bone_pose_rotation(i_up, (sh_basis.inverse() * up_basis).orthonormalized().get_rotation_quaternion())
	sk.set_bone_pose_rotation(i_lo, (up_basis.inverse() * lo_basis).orthonormalized().get_rotation_quaternion())
	sk.set_bone_pose_rotation(i_ha, sk.get_bone_rest(i_ha).basis.get_rotation_quaternion())


static func reset_arm(sk: Skeleton3D, side: String) -> void:
	if sk == null:
		return
	for part in ["Shoulder", "UpperArm", "LowerArm", "Hand"]:
		var i := sk.find_bone(side + part)
		if i >= 0:
			sk.set_bone_pose(i, sk.get_bone_rest(i))


static func arm_at_rest(sk: Skeleton3D, side: String) -> bool:
	for part in ["Shoulder", "UpperArm", "LowerArm", "Hand"]:
		var i := sk.find_bone(side + part)
		if i < 0:
			return false
		if not sk.get_bone_pose(i).is_equal_approx(sk.get_bone_rest(i)):
			return false
	return true


static func hand_pose(sk: Skeleton3D, side: String) -> Transform3D:
	return sk.get_bone_global_pose(sk.find_bone(side + "Hand"))


# Rotation that takes the frame (a, b) onto the frame (c, d). a and c are the main axes.
static func _map_frame(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Basis:
	var n1 := a.cross(b)
	var n2 := c.cross(d)
	if n1.length() < 0.0001 or n2.length() < 0.0001:
		return Basis(Quaternion(a, c))
	n1 = n1.normalized()
	n2 = n2.normalized()
	var from := Basis(a, n1, a.cross(n1))
	var to := Basis(c, n2, c.cross(n2))
	return to * from.inverse()
