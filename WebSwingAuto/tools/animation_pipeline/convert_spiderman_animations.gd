extends SceneTree

# FBX -> GLB converter for the Spider-Man animation pipeline (no Blender needed).
#
#   Godot_v4.7.2-stable_win64.exe --headless --path WebSwingAuto ^
#       -s tools/animation_pipeline/convert_spiderman_animations.gd
#   (or run tools/animation_pipeline/convert_animations.bat)
#
# Reads every .fbx in
#   res://assets/animations/spiderman/raw_mixamo/   (Mixamo downloads)
#   res://assets/animations/spiderman/custom_fbx/   (Cascadeur exports)
# and writes res://assets/animations/spiderman/godot_ready/<name>.glb with:
#   * bones renamed from Mixamo ("mixamorig:LeftArm") to Godot's
#     SkeletonProfileHumanoid names ("LeftUpperArm"), animation tracks updated;
#   * one animation per file, named after the file; loops get a "_loop" suffix,
#     which Godot's importer turns into Loop Mode = Linear automatically;
#   * loop mode also set on the Animation resource itself;
#   * a manifest.json describing every clip (frames, length, loop, source).
#
# Source folders carry a .gdignore so the editor never imports the raw FBX;
# this script reads them straight from disk with FBXDocument.
# It does not touch any gameplay script, scene or input mapping.

const ROOT := "res://assets/animations/spiderman/"
const SOURCES := ["raw_mixamo", "custom_fbx"]
const OUTPUT := ROOT + "godot_ready/"

# Clip name (file name without "spiderman_" and extension) -> loops?
# Anything not listed falls back to keyword rules in should_loop().
const CLIP_LOOPS := {
	"ninja_run": true,
	"jog": true,
	"crouched_idle": true,
	"ninja_idle": true,
	"air_dive": true,
	"wall_cling": true,
	"skid_stop": false,
	"bagley_frontflip": false,
	"3point_landing": false,
	"base_rig": false,
}

# Mixamo bone -> SkeletonProfileHumanoid bone.
const MIXAMO_TO_HUMANOID := {
	"Hips": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest",
	"Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm", "RightHand": "RightHand",
	"LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "LeftFoot": "LeftFoot", "LeftToeBase": "LeftToes",
	"RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg", "RightFoot": "RightFoot", "RightToeBase": "RightToes",
	"LeftHandThumb1": "LeftThumbMetacarpal", "LeftHandThumb2": "LeftThumbProximal", "LeftHandThumb3": "LeftThumbDistal",
	"LeftHandIndex1": "LeftIndexProximal", "LeftHandIndex2": "LeftIndexIntermediate", "LeftHandIndex3": "LeftIndexDistal",
	"LeftHandMiddle1": "LeftMiddleProximal", "LeftHandMiddle2": "LeftMiddleIntermediate", "LeftHandMiddle3": "LeftMiddleDistal",
	"LeftHandRing1": "LeftRingProximal", "LeftHandRing2": "LeftRingIntermediate", "LeftHandRing3": "LeftRingDistal",
	"LeftHandPinky1": "LeftLittleProximal", "LeftHandPinky2": "LeftLittleIntermediate", "LeftHandPinky3": "LeftLittleDistal",
	"RightHandThumb1": "RightThumbMetacarpal", "RightHandThumb2": "RightThumbProximal", "RightHandThumb3": "RightThumbDistal",
	"RightHandIndex1": "RightIndexProximal", "RightHandIndex2": "RightIndexIntermediate", "RightHandIndex3": "RightIndexDistal",
	"RightHandMiddle1": "RightMiddleProximal", "RightHandMiddle2": "RightMiddleIntermediate", "RightHandMiddle3": "RightMiddleDistal",
	"RightHandRing1": "RightRingProximal", "RightHandRing2": "RightRingIntermediate", "RightHandRing3": "RightRingDistal",
	"RightHandPinky1": "RightLittleProximal", "RightHandPinky2": "RightLittleIntermediate", "RightHandPinky3": "RightLittleDistal",
}

var manifest: Array = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var only: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for folder in SOURCES:
		var dir_path: String = ROOT + folder + "/"
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for file in dir.get_files():
			if file.get_extension().to_lower() != "fbx":
				continue
			if only != "" and file.find(only) < 0:
				continue
			convert_file(dir_path + file, folder)
	var out := FileAccess.open(OUTPUT + "manifest.json", FileAccess.WRITE)
	out.store_string(JSON.stringify({"generated_by": "convert_spiderman_animations.gd", "clips": manifest}, "\t"))
	out.close()
	print("Converted %d file(s), %d failure(s). Manifest: %s" % [manifest.size(), failures, OUTPUT + "manifest.json"])
	quit(1 if failures > 0 else 0)

# glTF only stores a skeleton when a skinned mesh uses it. Mixamo "Without Skin"
# clips have no mesh, so they would come back as plain nodes. Give those a hidden
# 1 mm anchor triangle skinned to the skeleton so the GLB keeps a real Skeleton3D.
func _ensure_skin(sk: Skeleton3D) -> void:
	for child in sk.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).skin != null:
			return
	if sk.get_bone_count() == 0:
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0.001, 0, 0), Vector3(0, 0.001, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var anchor := MeshInstance3D.new()
	anchor.name = "SkeletonAnchor"
	anchor.mesh = mesh
	anchor.skin = sk.create_skin_from_rest_transforms()
	sk.add_child(anchor)
	anchor.owner = sk.owner if sk.owner != null else sk
	anchor.skeleton = NodePath("..")

# Reloads a written GLB and checks it against SkeletonProfileHumanoid: core bones
# must exist and every animation track must point at an existing bone.
func verify_output(path: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return {"ok": false, "error": "cannot reload"}
	var scene: Node = doc.generate_scene(state)
	var result := {"ok": true, "error": "", "present": 0, "missing": [], "hips_travel_m": 0.0}
	var skeletons: Array = scene.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		scene.free()
		return {"ok": false, "error": "no skeleton"}
	var sk := skeletons[0] as Skeleton3D
	var profile := SkeletonProfileHumanoid.new()
	var missing: Array = []
	for i in range(profile.bone_size):
		var bone_name: String = String(profile.get_bone_name(i))
		if sk.find_bone(bone_name) >= 0:
			result["present"] = int(result["present"]) + 1
		else:
			missing.append(bone_name)
	result["missing"] = missing
	for core in ["Hips", "Spine", "Chest", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "LeftFoot", "RightFoot"]:
		if sk.find_bone(core) < 0:
			result["ok"] = false
			result["error"] = "missing core bone " + core
	for player_node in scene.find_children("*", "AnimationPlayer", true, false):
		var player := player_node as AnimationPlayer
		for anim_name in player.get_animation_list():
			var anim: Animation = player.get_animation(anim_name)
			for t in range(anim.get_track_count()):
				var track_path: String = String(anim.track_get_path(t))
				var colon: int = track_path.rfind(":")
				if colon >= 0 and sk.find_bone(track_path.substr(colon + 1)) < 0:
					result["ok"] = false
					result["error"] = "track points at unknown bone " + track_path
				# Horizontal hips travel: ~0 for in-place clips, metres of travel otherwise.
				if track_path.ends_with(":Hips") and anim.track_get_type(t) == Animation.TYPE_POSITION_3D and anim.track_get_key_count(t) > 1:
					var first: Vector3 = anim.track_get_key_value(t, 0)
					var travel := 0.0
					for k in range(anim.track_get_key_count(t)):
						var v: Vector3 = anim.track_get_key_value(t, k)
						travel = maxf(travel, Vector2(v.x - first.x, v.z - first.z).length())
					# Expressed in hip heights so it doesn't depend on the rig's unit scale
					# (~1 hip height is roughly 1 m for an adult rig).
					result["hips_travel_m"] = snappedf(travel / maxf(absf(first.y), 0.000001), 0.01)
	scene.free()
	return result

static func clip_name_for(file_name: String) -> String:
	var base: String = file_name.get_basename().to_lower().replace(" ", "_").replace("-", "_")
	return base.trim_prefix("spiderman_")

static func should_loop(clip: String) -> bool:
	if CLIP_LOOPS.has(clip):
		return bool(CLIP_LOOPS[clip])
	# One-shot words win over loop words ("run_to_stop" is a one-shot).
	for word in ["stop", "land", "flip", "kick", "punch", "roll", "jump", "_to_", "thrown", "hit"]:
		if clip.find(word) >= 0:
			return false
	for word in ["idle", "run", "jog", "walk", "loop", "cycle", "cling", "dive", "swing", "crawl"]:
		if clip.find(word) >= 0:
			return true
	return false

# "mixamorig:LeftArm" / "mixamorig_LeftArm" / "mixamorig1:LeftArm" -> "LeftUpperArm"; unknown names pass through.
static func humanoid_bone_name(bone: String) -> String:
	var short: String = bone
	var colon: int = bone.rfind(":")
	if colon >= 0:
		short = bone.substr(colon + 1)
	elif bone.to_lower().begins_with("mixamorig"):
		var underscore: int = bone.find("_")
		if underscore >= 0:
			short = bone.substr(underscore + 1)
	return String(MIXAMO_TO_HUMANOID.get(short, bone))

func convert_file(path: String, folder: String) -> void:
	var file_name: String = path.get_file()
	var clip: String = clip_name_for(file_name)
	var loops: bool = should_loop(clip)
	var doc := FBXDocument.new()
	var state := FBXState.new()
	var err: int = doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		push_error("Could not read %s (error %d)" % [path, err])
		failures += 1
		return
	var scene: Node = doc.generate_scene(state)
	if scene == null:
		push_error("No scene generated for " + path)
		failures += 1
		return
	scene.name = "spiderman_" + clip

	var renamed: Dictionary = {}
	for skeleton in scene.find_children("*", "Skeleton3D", true, false):
		var sk := skeleton as Skeleton3D
		for i in range(sk.get_bone_count()):
			var old_name: String = sk.get_bone_name(i)
			var new_name: String = humanoid_bone_name(old_name)
			if new_name != old_name:
				renamed[old_name] = new_name
				sk.set_bone_name(i, new_name)
		_ensure_skin(sk)

	var clips: Array = []
	for player_node in scene.find_children("*", "AnimationPlayer", true, false):
		var player := player_node as AnimationPlayer
		var names: PackedStringArray = player.get_animation_list()
		var index := 0
		for anim_name in names:
			var anim: Animation = player.get_animation(anim_name)
			for t in range(anim.get_track_count()):
				var track_path: String = String(anim.track_get_path(t))
				var colon: int = track_path.rfind(":")
				if colon >= 0:
					var bone: String = track_path.substr(colon + 1)
					if renamed.has(bone):
						anim.track_set_path(t, NodePath(track_path.substr(0, colon + 1) + String(renamed[bone])))
			anim.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
			var new_name: String = "spiderman_" + clip + ("_loop" if loops else "")
			if names.size() > 1:
				new_name += "_%d" % index
			# get_animation_list() gives "library/name", or just "name" for the default library.
			var slash: int = String(anim_name).find("/")
			var library_name: String = String(anim_name).substr(0, slash) if slash >= 0 else ""
			var old_key: String = String(anim_name).substr(slash + 1) if slash >= 0 else String(anim_name)
			var library: AnimationLibrary = player.get_animation_library(library_name)
			if library != null and old_key != new_name:
				library.rename_animation(old_key, new_name)
			clips.append({"animation": new_name, "length_s": snappedf(anim.length, 0.001),
				"frames_at_30fps": int(round(anim.length * 30.0)), "tracks": anim.get_track_count()})
			index += 1

	var out_path: String = OUTPUT + "spiderman_" + clip + ".glb"
	var gltf := GLTFDocument.new()
	var gstate := GLTFState.new()
	err = gltf.append_from_scene(scene, gstate)
	if err == OK:
		err = gltf.write_to_filesystem(gstate, ProjectSettings.globalize_path(out_path))
	scene.free()
	if err != OK:
		push_error("Could not write %s (error %d)" % [out_path, err])
		failures += 1
		return
	var check: Dictionary = verify_output(out_path)
	if not check["ok"]:
		push_error("%s failed verification: %s" % [out_path, check["error"]])
		failures += 1
		return
	manifest.append({
		"clip": clip, "source": folder + "/" + file_name, "output": out_path.get_file(),
		"loop": loops, "bones_renamed": renamed.size(), "animations": clips,
		"humanoid_bones_present": check["present"], "humanoid_bones_missing": check["missing"],
		"hips_horizontal_travel_hip_heights": check["hips_travel_m"],
	})
	print("  %s -> %s  (%s, %d bones renamed, %d animation(s))" % [
		file_name, out_path.get_file(), "loop" if loops else "one-shot", renamed.size(), clips.size()
	])
