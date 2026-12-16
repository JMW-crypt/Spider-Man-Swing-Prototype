class_name MixamoHeroPresentation
extends Node3D

const CHARACTER_SCENE_PATH := "res://local_reference/Character/Ch44_nonPBR.fbx"
# The body mesh is renamed to this on load so code and tests don't depend on
# whatever the imported model called it ("Ch44", "unamed", ...).
const BODY_MESH_NAME := "HeroBody"
const ANIMATION_ROOT_PATH := "res://local_reference/Animations/ActionAdventure/"
const DOUBLE_JUMP_FLIP_ANIMATION_PATH := (
	"res://local_reference/Animations/Extra/RunningForwardFlip.fbx"
)
const ANIMATION_SOURCES := {
	"idle": "idle.fbx",
	"walk": "walking.fbx",
	"run": "running.fbx",
	"jump": "jumping up.fbx",
	"fall": "falling idle.fbx",
	"landing": "hard landing.fbx",
	"crawl_left": "crouched sneaking left.fbx",
	"crawl_right": "crouched sneaking right.fbx",
	"swing_release": "jumping up.fbx"
}
const DOUBLE_JUMP_FLIP_STATE := "double_jump_flip"
# Optional Mixamo "Superhero" pack. Any clip that is missing is simply skipped
# and the older clip (or the procedural pose layer) is used instead.
const SUPERHERO_ANIMATION_PATH := "res://local_reference/Animations/Superhero/"
const SUPERHERO_SOURCES := {
	"sh_swing": ["Swinging.fbx", true],
	"sh_swing_start": ["Start Swinging.fbx", false],
	"sh_swing_land": ["Swing To Land.fbx", false],
	"sh_swing_into_wall": ["Swing Into Wall.fbx", false],
	"sh_wall_run": ["Wall Run.fbx", true],
	"sh_low_crawl": ["Low Crawl.fbx", true],
	"sh_jump": ["Jumping.fbx", false],
	"sh_jump_over": ["Jump Over.fbx", false],
	"sh_stylish_flip": ["Stylish Flip.fbx", false],
	"sh_drop_kick": ["Drop Kick.fbx", false],
	"sh_flip_kick": ["Flip Kick.fbx", false],
	"sh_knee_combo": ["Flying Knee Punch Combo.fbx", false],
	"sh_getting_thrown": ["Getting Thrown.fbx", false],
}
# Combat move (from CombatController.pose_action) -> Superhero clip.
const COMBAT_ACTION_CLIPS := {
	"finisher": "sh_knee_combo",
	"air_spike": "sh_knee_combo",
	"launcher": "sh_flip_kick",
	"air_kick": "sh_flip_kick",
	"dive_kick": "sh_drop_kick",
	"dodge": "sh_stylish_flip",
	"leap": "sh_jump_over",
	"hurt": "sh_getting_thrown",
}
const ACTION_STATE := "action"
# Vault over the top of a wall (Jump Over). Only used when cresting a ledge.
const LEDGE_VAULT_STATE := "ledge_vault"
# Clip retiming baked in at load: [lead-in trim, speed].
#   "none"    keep the whole clip
#   "motion"  skip the still frames before the move actually starts
#   "takeoff" start at the bottom of the crouch (physics already launched us)
const CLIP_RETIME := {
	"sh_swing": ["none", 1.15],
	"sh_swing_start": ["motion", 1.5],
	"sh_swing_land": ["motion", 1.5],
	"sh_swing_into_wall": ["motion", 1.6],
	"sh_wall_run": ["none", 1.2],
	"sh_jump": ["takeoff", 1.5],
	"sh_jump_over": ["takeoff", 1.5],
	"sh_stylish_flip": ["motion", 1.4],
	"sh_drop_kick": ["motion", 1.0],
	"sh_flip_kick": ["motion", 1.0],
	"sh_knee_combo": ["motion", 1.0],
	"sh_getting_thrown": ["motion", 1.2],
}
# Clips from the animation pipeline (assets/animations/hero/godot_ready/).
# Bones there use Godot humanoid names; they're mapped back to this rig's Mixamo
# names at load. Missing files are skipped and the older clips stay in use.
const PIPELINE_ROOT := "res://assets/animations/hero/godot_ready/"
const PipelineConverterScript = preload("res://tools/animation_pipeline/convert_hero_animations.gd")
const PIPELINE_SOURCES := {
	# clip name: [file, loops, speed]
	"pipe_ninja_idle": ["hero_ninja_idle.glb", true, 1.0],
	"pipe_crouched_idle": ["hero_crouched_idle.glb", true, 1.0],
	"pipe_jog": ["hero_jog.glb", true, 1.0],
	"pipe_ninja_run": ["hero_ninja_run.glb", true, 1.0],
	"pipe_skid_stop": ["hero_skid_stop.glb", false, 1.3],
}
const SKID_STOP_STATE := "skid_stop"
const CROUCH_IDLE_STATE := "crouch_idle"
# Skid when running at least this fast and the body has nearly stopped.
const SKID_MIN_SPEED := 9.0
const SKID_STOP_SPEED := 2.5
# Drop into the crouched idle after standing still this long.
const CROUCH_IDLE_DELAY := 4.0
const BASE_RETIME := {
	"landing": ["none", 1.6],
}
const RETIME_SAMPLE_RATE := 30.0
# Combat clips play over (move duration x this), then finish out if you stand still.
const COMBAT_CLIP_TIME_FACTOR := 1.4
# Low Crawl laid flat against the wall: hips centred on the body, belly to the wall.
const WALL_CRAWL_BODY_OFFSET := Vector3(0.0, 0.0, 0.45)
const CHARACTER_ROOT_OFFSET := Vector3(0.0, -0.95, 0.0)
# Plain painted outfit on the stock Mixamo model (no logo, no pattern): teal
# body, amber gloves and belt, charcoal boots. Colours come from HeroIdentity.
const SUIT_ENABLED := true
const SUIT_BODY := HeroIdentity.TEAL
const SUIT_ACCENT := HeroIdentity.AMBER
const SUIT_TRIM := HeroIdentity.CHARCOAL
const SUIT_WAIST_HEIGHT := 0.5     # fraction of body height, measured in the rest pose
const SUIT_BELT_HALF_BAND := 0.025 # belt thickness either side of the waist
const SUIT_BOOT_HEIGHT := 0.07     # fraction of body height where the boots end
const SUIT_GLOVE_REACH := 0.78     # fraction of half arm span where the gloves start
const TRAVERSAL_STATES := [
	"idle",
	"run",
	"sprint",
	"jump",
	"fall",
	"landing",
	"wall_crawl",
	"wall_run",
	"swing",
	"swing_release"
]
const MIXAMO_MODEL_FORWARD_YAW_OFFSET := PI
const MIXAMO_HIPS_BONE := "mixamorig_Hips"
const MIXAMO_RIGHT_HAND_BONE := "mixamorig_RightHand"
const ANIMATION_LIBRARY_NAME := "mixamo"
const RUN_BLEND_PATH := "parameters/run/blend_position"
const WALL_CRAWL_BLEND_PATH := "parameters/wall_crawl/blend_position"
const SPRINT_ANIMATION_SPEED_SCALE := 1.25
const ComicVisualTuningScript = preload(
	"res://scripts/presentation/comic_visual_tuning.gd"
)
const ProceduralPoseModifierScript = preload(
	"res://scripts/presentation/procedural_pose_modifier.gd"
)
const SuitTintScript = preload("res://scripts/presentation/suit_tint.gd")
const POSE_LIMBS := ["right_arm", "left_arm", "right_leg", "left_leg"]

var character_root: Node3D
var model_orientation_root: Node3D
var character_skeleton: Skeleton3D
var character_animation_player: AnimationPlayer
var animation_tree: AnimationTree
var state_playback: AnimationNodeStateMachinePlayback
var web_hand_attachment: BoneAttachment3D
var visual_lean := Vector3.ZERO
var previous_airborne := false
var previous_web_attached := false
var flip_animation_available := false
var flip_source_animation_name: StringName = &""
var flip_source_animation_length: float = 0.0
var flip_source_loop_mode: int = Animation.LOOP_NONE
var flip_source_skeleton_bone_count: int = 0
var flip_source_root_motion_track_count: int = 0
var flip_source_root_rotation_track_count: int = 0
var flip_root_motion_tracks_removed: int = 0
var comic_original_materials: Dictionary = {}
var comic_outline_instances: Array[MeshInstance3D] = []
var comic_outline_material: ShaderMaterial
var pose_modifier
var superhero_clips: Dictionary = {}
var previous_wall_active := false
var airborne_from_swing := false
var last_combat_action := ""
var pose_state: Dictionary = {}
var pose_spine := Quaternion.IDENTITY
var pose_spine_weight := 0.0
var visual_rotation := Quaternion.IDENTITY
var crawl_roll := 0.0
var action_hold := 0.0
var ledge_vault_requested := false
var previous_ground_speed := 0.0
var idle_time := 0.0
var suit_tint = SuitTintScript.new()

func initialize() -> bool:
	var character_scene := ResourceLoader.load(CHARACTER_SCENE_PATH) as PackedScene
	if character_scene == null:
		push_warning("Mixamo character scene is unavailable; using the procedural character.")
		return false

	character_root = character_scene.instantiate() as Node3D
	if character_root == null:
		push_error("The Mixamo character scene root is not a Node3D.")
		return false
	character_root.name = "Ch44Visual"
	character_root.position = CHARACTER_ROOT_OFFSET
	model_orientation_root = Node3D.new()
	model_orientation_root.name = "ModelForwardCorrection"
	model_orientation_root.rotation.y = MIXAMO_MODEL_FORWARD_YAW_OFFSET
	add_child(model_orientation_root)
	model_orientation_root.add_child(character_root)

	character_skeleton = character_root.find_child("Skeleton3D", true, false) as Skeleton3D
	character_animation_player = character_root.find_child(
		"AnimationPlayer",
		true,
		false
	) as AnimationPlayer
	if character_skeleton == null or character_animation_player == null:
		push_error("The Mixamo character scene is missing its Skeleton3D or AnimationPlayer.")
		character_root.queue_free()
		character_root = null
		return false

	character_animation_player.root_node = NodePath("..")
	var body_meshes := character_skeleton.find_children("*", "MeshInstance3D", true, false)
	if not body_meshes.is_empty():
		body_meshes[0].name = BODY_MESH_NAME
	if SUIT_ENABLED:
		_apply_suit()
	if not _build_retargeted_animation_library():
		model_orientation_root.queue_free()
		model_orientation_root = null
		character_root = null
		return false
	if not _create_web_hand_attachment():
		model_orientation_root.queue_free()
		model_orientation_root = null
		character_root = null
		return false
	_create_animation_tree()
	_create_pose_modifier()
	return true

# Rebuilds each body mesh with per-vertex suit colours (worked out from the
# rest/T-pose position, so the colours stay put when the body animates) and
# gives it a flat material that uses those colours.
func _apply_suit() -> void:
	var suit_material := StandardMaterial3D.new()
	suit_material.resource_name = "Hero_Outfit"
	suit_material.vertex_color_use_as_albedo = true
	suit_material.albedo_color = Color.WHITE
	suit_material.roughness = 0.55
	for mesh_node in character_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		var source_mesh := mesh_instance.mesh
		if source_mesh == null:
			continue
		var bounds: AABB = source_mesh.get_aabb()
		var height: float = maxf(bounds.size.y, 0.01)
		var half_span: float = maxf(bounds.size.x * 0.5, 0.01)
		var center_x: float = bounds.position.x + bounds.size.x * 0.5
		var suited := ArrayMesh.new()
		for surface_index in range(source_mesh.get_surface_count()):
			var arrays: Array = source_mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors := PackedColorArray()
			colors.resize(vertices.size())
			for i in range(vertices.size()):
				var vertex: Vector3 = vertices[i]
				var body_height: float = (vertex.y - bounds.position.y) / height
				var reach: float = absf(vertex.x - center_x) / half_span
				var color: Color = SUIT_BODY
				if reach > SUIT_GLOVE_REACH:
					color = SUIT_ACCENT
				elif body_height < SUIT_BOOT_HEIGHT:
					color = SUIT_TRIM
				elif absf(body_height - SUIT_WAIST_HEIGHT) < SUIT_BELT_HALF_BAND:
					color = SUIT_ACCENT
				colors[i] = color.srgb_to_linear()
			arrays[Mesh.ARRAY_COLOR] = colors
			var flags: int = 0
			var bones = arrays[Mesh.ARRAY_BONES]
			if bones != null and vertices.size() > 0 and bones.size() == vertices.size() * 8:
				flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			suited.add_surface_from_arrays(
				source_mesh.surface_get_primitive_type(surface_index),
				arrays,
				[],
				{},
				flags
			)
			suited.surface_set_material(surface_index, suit_material)
		mesh_instance.mesh = suited
		for surface_index in range(suited.get_surface_count()):
			mesh_instance.set_surface_override_material(surface_index, suit_material)

func _create_pose_modifier() -> void:
	pose_modifier = ProceduralPoseModifierScript.new()
	pose_modifier.name = "ProceduralPose"
	character_skeleton.add_child(pose_modifier)
	if not pose_modifier.bind(character_skeleton):
		push_warning("Procedural pose layer disabled: Mixamo limb bones not found.")
		pose_modifier.queue_free()
		pose_modifier = null
		return
	for limb in POSE_LIMBS:
		pose_state[limb] = {"upper": Vector3.DOWN, "lower": Vector3.DOWN, "weight": 0.0}

func _bone_world_position(bone_name: String) -> Vector3:
	var id: int = character_skeleton.find_bone(bone_name)
	if id < 0:
		return character_skeleton.global_position
	return character_skeleton.global_transform * character_skeleton.get_bone_global_pose(id).origin

# Procedural layer over the clips: web arm reaches for the anchor, legs trail
# and tuck through the swing arc, and combat moves get punches/kicks/web shots.
# inputs: forward, velocity, web_active, web_anchor, action, progress, action_target
func update_pose_layer(delta: float, inputs: Dictionary) -> void:
	if pose_modifier == null:
		return
	var forward: Vector3 = inputs.get("forward", Vector3.FORWARD)
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var up := Vector3.UP
	var right: Vector3 = forward.cross(up).normalized()
	var velocity: Vector3 = inputs.get("velocity", Vector3.ZERO)
	var action: String = inputs.get("action", "")
	var progress: float = inputs.get("progress", -1.0)
	var strike := 0.0
	if progress >= 0.0:
		strike = smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.75, 1.0, progress))
	var targets: Dictionary = {}
	var spine_target := Quaternion.IDENTITY
	var spine_weight := 0.0

	if inputs.get("web_active", false) and superhero_clips.has("sh_swing"):
		# The Swinging clip handles the body; only point the web arm at the anchor.
		var clip_anchor: Vector3 = inputs.get("web_anchor", Vector3.ZERO)
		var clip_to_anchor: Vector3 = (clip_anchor - _bone_world_position("mixamorig_RightArm")).normalized()
		targets["right_arm"] = [clip_to_anchor, clip_to_anchor, 0.85]
	elif action != "" and superhero_clips.has(COMBAT_ACTION_CLIPS.get(action, "")):
		pass  # A Superhero clip is animating this move.
	elif inputs.get("web_active", false):
		var anchor: Vector3 = inputs.get("web_anchor", Vector3.ZERO)
		var to_anchor: Vector3 = (anchor - _bone_world_position("mixamorig_RightArm")).normalized()
		targets["right_arm"] = [to_anchor, to_anchor, 0.95]
		var speed: float = velocity.length()
		var trail: float = clampf(speed / 60.0, 0.0, 1.0)
		var travel: Vector3 = velocity / speed if speed > 1.0 else forward
		var rising: float = clampf(velocity.y / 18.0, 0.0, 1.0)
		var trail_upper: Vector3 = (-up - travel * (0.35 + 0.5 * trail)).normalized()
		var trail_lower: Vector3 = (-up * 0.7 - travel * (0.6 + 0.6 * trail)).normalized()
		var tuck_upper: Vector3 = (-up * 0.55 + forward * 0.8).normalized()
		var tuck_lower: Vector3 = (-up - forward * 0.25).normalized()
		var upper: Vector3 = trail_upper.lerp(tuck_upper, rising).normalized()
		var lower: Vector3 = trail_lower.lerp(tuck_lower, rising).normalized()
		targets["left_leg"] = [(upper - right * 0.1).normalized(), lower, 0.75]
		targets["right_leg"] = [(upper + right * 0.1 + forward * 0.2).normalized(), lower, 0.75]
		targets["left_arm"] = [(-up * 0.35 - right * 0.85 - forward * 0.15).normalized(), (-up * 0.2 - right * 0.8 + forward * 0.3).normalized(), 0.55]
		spine_target = Quaternion(right, -0.25 * trail)
		spine_weight = 0.6
	elif action != "" and progress >= 0.0:
		var guard_upper: Vector3 = (forward * 0.55 - up * 0.45).normalized()
		var guard_lower: Vector3 = (forward * 0.35 + up * 0.8).normalized()
		var target_dir: Vector3 = forward
		var action_target: Vector3 = inputs.get("action_target", Vector3.ZERO)
		if action_target != Vector3.ZERO:
			target_dir = (action_target - _bone_world_position("mixamorig_LeftArm")).normalized()
		match action:
			"jab", "air_jab":
				targets["left_arm"] = [forward, forward, strike]
				targets["right_arm"] = [guard_upper, guard_lower, 0.6]
				spine_target = Quaternion(up, 0.25 * strike)
				spine_weight = 1.0
			"cross", "air_cross", "yank_bash":
				targets["right_arm"] = [forward, forward, strike]
				targets["left_arm"] = [guard_upper, guard_lower, 0.6]
				spine_target = Quaternion(up, -0.35 * strike)
				spine_weight = 1.0
			"hook":
				var hook: Vector3 = (forward * 0.6 - right * 0.8).normalized()
				targets["right_arm"] = [hook, (forward - right * 0.2).normalized(), strike]
				targets["left_arm"] = [guard_upper, guard_lower, 0.6]
				spine_target = Quaternion(up, 0.5 * strike)
				spine_weight = 1.0
			"finisher", "air_kick":
				var kick: Vector3 = (forward + up * 0.35).normalized()
				targets["right_leg"] = [kick, kick, strike]
				targets["left_arm"] = [(-forward * 0.4 - up * 0.6 - right * 0.4).normalized(), Vector3.ZERO, 0.5 * strike]
				spine_target = Quaternion(right, 0.3 * strike)
				spine_weight = 1.0
			"launcher":
				var rise: Vector3 = (forward * 0.35 + up).normalized()
				targets["right_leg"] = [rise, rise, strike]
				spine_target = Quaternion(right, 0.45 * strike)
				spine_weight = 1.0
			"air_spike":
				var slam: Vector3 = (forward * 0.5 - up).normalized()
				var wind: Vector3 = (up + forward * 0.2).normalized()
				var arm_dir: Vector3 = wind.lerp(slam, smoothstep(0.2, 0.5, progress)).normalized()
				targets["right_arm"] = [arm_dir, arm_dir, 0.95]
				targets["left_arm"] = [arm_dir, arm_dir, 0.95]
			"dive_kick":
				var dive: Vector3 = (forward * 0.75 - up * 0.65).normalized()
				targets["right_leg"] = [dive, dive, 0.95]
				targets["left_leg"] = [(-up * 0.5 + forward * 0.2).normalized(), (-up * 0.6 - forward * 0.8).normalized(), 0.85]
				targets["right_arm"] = [(-forward * 0.7 + up * 0.4 + right * 0.3).normalized(), Vector3.ZERO, 0.7]
				targets["left_arm"] = [(-forward * 0.7 + up * 0.4 - right * 0.3).normalized(), Vector3.ZERO, 0.7]
			"web_shot":
				targets["left_arm"] = [target_dir, target_dir, maxf(strike, 0.8 * (1.0 - progress))]
			"yank":
				var pull: float = smoothstep(0.25, 0.8, progress)
				targets["right_arm"] = [target_dir, target_dir.lerp(-forward + up * 0.3, pull).normalized(), 0.95]
				spine_target = Quaternion(right, 0.3 * pull)
				spine_weight = 1.0
			"grab", "throw":
				var overhead: Vector3 = (up + forward * 0.25).normalized()
				targets["right_arm"] = [overhead, overhead, 0.9]
				targets["left_arm"] = [overhead, overhead, 0.9]
			"dodge":
				spine_target = Quaternion(right, 0.35) * Quaternion(forward, 0.25)
				spine_weight = 1.0 - progress
			"hurt":
				spine_target = Quaternion(right, 0.5)
				spine_weight = 1.0 - progress
				targets["right_arm"] = [(forward * 0.3 + up * 0.5 + right * 0.4).normalized(), Vector3.ZERO, 0.5]
				targets["left_arm"] = [(forward * 0.3 + up * 0.5 - right * 0.4).normalized(), Vector3.ZERO, 0.5]
			"leap":
				targets["right_leg"] = [(forward * 0.7 - up * 0.4).normalized(), (-up - forward * 0.3).normalized(), 0.8]
				targets["left_leg"] = [(forward * 0.5 - up * 0.6).normalized(), (-up - forward * 0.5).normalized(), 0.8]

	var rate: float = 30.0 * delta
	var blend: float = 1.0 - exp(-28.0 * delta)
	for limb in POSE_LIMBS:
		var state: Dictionary = pose_state[limb]
		var target_weight := 0.0
		if targets.has(limb):
			var target: Array = targets[limb]
			target_weight = target[2]
			var upper_target: Vector3 = target[0]
			var lower_target: Vector3 = target[1]
			if lower_target.length_squared() < 0.0001:
				lower_target = upper_target
			state["upper"] = Vector3(state["upper"]).lerp(upper_target, blend).normalized()
			state["lower"] = Vector3(state["lower"]).lerp(lower_target, blend).normalized()
		state["weight"] = move_toward(float(state["weight"]), target_weight, rate)
		pose_modifier.set_limb(limb, state["upper"], state["lower"], state["weight"])
	pose_spine = pose_spine.slerp(spine_target, blend)
	pose_spine_weight = move_toward(pose_spine_weight, spine_weight, rate)
	pose_modifier.set_spine(pose_spine, pose_spine_weight)

func set_comic_visual_mode(
	enabled: bool,
	tuning: ComicVisualTuningScript
) -> void:
	if character_root == null:
		return
	# Put the hero back to its Flow colours before the materials are swapped
	# (toon materials copy their colour from the source), then tint again below.
	var kept_tint: float = suit_tint.amount
	suit_tint.apply(0.0)
	if enabled and comic_outline_material == null:
		comic_outline_material = tuning.create_outline_material(
			tuning.character_outline_width_px,
			tuning.character_outline_color
		)
	var character_meshes: Array[Node] = character_root.find_children(
		"*",
		"MeshInstance3D",
		true,
		false
	)
	for mesh_node in character_meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if (
			mesh_instance == null
			or mesh_instance.mesh == null
			or mesh_instance.name.ends_with("ComicOutline")
		):
			continue
		_store_original_materials(mesh_instance)
		if enabled:
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var source_material: Material = mesh_instance.get_active_material(
					surface_index
				)
				mesh_instance.set_surface_override_material(
					surface_index,
					tuning.create_toon_material(source_material)
				)
			_ensure_outline_instance(mesh_instance)
		else:
			_restore_original_materials(mesh_instance)
	for outline_instance in comic_outline_instances:
		if is_instance_valid(outline_instance):
			outline_instance.visible = enabled
	suit_tint.register_tree(character_root)
	suit_tint.apply(kept_tint)

# Surge form tint: the hero's materials tween to electric gold and back to the teal Flow look.
# Works with comic mode on or off and does nothing when the model is missing.
func set_suit_surge(surge: bool, tween_seconds: float = 0.15, immediate: bool = false) -> void:
	if character_root == null:
		return
	suit_tint.register_tree(character_root)
	suit_tint.set_target(surge, tween_seconds, immediate)

func _process(delta: float) -> void:
	if character_root != null:
		suit_tint.step(delta)

func _store_original_materials(mesh_instance: MeshInstance3D) -> void:
	var mesh_id: int = mesh_instance.get_instance_id()
	if comic_original_materials.has(mesh_id):
		return
	var materials: Array[Material] = []
	for surface_index in range(mesh_instance.mesh.get_surface_count()):
		materials.append(mesh_instance.get_surface_override_material(surface_index))
	comic_original_materials[mesh_id] = {
		"mesh": mesh_instance,
		"materials": materials
	}

func _restore_original_materials(mesh_instance: MeshInstance3D) -> void:
	var mesh_id: int = mesh_instance.get_instance_id()
	if not comic_original_materials.has(mesh_id):
		return
	var original: Dictionary = comic_original_materials[mesh_id]
	var materials: Array = original["materials"]
	for surface_index in range(materials.size()):
		mesh_instance.set_surface_override_material(
			surface_index,
			materials[surface_index]
		)

func _ensure_outline_instance(source_mesh: MeshInstance3D) -> void:
	for outline_instance in comic_outline_instances:
		if is_instance_valid(outline_instance) and outline_instance.name == (
			source_mesh.name + "ComicOutline"
		):
			return
	var outline_instance := source_mesh.duplicate() as MeshInstance3D
	if outline_instance == null:
		push_error("Could not create a comic outline for " + source_mesh.name)
		return
	outline_instance.name = source_mesh.name + "ComicOutline"
	outline_instance.material_override = comic_outline_material
	outline_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	source_mesh.get_parent().add_child(outline_instance)
	comic_outline_instances.append(outline_instance)

# Building the library (retargeting + retiming ~40 clips) took ~2.6 s of every
# startup. The finished library is cached in user:// and reused while the
# presentation script, the engine version and every source clip are unchanged.
const ANIMATION_CACHE_PATH := "user://anim_cache/hero_animations.res"
# Bump to invalidate every cached library on disk (v2: clips renamed hero_*).
const ANIMATION_CACHE_VERSION := 2
const FLIP_CACHE_FIELDS := [
	"flip_animation_available", "flip_source_animation_name", "flip_source_animation_length",
	"flip_source_loop_mode", "flip_source_skeleton_bone_count",
	"flip_source_root_motion_track_count", "flip_source_root_rotation_track_count",
	"flip_root_motion_tracks_removed",
]
var use_animation_cache := true
var animation_cache_hit := false

func _animation_cache_key() -> String:
	var parts: PackedStringArray = [Engine.get_version_info()["string"], CHARACTER_SCENE_PATH, "v%d" % ANIMATION_CACHE_VERSION]
	var script_path: String = get_script().resource_path
	parts.append(FileAccess.get_file_as_string(script_path).md5_text())
	var sources: PackedStringArray = [DOUBLE_JUMP_FLIP_ANIMATION_PATH]
	for animation_name in ANIMATION_SOURCES:
		sources.append(ANIMATION_ROOT_PATH + ANIMATION_SOURCES[animation_name])
	for clip_name in SUPERHERO_SOURCES:
		sources.append(SUPERHERO_ANIMATION_PATH + String(SUPERHERO_SOURCES[clip_name][0]))
	for clip_name in PIPELINE_SOURCES:
		sources.append(PIPELINE_ROOT + String(PIPELINE_SOURCES[clip_name][0]))
	for source in sources:
		var stamp := "missing"
		if FileAccess.file_exists(source):
			stamp = "%d" % FileAccess.get_modified_time(source)
		parts.append("%s=%s" % [source, stamp])
	return "|".join(parts).md5_text()

func _load_cached_animation_library(key: String) -> bool:
	if not use_animation_cache or not ResourceLoader.exists(ANIMATION_CACHE_PATH):
		return false
	var cached = ResourceLoader.load(ANIMATION_CACHE_PATH, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE)
	if not (cached is AnimationLibrary) or String(cached.get_meta("cache_key", "")) != key:
		return false
	if character_animation_player.add_animation_library(ANIMATION_LIBRARY_NAME, cached) != OK:
		return false
	superhero_clips.clear()
	for clip_name in cached.get_meta("superhero_clips", []):
		superhero_clips[clip_name] = true
	var flip_info: Dictionary = cached.get_meta("flip_info", {})
	for field in FLIP_CACHE_FIELDS:
		if flip_info.has(field):
			set(field, flip_info[field])
	animation_cache_hit = true
	return true

func _save_animation_cache(animation_library: AnimationLibrary, key: String) -> void:
	if not use_animation_cache:
		return
	var flip_info := {}
	for field in FLIP_CACHE_FIELDS:
		flip_info[field] = get(field)
	animation_library.set_meta("cache_key", key)
	animation_library.set_meta("superhero_clips", superhero_clips.keys())
	animation_library.set_meta("flip_info", flip_info)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ANIMATION_CACHE_PATH.get_base_dir()))
	var error := ResourceSaver.save(animation_library, ANIMATION_CACHE_PATH, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_warning("Could not cache the hero animations (error %d); they'll be rebuilt next launch." % error)

func _build_retargeted_animation_library() -> bool:
	var cache_key := _animation_cache_key()
	if _load_cached_animation_library(cache_key):
		return true
	var animation_library := AnimationLibrary.new()
	for animation_name in ANIMATION_SOURCES:
		var source_path: String = ANIMATION_ROOT_PATH + ANIMATION_SOURCES[animation_name]
		var source_scene := ResourceLoader.load(source_path) as PackedScene
		if source_scene == null:
			push_error("Could not import Mixamo animation source: " + source_path)
			return false
		var source_root := source_scene.instantiate()
		var source_player := source_root.find_child(
			"AnimationPlayer",
			true,
			false
		) as AnimationPlayer
		if source_player == null or not source_player.has_animation(&"mixamo_com"):
			push_error("Mixamo animation source has no 'mixamo_com' clip: " + source_path)
			source_root.free()
			return false
		var source_animation := source_player.get_animation(&"mixamo_com")
		var retargeted_animation := source_animation.duplicate(true) as Animation
		source_root.free()
		if retargeted_animation == null:
			push_error("Could not duplicate Mixamo animation: " + source_path)
			return false
		_strip_root_motion(retargeted_animation)
		if not _animation_tracks_match_skeleton(retargeted_animation, source_path):
			return false
		retargeted_animation.loop_mode = (
			Animation.LOOP_LINEAR
			if animation_name in ["idle", "walk", "run", "fall", "crawl_left", "crawl_right"]
			else Animation.LOOP_NONE
		)
		var add_error := animation_library.add_animation(animation_name, retargeted_animation)
		if add_error != OK:
			push_error("Could not add retargeted Mixamo animation '%s' (error %d)." % [
				animation_name,
				add_error
			])
			return false
	var library_error := character_animation_player.add_animation_library(
		ANIMATION_LIBRARY_NAME,
		animation_library
	)
	if library_error != OK:
		push_error(
			"Could not attach the retargeted Mixamo animation library (error %d)."
			% library_error
		)
		return false
	_load_double_jump_flip_animation(animation_library)
	_load_superhero_animations(animation_library)
	_load_pipeline_animations(animation_library)
	for base_name in BASE_RETIME:
		if animation_library.has_animation(base_name):
			var retimed: Animation = _retime_clip(
				animation_library.get_animation(base_name),
				BASE_RETIME[base_name]
			)
			animation_library.remove_animation(base_name)
			animation_library.add_animation(base_name, retimed)
	_save_animation_cache(animation_library, cache_key)
	return true

static func _retime_clip(animation: Animation, setting: Array) -> Animation:
	var start_time := 0.0
	match String(setting[0]):
		"motion":
			start_time = _motion_start_time(animation)
		"takeoff":
			start_time = _takeoff_time(animation)
	return _retime(animation, start_time, float(setting[1]))

# Resamples a clip from start_time onward with the speed-up baked in.
static func _retime(animation: Animation, start_time: float, speed: float) -> Animation:
	var source_length: float = animation.length
	start_time = clampf(start_time, 0.0, source_length * 0.6)
	speed = maxf(speed, 0.1)
	if start_time <= 0.001 and absf(speed - 1.0) < 0.001:
		return animation
	var result := Animation.new()
	result.length = maxf((source_length - start_time) / speed, 0.05)
	result.loop_mode = animation.loop_mode
	var step: float = 1.0 / RETIME_SAMPLE_RATE
	for track_index in range(animation.get_track_count()):
		var track_type: int = animation.track_get_type(track_index)
		if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var new_track: int = result.add_track(track_type)
		result.track_set_path(new_track, animation.track_get_path(track_index))
		result.track_set_interpolation_type(new_track, animation.track_get_interpolation_type(track_index))
		var t := 0.0
		while true:
			var source_time: float = minf(start_time + t * speed, source_length)
			match track_type:
				Animation.TYPE_POSITION_3D:
					result.position_track_insert_key(new_track, t, animation.position_track_interpolate(track_index, source_time))
				Animation.TYPE_ROTATION_3D:
					result.rotation_track_insert_key(new_track, t, animation.rotation_track_interpolate(track_index, source_time))
				Animation.TYPE_SCALE_3D:
					result.scale_track_insert_key(new_track, t, animation.scale_track_interpolate(track_index, source_time))
			if t >= result.length:
				break
			t = minf(t + step, result.length)
	return result

# First moment the pose clearly leaves its opening frame (skips the idle lead-in).
static func _motion_start_time(animation: Animation) -> float:
	var tracks: Array[int] = []
	for track_index in range(animation.get_track_count()):
		if (
			animation.track_get_type(track_index) == Animation.TYPE_ROTATION_3D
			and animation.track_get_path(track_index).get_subname_count() > 0
		):
			tracks.append(track_index)
	if tracks.is_empty() or animation.length <= 0.0:
		return 0.0
	var step: float = 1.0 / RETIME_SAMPLE_RATE
	var deviations: Array[float] = []
	var maximum := 0.0
	var t := 0.0
	while t <= animation.length:
		var total := 0.0
		for track_index in tracks:
			var first: Quaternion = animation.rotation_track_interpolate(track_index, 0.0)
			var now: Quaternion = animation.rotation_track_interpolate(track_index, t)
			total += first.angle_to(now)
		deviations.append(total)
		maximum = maxf(maximum, total)
		t += step
	if maximum <= 0.0001:
		return 0.0
	for i in range(deviations.size()):
		if deviations[i] > maximum * 0.15:
			return maxf(0.0, (i - 1) * step)
	return 0.0

# Bottom of the jump crouch: the frame the hips sit lowest, early in the clip.
static func _takeoff_time(animation: Animation) -> float:
	for track_index in range(animation.get_track_count()):
		var path: NodePath = animation.track_get_path(track_index)
		if (
			animation.track_get_type(track_index) != Animation.TYPE_POSITION_3D
			or path.get_subname_count() == 0
			or path.get_subname(0) != MIXAMO_HIPS_BONE
		):
			continue
		var step: float = 1.0 / RETIME_SAMPLE_RATE
		var best_time := 0.0
		var best_height := INF
		var t := 0.0
		while t <= animation.length * 0.6:
			var height: float = animation.position_track_interpolate(track_index, t).y
			if height < best_height:
				best_height = height
				best_time = t
			t += step
		return best_time
	return 0.0

func _load_pipeline_animations(animation_library: AnimationLibrary) -> void:
	# Node path of the skeleton as the existing clips address it ("Skeleton3D:...").
	var skeleton_prefix := ""
	if animation_library.has_animation("idle"):
		var idle_animation: Animation = animation_library.get_animation("idle")
		for t in range(idle_animation.get_track_count()):
			var existing := String(idle_animation.track_get_path(t))
			var colon := existing.rfind(":")
			if colon > 0:
				skeleton_prefix = existing.substr(0, colon)
				break
	var humanoid_to_mixamo := {}
	for mixamo_name in PipelineConverterScript.MIXAMO_TO_HUMANOID:
		humanoid_to_mixamo[PipelineConverterScript.MIXAMO_TO_HUMANOID[mixamo_name]] = "mixamorig_" + String(mixamo_name)
	for clip_name in PIPELINE_SOURCES:
		var entry: Array = PIPELINE_SOURCES[clip_name]
		var source_path: String = PIPELINE_ROOT + String(entry[0])
		if not ResourceLoader.exists(source_path):
			continue
		var source_scene := ResourceLoader.load(source_path) as PackedScene
		if source_scene == null:
			push_warning("Could not import pipeline clip: " + source_path)
			continue
		var source_root := source_scene.instantiate()
		var source_player := source_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if source_player == null or source_player.get_animation_list().is_empty():
			source_root.free()
			push_warning("Pipeline clip has no animation: " + source_path)
			continue
		var animation := source_player.get_animation(source_player.get_animation_list()[0]).duplicate(true) as Animation
		# The GLB stores bone positions in the source file's units (~1/194 of this
		# rig's), which put the hips at floor level. Rescale by the rest hip heights.
		var position_scale := 1.0
		var clip_skeletons: Array = source_root.find_children("*", "Skeleton3D", true, false)
		var hero_hips: int = character_skeleton.find_bone(MIXAMO_HIPS_BONE)
		if not clip_skeletons.is_empty() and hero_hips >= 0:
			var clip_skeleton := clip_skeletons[0] as Skeleton3D
			var clip_hips: int = clip_skeleton.find_bone("Hips")
			if clip_hips >= 0:
				var clip_height: float = absf(clip_skeleton.get_bone_rest(clip_hips).origin.y)
				var hero_height: float = absf(character_skeleton.get_bone_rest(hero_hips).origin.y)
				if clip_height > 0.000001 and hero_height > 0.000001:
					position_scale = hero_height / clip_height
		source_root.free()
		if not is_equal_approx(position_scale, 1.0):
			for t in range(animation.get_track_count()):
				if animation.track_get_type(t) == Animation.TYPE_POSITION_3D:
					for k in range(animation.track_get_key_count(t)):
						animation.track_set_key_value(t, k, Vector3(animation.track_get_key_value(t, k)) * position_scale)
		for t in range(animation.get_track_count()):
			var track_path := String(animation.track_get_path(t))
			var colon := track_path.rfind(":")
			if colon < 0:
				continue
			var bone := track_path.substr(colon + 1)
			var node_path := skeleton_prefix if skeleton_prefix != "" else track_path.substr(0, colon)
			animation.track_set_path(t, NodePath(node_path + ":" + String(humanoid_to_mixamo.get(bone, bone))))
		if not _animation_tracks_match_skeleton(animation, source_path, false):
			continue
		_flatten_root_motion(animation)
		animation.loop_mode = Animation.LOOP_LINEAR if bool(entry[1]) else Animation.LOOP_NONE
		if not is_equal_approx(float(entry[2]), 1.0):
			animation = _retime_clip(animation, ["none", float(entry[2])])
		if animation_library.add_animation(clip_name, animation) == OK:
			superhero_clips[clip_name] = true

func _load_superhero_animations(animation_library: AnimationLibrary) -> void:
	for clip_name in SUPERHERO_SOURCES:
		var entry: Array = SUPERHERO_SOURCES[clip_name]
		var source_path: String = SUPERHERO_ANIMATION_PATH + String(entry[0])
		if not ResourceLoader.exists(source_path):
			continue
		var source_scene := ResourceLoader.load(source_path) as PackedScene
		if source_scene == null:
			push_warning("Could not import Superhero clip: " + source_path)
			continue
		var source_root := source_scene.instantiate()
		var source_player := source_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if source_player == null or source_player.get_animation_list().is_empty():
			source_root.free()
			push_warning("Superhero clip has no animation: " + source_path)
			continue
		var source_name: StringName = &"mixamo_com"
		if not source_player.has_animation(source_name):
			source_name = source_player.get_animation_list()[0]
		var animation := source_player.get_animation(source_name).duplicate(true) as Animation
		source_root.free()
		if animation == null or not _animation_tracks_match_skeleton(animation, source_path, false):
			continue
		_flatten_root_motion(animation)
		animation.loop_mode = Animation.LOOP_LINEAR if bool(entry[1]) else Animation.LOOP_NONE
		if CLIP_RETIME.has(clip_name):
			animation = _retime_clip(animation, CLIP_RETIME[clip_name])
		if animation_library.add_animation(clip_name, animation) == OK:
			superhero_clips[clip_name] = true

# Keeps the hips' height (a low crawl stays low, a kick still dips) but removes
# the forward/sideways drift, because the game moves the body, not the clip.
static func _flatten_root_motion(animation: Animation) -> void:
	for track_index in range(animation.get_track_count() - 1, -1, -1):
		var track_path: NodePath = animation.track_get_path(track_index)
		var is_root_node_track: bool = (
			track_path.get_name_count() <= 1
			and track_path.get_subname_count() == 1
			and track_path.get_subname(0) in ["position", "rotation", "scale"]
		)
		if is_root_node_track:
			animation.remove_track(track_index)
			continue
		if (
			animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D
			and track_path.get_subname_count() > 0
			and track_path.get_subname(0) in [MIXAMO_HIPS_BONE, "mixamorig_Root"]
		):
			var key_count: int = animation.track_get_key_count(track_index)
			if key_count == 0:
				continue
			var first: Vector3 = animation.track_get_key_value(track_index, 0)
			for key in range(key_count):
				var value: Vector3 = animation.track_get_key_value(track_index, key)
				animation.track_set_key_value(track_index, key, Vector3(first.x, value.y, first.z))

func has_clip(clip_name: String) -> bool:
	return superhero_clips.has(clip_name)

func _clip_or(clip_name: String, fallback: String) -> String:
	return "mixamo/" + clip_name if superhero_clips.has(clip_name) else fallback

# A state whose looping base clip can be interrupted by a one-shot entry clip
# (Start Swinging before Swinging, Swing Into Wall before wall traversal).
func _with_entry_clip(base: AnimationRootNode, entry_clip: String) -> AnimationRootNode:
	if not superhero_clips.has(entry_clip):
		return base
	var tree := AnimationNodeBlendTree.new()
	tree.add_node("base", base, Vector2(0.0, 0.0))
	tree.add_node("shot", _animation_node("mixamo/" + entry_clip), Vector2(0.0, 200.0))
	var one_shot := AnimationNodeOneShot.new()
	one_shot.fadein_time = 0.08
	one_shot.fadeout_time = 0.25
	tree.add_node("entry", one_shot, Vector2(250.0, 0.0))
	tree.connect_node("entry", 0, "base")
	tree.connect_node("entry", 1, "shot")
	tree.connect_node("output", 0, "entry")
	return tree

func _fire_entry(state_name: String) -> void:
	animation_tree.set(
		"parameters/%s/entry/request" % state_name,
		AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
	)

func _load_double_jump_flip_animation(animation_library: AnimationLibrary) -> void:
	var source_scene := ResourceLoader.load(
		DOUBLE_JUMP_FLIP_ANIMATION_PATH
	) as PackedScene
	if source_scene == null:
		push_warning(
			"Double-jump flip animation is unavailable; using the existing airborne presentation."
		)
		return
	var source_root := source_scene.instantiate()
	var source_player := source_root.find_child(
		"AnimationPlayer",
		true,
		false
	) as AnimationPlayer
	if source_player == null:
		push_warning(
			"Double-jump flip source has no AnimationPlayer; using the existing airborne presentation."
		)
		source_root.free()
		return
	var source_animation_name: StringName = &"mixamo_com"
	if not source_player.has_animation(source_animation_name):
		var animation_list := source_player.get_animation_list()
		if animation_list.is_empty():
			push_warning(
				"Double-jump flip source has no animation clips; using the existing airborne presentation."
			)
			source_root.free()
			return
		source_animation_name = animation_list[0]
	var source_animation := source_player.get_animation(source_animation_name)
	var retargeted_animation := source_animation.duplicate(true) as Animation
	flip_source_animation_name = source_animation_name
	flip_source_animation_length = source_animation.length
	flip_source_loop_mode = source_animation.loop_mode
	for track_index in range(source_animation.get_track_count()):
		if _is_root_motion_track(source_animation, track_index):
			flip_source_root_motion_track_count += 1
			if (
				source_animation.track_get_type(track_index)
				== Animation.TYPE_ROTATION_3D
			):
				flip_source_root_rotation_track_count += 1
	var source_skeleton := source_root.find_child(
		"Skeleton3D",
		true,
		false
	) as Skeleton3D
	if source_skeleton != null:
		flip_source_skeleton_bone_count = source_skeleton.get_bone_count()
	source_root.free()
	if retargeted_animation == null:
		push_warning(
			"Could not duplicate the double-jump flip animation; using the existing airborne presentation."
		)
		return
	if not _animation_tracks_match_skeleton(
		retargeted_animation,
		DOUBLE_JUMP_FLIP_ANIMATION_PATH,
		false
	):
		push_warning(
			"Double-jump flip skeleton is incompatible; using the existing airborne presentation."
		)
		return
	flip_root_motion_tracks_removed = _strip_root_motion(retargeted_animation)
	retargeted_animation.loop_mode = Animation.LOOP_NONE
	var add_error := animation_library.add_animation(
		DOUBLE_JUMP_FLIP_STATE,
		retargeted_animation
	)
	if add_error != OK:
		push_warning(
			"Could not add the double-jump flip animation (error %d); using the existing airborne presentation."
			% add_error
		)
		return
	flip_animation_available = true

static func _strip_root_motion(animation: Animation) -> int:
	var removed_track_count := 0
	for track_index in range(animation.get_track_count() - 1, -1, -1):
		if _is_root_motion_track(animation, track_index):
			animation.remove_track(track_index)
			removed_track_count += 1
	return removed_track_count

static func _is_root_motion_track(animation: Animation, track_index: int) -> bool:
	var track_path: NodePath = animation.track_get_path(track_index)
	var track_type: int = animation.track_get_type(track_index)
	var is_root_node_track: bool = (
		track_path.get_name_count() <= 1
		and track_path.get_subname_count() == 1
		and track_path.get_subname(0) in ["position", "rotation", "scale"]
	)
	var is_root_bone_translation: bool = (
		track_path.get_subname_count() > 0
		and track_path.get_subname(0) in [MIXAMO_HIPS_BONE, "mixamorig_Root"]
	)
	return (
		track_type == Animation.TYPE_POSITION_3D
		and (is_root_node_track or is_root_bone_translation)
	) or (
		track_type == Animation.TYPE_ROTATION_3D
		and is_root_node_track
	)

func _animation_tracks_match_skeleton(
	animation: Animation,
	source_path: String,
	report_errors: bool = true
) -> bool:
	for track_index in range(animation.get_track_count()):
		var track_path: NodePath = animation.track_get_path(track_index)
		if track_path.get_subname_count() == 0:
			continue
		var bone_name: StringName = track_path.get_subname(0)
		if bone_name in ["position", "rotation", "scale"]:
			continue
		if character_skeleton.find_bone(bone_name) < 0:
			if report_errors:
				push_error(
					"Animation '%s' targets missing Mixamo bone '%s'."
					% [source_path, bone_name]
				)
			else:
				push_warning(
					"Animation '%s' targets missing Mixamo bone '%s'."
					% [source_path, bone_name]
				)
			return false
	return true

func _create_web_hand_attachment() -> bool:
	if character_skeleton.find_bone(MIXAMO_RIGHT_HAND_BONE) < 0:
		push_error("The Mixamo skeleton does not contain the expected right-hand bone.")
		return false
	web_hand_attachment = BoneAttachment3D.new()
	web_hand_attachment.name = "WebHandAttachment"
	web_hand_attachment.bone_name = MIXAMO_RIGHT_HAND_BONE
	web_hand_attachment.position = Vector3(0.0, 0.0, -0.06)
	character_skeleton.add_child(web_hand_attachment)
	return true

func _create_animation_tree() -> void:
	var state_machine := AnimationNodeStateMachine.new()
	state_machine.add_node(
		"idle",
		_animation_node(_clip_or("pipe_ninja_idle", "mixamo/idle")),
		Vector2(0.0, 0.0)
	)
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = 1.0
	locomotion.add_blend_point(_animation_node(_clip_or("pipe_jog", "mixamo/walk")), 0.0, -1, "walk")
	locomotion.add_blend_point(_animation_node(_clip_or("pipe_ninja_run", "mixamo/run")), 1.0, -1, "run")
	state_machine.add_node("run", locomotion, Vector2(1.0, 0.0))
	state_machine.add_node(
		"sprint",
		_scaled_animation_node(_clip_or("pipe_ninja_run", "mixamo/run")),
		Vector2(1.0, -1.0)
	)
	if superhero_clips.has("pipe_skid_stop"):
		state_machine.add_node(SKID_STOP_STATE, _animation_node("mixamo/pipe_skid_stop"), Vector2(1.0, 1.0))
	if superhero_clips.has("pipe_crouched_idle"):
		state_machine.add_node(CROUCH_IDLE_STATE, _animation_node("mixamo/pipe_crouched_idle"), Vector2(0.0, -1.0))
	state_machine.add_node(
		"jump",
		_animation_node(_clip_or("sh_jump", "mixamo/jump")),
		Vector2(2.0, -1.0)
	)
	state_machine.add_node(
		"fall",
		_animation_node("mixamo/fall"),
		Vector2(2.0, 0.0)
	)
	var landing_node: AnimationRootNode = _animation_node("mixamo/landing")
	if superhero_clips.has("sh_swing_land"):
		var landing_tree := AnimationNodeBlendTree.new()
		landing_tree.add_node("hard", _animation_node("mixamo/landing"), Vector2(0.0, 0.0))
		landing_tree.add_node("swing", _animation_node("mixamo/sh_swing_land"), Vector2(0.0, 200.0))
		var kind := AnimationNodeTransition.new()
		kind.input_count = 2
		kind.set_input_name(0, "hard")
		kind.set_input_name(1, "swing")
		landing_tree.add_node("kind", kind, Vector2(250.0, 0.0))
		landing_tree.connect_node("kind", 0, "hard")
		landing_tree.connect_node("kind", 1, "swing")
		landing_tree.connect_node("output", 0, "kind")
		landing_node = landing_tree
	state_machine.add_node("landing", landing_node, Vector2(2.0, 1.0))
	var wall_crawl := AnimationNodeBlendSpace1D.new()
	wall_crawl.min_space = -1.0
	wall_crawl.max_space = 1.0
	wall_crawl.add_blend_point(
		_animation_node("mixamo/crawl_left"),
		-1.0,
		-1,
		"crawl_left"
	)
	wall_crawl.add_blend_point(
		_animation_node("mixamo/crawl_right"),
		1.0,
		-1,
		"crawl_right"
	)
	var crawl_base: AnimationRootNode = wall_crawl
	if superhero_clips.has("sh_low_crawl"):
		# Low Crawl, played at the speed the hero actually crawls.
		crawl_base = _scaled_animation_node("mixamo/sh_low_crawl")
	# Straight into the crawl on contact, no hurdle/entry clip.
	state_machine.add_node("wall_crawl", crawl_base, Vector2(0.0, 1.0))
	state_machine.add_node(
		"wall_run",
		_with_entry_clip(
			_animation_node(_clip_or("sh_wall_run", "mixamo/run")),
			"sh_swing_into_wall"
		),
		Vector2(-1.0, 1.0)
	)
	state_machine.add_node(
		"swing",
		_with_entry_clip(
			_animation_node(_clip_or("sh_swing", "mixamo/fall")),
			"sh_swing_start"
		),
		Vector2(-2.0, 0.0)
	)
	state_machine.add_node(
		"swing_release",
		_animation_node(_clip_or("sh_jump", "mixamo/swing_release")),
		Vector2(-2.0, 1.0)
	)
	if superhero_clips.has("sh_jump_over"):
		state_machine.add_node(
			LEDGE_VAULT_STATE,
			_animation_node("mixamo/sh_jump_over"),
			Vector2(-3.0, 1.0)
		)
	var action_clips: Array[String] = []
	for action_clip in COMBAT_ACTION_CLIPS.values():
		if superhero_clips.has(action_clip) and not action_clips.has(action_clip):
			action_clips.append(action_clip)
	if not action_clips.is_empty():
		var action_tree := AnimationNodeBlendTree.new()
		var clip_select := AnimationNodeTransition.new()
		clip_select.input_count = action_clips.size()
		for i in range(action_clips.size()):
			clip_select.set_input_name(i, action_clips[i])
			action_tree.add_node(action_clips[i], _animation_node("mixamo/" + action_clips[i]), Vector2(0.0, 150.0 * i))
		action_tree.add_node("clip", clip_select, Vector2(250.0, 0.0))
		for i in range(action_clips.size()):
			action_tree.connect_node("clip", i, action_clips[i])
		var speed := AnimationNodeTimeScale.new()
		action_tree.add_node("speed", speed, Vector2(450.0, 0.0))
		action_tree.connect_node("speed", 0, "clip")
		action_tree.connect_node("output", 0, "speed")
		state_machine.add_node(ACTION_STATE, action_tree, Vector2(3.0, 1.0))
	if flip_animation_available:
		state_machine.add_node(
			DOUBLE_JUMP_FLIP_STATE,
			_animation_node("mixamo/" + DOUBLE_JUMP_FLIP_STATE),
			Vector2(3.0, -1.0)
		)

	state_machine.add_transition(
		"Start",
		"idle",
		_state_transition(0.0)
	)
	var traversal_states = TRAVERSAL_STATES.duplicate()
	if flip_animation_available:
		traversal_states.append(DOUBLE_JUMP_FLIP_STATE)
	if state_machine.has_node(ACTION_STATE):
		traversal_states.append(ACTION_STATE)
	if state_machine.has_node(LEDGE_VAULT_STATE):
		traversal_states.append(LEDGE_VAULT_STATE)
	for extra_state in [SKID_STOP_STATE, CROUCH_IDLE_STATE]:
		if state_machine.has_node(extra_state):
			traversal_states.append(extra_state)
	for from_state in traversal_states:
		for to_state in traversal_states:
			if from_state != to_state:
				state_machine.add_transition(
					from_state,
					to_state,
					_state_transition(0.16)
				)

	animation_tree = AnimationTree.new()
	animation_tree.name = "AnimationTree"
	animation_tree.anim_player = NodePath("../AnimationPlayer")
	animation_tree.tree_root = state_machine
	character_root.add_child(animation_tree)
	animation_tree.active = true
	animation_tree.set(
		"parameters/sprint/time_scale/scale",
		SPRINT_ANIMATION_SPEED_SCALE
	)
	state_playback = animation_tree.get("parameters/playback")

func _animation_node(animation_path: String) -> AnimationNodeAnimation:
	var animation_node := AnimationNodeAnimation.new()
	animation_node.animation = animation_path
	return animation_node

func _scaled_animation_node(animation_path: String) -> AnimationNodeBlendTree:
	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node("animation", _animation_node(animation_path), Vector2.ZERO)
	var time_scale := AnimationNodeTimeScale.new()
	blend_tree.add_node("time_scale", time_scale, Vector2(200.0, 0.0))
	blend_tree.connect_node("time_scale", 0, "animation")
	blend_tree.connect_node("output", 0, "time_scale")
	return blend_tree

func _state_transition(crossfade_time: float) -> AnimationNodeStateMachineTransition:
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = crossfade_time
	return transition

func update_presentation(
	delta: float,
	velocity: Vector3,
	on_floor: bool,
	wall_mode: String,
	web_attached: bool,
	jump_event: String,
	wall_input: Vector2,
	wall_tangent_velocity: Vector3 = Vector3.ZERO,
	combat_action: String = "",
	combat_action_duration: float = 0.0
) -> void:
	if animation_tree == null or state_playback == null:
		return

	var wall_traversal_active: bool = wall_mode in ["wall_run", "wall_crawl"]
	if superhero_clips.has("sh_low_crawl"):
		animation_tree.set(
			"parameters/wall_crawl/time_scale/scale",
			clampf(wall_tangent_velocity.length() / 4.0, 0.0, 2.2)
		)
	if web_attached and not previous_web_attached:
		_fire_entry("swing")
	if wall_mode == "wall_run" and not previous_wall_active and previous_web_attached:
		_fire_entry(wall_mode)
	if previous_web_attached and not web_attached:
		airborne_from_swing = true
	if jump_event in ["jump", "double_jump", "wall_jump"] or wall_traversal_active:
		airborne_from_swing = false
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	animation_tree.set(RUN_BLEND_PATH, clampf(horizontal_speed / 18.0, 0.0, 1.0))
	animation_tree.set(WALL_CRAWL_BLEND_PATH, clampf(wall_input.x, -1.0, 1.0))

	var current_state: String = state_playback.get_current_node()
	var target_state := "idle"
	if wall_mode == "wall_run":
		target_state = "wall_run"
	elif wall_mode == "wall_crawl":
		target_state = "wall_crawl"
	elif web_attached:
		target_state = "swing"
	elif previous_web_attached:
		target_state = "swing_release"
	elif (
		jump_event == "double_jump"
		and flip_animation_available
		and not on_floor
	):
		target_state = DOUBLE_JUMP_FLIP_STATE
	elif not on_floor:
		if (
			flip_animation_available
			and current_state == DOUBLE_JUMP_FLIP_STATE
			and state_playback.get_current_play_position()
				< state_playback.get_current_length()
		):
			target_state = DOUBLE_JUMP_FLIP_STATE
		elif current_state == DOUBLE_JUMP_FLIP_STATE:
			target_state = "fall"
		elif jump_event in ["jump", "wall_jump"] and velocity.y > 0.0:
			target_state = "jump"
		elif current_state == "jump" and velocity.y > 0.0:
			target_state = "jump"
		elif current_state == "jump" and (
			state_playback.get_current_play_position()
			< state_playback.get_current_length()
		):
			target_state = "jump"
		else:
			target_state = "fall"
	elif previous_airborne:
		target_state = "landing"
		animation_tree.set(
			"parameters/landing/kind/transition_request",
			"swing" if airborne_from_swing else "hard"
		)
		airborne_from_swing = false
	elif current_state == "landing" and (
		state_playback.get_current_play_position()
		< state_playback.get_current_length()
	):
		target_state = "landing"
	elif horizontal_speed > 18.0:
		target_state = "sprint"
	elif horizontal_speed > 0.4:
		target_state = "run"
	# Presentation-only extras on the ground: a skid when a fast run stops dead,
	# and a crouched idle after standing still for a while.
	if on_floor and not web_attached and not wall_traversal_active and target_state in ["idle", "run"]:
		if has_state(SKID_STOP_STATE):
			if (
				previous_ground_speed >= SKID_MIN_SPEED
				and horizontal_speed <= SKID_STOP_SPEED
				and current_state in ["run", "sprint"]
			):
				target_state = SKID_STOP_STATE
				previous_ground_speed = 0.0
			elif current_state == SKID_STOP_STATE and horizontal_speed < 4.0 and (
				state_playback.get_current_play_position() < state_playback.get_current_length()
			):
				target_state = SKID_STOP_STATE
		if target_state == "idle":
			idle_time += delta
			if idle_time >= CROUCH_IDLE_DELAY and has_state(CROUCH_IDLE_STATE):
				target_state = CROUCH_IDLE_STATE
		else:
			idle_time = 0.0
	else:
		idle_time = 0.0
	# Recent peak ground speed (decays ~20 m/s per second) so a stop that takes a few
	# frames to bleed off speed still reads as "was running fast".
	if on_floor:
		previous_ground_speed = maxf(previous_ground_speed - 20.0 * delta, horizontal_speed)
	else:
		previous_ground_speed = 0.0

	if ledge_vault_requested and has_vault_state() and not web_attached and not wall_traversal_active:
		target_state = LEDGE_VAULT_STATE
		if current_state == LEDGE_VAULT_STATE:
			state_playback.start(LEDGE_VAULT_STATE)
	elif current_state == LEDGE_VAULT_STATE and (
		state_playback.get_current_play_position()
		< state_playback.get_current_length()
	) and not web_attached and not wall_traversal_active and not on_floor:
		target_state = LEDGE_VAULT_STATE
	ledge_vault_requested = false
	if current_state == "swing_release" and (
		state_playback.get_current_play_position()
		< state_playback.get_current_length()
	) and not web_attached and not wall_traversal_active:
		target_state = "swing_release"
	# Combat moves with a matching Superhero clip take over the body while they last.
	var action_clip: String = COMBAT_ACTION_CLIPS.get(combat_action, "")
	if (
		action_clip != ""
		and superhero_clips.has(action_clip)
		and not web_attached
		and not wall_traversal_active
		and state_machine_has_action()
	):
		if combat_action != last_combat_action:
			animation_tree.set("parameters/action/clip/transition_request", action_clip)
			var clip_length: float = character_animation_player.get_animation(
				"mixamo/" + action_clip
			).length
			var speed_scale: float = 1.0
			if combat_action_duration > 0.05:
				speed_scale = clampf(
					clip_length / maxf(combat_action_duration * COMBAT_CLIP_TIME_FACTOR, 0.3),
					1.0,
					4.0
				)
			animation_tree.set("parameters/action/speed/scale", speed_scale)
			action_hold = clip_length / speed_scale
			if current_state == ACTION_STATE:
				state_playback.start(ACTION_STATE)
		target_state = ACTION_STATE
	elif (
		action_hold > 0.0
		and current_state == ACTION_STATE
		and not web_attached
		and not wall_traversal_active
		and horizontal_speed < 3.0
		and not (jump_event in ["jump", "double_jump", "wall_jump"])
		and target_state in ["idle", "run", "fall", "landing"]
	):
		# Let the kick/flip finish on screen instead of cutting to idle mid-move.
		target_state = ACTION_STATE
	action_hold = maxf(action_hold - delta, 0.0)
	last_combat_action = combat_action

	if target_state != current_state:
		state_playback.travel(target_state)

	_update_visual_lean(
		delta,
		velocity,
		wall_mode,
		web_attached,
		wall_tangent_velocity
	)
	previous_airborne = not on_floor and not web_attached and not wall_traversal_active
	previous_web_attached = web_attached
	previous_wall_active = wall_traversal_active

# Called by the world when the hero crests the top of a wall.
func trigger_ledge_vault() -> void:
	ledge_vault_requested = true

func has_state(state_name: String) -> bool:
	var root := animation_tree.tree_root as AnimationNodeStateMachine
	return root != null and root.has_node(state_name)

func has_vault_state() -> bool:
	var root := animation_tree.tree_root as AnimationNodeStateMachine
	return root != null and root.has_node(LEDGE_VAULT_STATE)

func state_machine_has_action() -> bool:
	var root := animation_tree.tree_root as AnimationNodeStateMachine
	return root != null and root.has_node(ACTION_STATE)

func _update_visual_lean(
	delta: float,
	velocity: Vector3,
	wall_mode: String,
	web_attached: bool,
	wall_tangent_velocity: Vector3
) -> void:
	var target_lean := Vector3.ZERO
	if wall_mode == "wall_run":
		target_lean.x = -0.10
		var local_tangent_velocity: Vector3 = (
			character_root.global_transform.basis.inverse()
			* wall_tangent_velocity
		)
		target_lean.z = clampf(local_tangent_velocity.x / 30.0, -1.0, 1.0) * 0.14
	elif wall_mode == "wall_crawl":
		target_lean = Vector3.ZERO
	elif web_attached:
		target_lean.x = clampf(-velocity.y * 0.008, -0.12, 0.12)
		target_lean.z = clampf(-velocity.x * 0.008, -0.14, 0.14)
	else:
		target_lean.x = clampf(-velocity.y * 0.004, -0.10, 0.10)
	var blend := 1.0 - exp(-8.0 * delta)
	visual_lean = visual_lean.lerp(target_lean, blend)
	var target_rotation := Quaternion.from_euler(visual_lean)
	var target_offset := CHARACTER_ROOT_OFFSET
	if wall_mode == "wall_crawl" and superhero_clips.has("sh_low_crawl") and model_orientation_root != null:
		# Lay the crawl flat on the wall: head up the wall, belly against it,
		# turning the head toward the crawl direction (wall is the local XY plane).
		var local_tangent: Vector3 = (
			model_orientation_root.global_basis.inverse() * wall_tangent_velocity
		)
		if Vector2(local_tangent.x, local_tangent.y).length() > 0.5:
			crawl_roll = lerp_angle(
				crawl_roll,
				atan2(-local_tangent.x, local_tangent.y),
				1.0 - exp(-6.0 * delta)
			)
		target_rotation = Quaternion(Vector3(0.0, 0.0, 1.0), crawl_roll) * Quaternion(Vector3(1.0, 0.0, 0.0), -PI * 0.5)
		target_offset = WALL_CRAWL_BODY_OFFSET
	else:
		crawl_roll = 0.0
	visual_rotation = visual_rotation.slerp(target_rotation, blend)
	if character_root != null:
		character_root.quaternion = visual_rotation
		character_root.position = character_root.position.lerp(target_offset, blend)

func get_active_animation_state() -> String:
	if state_playback == null:
		return "unavailable"
	return state_playback.get_current_node()

func get_flip_normalized_time() -> float:
	if (
		not flip_animation_available
		or get_active_animation_state() != DOUBLE_JUMP_FLIP_STATE
	):
		return 0.0
	var animation_length: float = state_playback.get_current_length()
	if animation_length <= 0.0:
		return 0.0
	return clampf(
		state_playback.get_current_play_position() / animation_length,
		0.0,
		1.0
	)

func reset_presentation() -> void:
	previous_ground_speed = 0.0
	idle_time = 0.0
	previous_airborne = false
	previous_web_attached = false
	previous_wall_active = false
	airborne_from_swing = false
	last_combat_action = ""
	visual_lean = Vector3.ZERO
	visual_rotation = Quaternion.IDENTITY
	crawl_roll = 0.0
	action_hold = 0.0
	ledge_vault_requested = false
	if character_root != null:
		character_root.rotation = Vector3.ZERO
		character_root.position = CHARACTER_ROOT_OFFSET
	if state_playback != null:
		state_playback.start("idle")


