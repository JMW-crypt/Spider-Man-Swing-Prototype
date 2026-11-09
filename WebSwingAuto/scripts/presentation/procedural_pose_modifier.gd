extends SkeletonModifier3D

# Layers procedural limb aiming on top of whatever the AnimationTree played this
# frame. Each limb (arm or leg) is aimed by rotating its upper bone so the limb
# points along a world-space direction, then its lower bone for the elbow/knee.
# Works with any rest orientation because it measures the bones it rotates.

const LIMBS := {
	"right_arm": ["mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand"],
	"left_arm": ["mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand"],
	"right_leg": ["mixamorig_RightUpLeg", "mixamorig_RightLeg", "mixamorig_RightFoot"],
	"left_leg": ["mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_LeftFoot"],
}
const SPINE_BONE := "mixamorig_Spine1"

var bone_ids: Dictionary = {}       # limb -> [upper, lower, end]
var spine_id := -1
# limb -> {"upper": Vector3 (world dir), "lower": Vector3 (world dir), "weight": float}
var limb_targets: Dictionary = {}
var spine_lean := Quaternion.IDENTITY   # world-space extra rotation
var spine_weight := 0.0

func bind(skeleton: Skeleton3D) -> bool:
	bone_ids.clear()
	for limb in LIMBS:
		var names: Array = LIMBS[limb]
		var ids: Array[int] = []
		for bone_name in names:
			var id: int = skeleton.find_bone(bone_name)
			if id < 0:
				return false
			ids.append(id)
		bone_ids[limb] = ids
		limb_targets[limb] = {"upper": Vector3.ZERO, "lower": Vector3.ZERO, "weight": 0.0}
	spine_id = skeleton.find_bone(SPINE_BONE)
	return true

func set_limb(limb: String, upper_world: Vector3, lower_world: Vector3, weight: float) -> void:
	if not limb_targets.has(limb):
		return
	var target: Dictionary = limb_targets[limb]
	target["upper"] = upper_world
	target["lower"] = lower_world
	target["weight"] = clampf(weight, 0.0, 1.0)

func set_spine(lean_world: Quaternion, weight: float) -> void:
	spine_lean = lean_world
	spine_weight = clampf(weight, 0.0, 1.0)

func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or bone_ids.is_empty():
		return
	var to_skeleton: Basis = skeleton.global_transform.basis.orthonormalized().inverse()
	if spine_id >= 0 and spine_weight > 0.001:
		var lean_local := Quaternion(to_skeleton * Basis(spine_lean) * to_skeleton.inverse())
		_rotate_bone_global(skeleton, spine_id, Quaternion.IDENTITY.slerp(lean_local, spine_weight))
	for limb in bone_ids:
		var target: Dictionary = limb_targets[limb]
		var weight: float = target["weight"]
		if weight <= 0.001:
			continue
		var ids: Array = bone_ids[limb]
		var upper_dir: Vector3 = target["upper"]
		var lower_dir: Vector3 = target["lower"]
		if upper_dir.length_squared() < 0.0001:
			continue
		if lower_dir.length_squared() < 0.0001:
			lower_dir = upper_dir
		_aim_bone(skeleton, ids[0], ids[1], (to_skeleton * upper_dir).normalized(), weight)
		_aim_bone(skeleton, ids[1], ids[2], (to_skeleton * lower_dir).normalized(), weight)

func _aim_bone(skeleton: Skeleton3D, bone: int, child: int, direction: Vector3, weight: float) -> void:
	var bone_pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var child_pose: Transform3D = skeleton.get_bone_global_pose(child)
	var current: Vector3 = child_pose.origin - bone_pose.origin
	if current.length_squared() < 0.0000001:
		return
	current = current.normalized()
	if current.dot(direction) > 0.9999:
		return
	var arc := Quaternion(current, direction)
	_rotate_bone_global(skeleton, bone, Quaternion.IDENTITY.slerp(arc, weight))

func _rotate_bone_global(skeleton: Skeleton3D, bone: int, rotation_skeleton_space: Quaternion) -> void:
	var bone_pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var new_basis: Basis = Basis(rotation_skeleton_space) * bone_pose.basis
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_basis := Basis.IDENTITY
	if parent >= 0:
		parent_basis = skeleton.get_bone_global_pose(parent).basis
	var local_basis: Basis = parent_basis.inverse() * new_basis
	skeleton.set_bone_pose_rotation(bone, local_basis.get_rotation_quaternion())
