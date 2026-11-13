extends Node3D

# Animated, comic-shaded body for a thug: a rigged Mixamo character driven by
# the same 65-bone clips as the hero, picked per thug state. thug.gd still owns
# all behaviour, hitboxes and timing; this only decides what it looks like.
#
# Everything heavy (the model scene, toon materials per thug kind, the outline
# material, the animation library) is built once and shared by every thug.

const ProceduralPoseModifierScript = preload("res://scripts/presentation/procedural_pose_modifier.gd")

const MODEL_PATH := "res://local_reference/Character/Ch44_nonPBR.fbx"
const LIBRARY_NAME := "thug"
const MODEL_FORWARD_FIX := PI   # Mixamo faces +Z; thug facing_yaw uses -Z forward.
const BLEND := 0.14

const THUG_SHADER = preload("res://shaders/thug_toon.gdshader")

# Outfits per thug kind (thug.gd Kind order: BRAWLER, GUNMAN, BRUISER).
# Regions: head, hands, sleeves, torso, belt, legs, shoes (see thug_toon.gdshader).
const SKIN := Color(0.84, 0.6, 0.45)
const MASK := Color(0.12, 0.12, 0.14)
const OUTFITS := [
	[   # brawlers: ski masks, street jackets
		[MASK, SKIN, Color(0.74, 0.15, 0.12), Color(0.74, 0.15, 0.12), Color(0.1, 0.08, 0.07), Color(0.2, 0.29, 0.5), Color(0.1, 0.09, 0.09)],
		[MASK, SKIN, Color(0.93, 0.5, 0.12), Color(0.93, 0.5, 0.12), Color(0.1, 0.08, 0.07), Color(0.27, 0.27, 0.3), Color(0.92, 0.9, 0.86)],
		[MASK, SKIN, Color(0.2, 0.52, 0.3), Color(0.2, 0.52, 0.3), Color(0.1, 0.08, 0.07), Color(0.56, 0.48, 0.32), Color(0.12, 0.1, 0.09)],
	],
	[   # gunmen: masks, gloves, dark jackets
		[MASK, Color(0.08, 0.08, 0.09), Color(0.14, 0.19, 0.33), Color(0.14, 0.19, 0.33), Color(0.06, 0.06, 0.07), Color(0.2, 0.2, 0.23), Color(0.07, 0.07, 0.08)],
		[MASK, Color(0.08, 0.08, 0.09), Color(0.4, 0.23, 0.12), Color(0.4, 0.23, 0.12), Color(0.06, 0.06, 0.07), Color(0.15, 0.16, 0.2), Color(0.07, 0.07, 0.08)],
	],
	[   # bruisers: bald, bare arms, tank tops
		[SKIN, SKIN, SKIN, Color(0.9, 0.88, 0.82), Color(0.22, 0.14, 0.08), Color(0.38, 0.28, 0.18), Color(0.16, 0.11, 0.08)],
		[SKIN, SKIN, SKIN, Color(0.42, 0.47, 0.22), Color(0.12, 0.1, 0.08), Color(0.2, 0.22, 0.27), Color(0.1, 0.09, 0.09)],
	],
]
const REGION_UNIFORMS := ["head_color", "hands_color", "sleeves_color", "torso_color", "belt_color", "legs_color", "shoes_color"]
const KIND_SCALE := [1.0, 0.96, 1.28]

# key -> [clip, start fraction, end fraction, loops]
const CLIPS := {
	"idle": ["idle", 0.0, 1.0, true],
	"walk": ["walk", 0.0, 1.0, true],
	"run": ["run", 0.0, 1.0, true],
	"stance": ["pipe_ninja_idle", 0.0, 1.0, true],
	"windup": ["sh_drop_kick", 0.02, 0.27, false],
	"strike": ["sh_drop_kick", 0.27, 0.5, false],
	"recover": ["sh_drop_kick", 0.5, 0.64, false],
	"recoil": ["sh_getting_thrown", 0.0, 0.13, false],
	"airborne": ["sh_getting_thrown", 0.16, 0.3, false],
	"down": ["sh_getting_thrown", 0.44, 0.5, false],
	"getup": ["sh_getting_thrown", 0.55, 1.0, false],
	"flail": ["fall", 0.0, 1.0, true],
}

# Mirrors thug.gd's State enum (checked by tests/test_thug_models.gd).
const S_IDLE := 0
const S_CHASE := 1
const S_WINDUP := 2
const S_ATTACK := 3
const S_RECOVER := 4
const S_STAGGER := 5
const S_KNOCKDOWN := 6
const S_GETUP := 7
const S_LAUNCHED := 8
const S_YANKED := 9
const S_HELD := 10
const S_THROWN := 11
const S_WEBBED := 12
const S_DEFEATED := 13
const K_GUNMAN := 1

static var _shared: Dictionary = {}

var thug                       # thug.gd (untyped: duck-typed fields)
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var pose_modifier               # ProceduralPoseModifierScript
var meshes: Array[MeshInstance3D] = []
var kind_materials: Array = []
var flash_material: Material
var flashing := false
var current_key := ""
var segment_end := 0.0
var segment_loops := true
var gun_hand: BoneAttachment3D
# Distant thugs animate at a lower rate; skipped time is caught up, so timing
# (wind-ups, get-ups) stays exact.
var anim_accumulator := 0.0
var anim_tick := 0
# A held pose (end of a one-shot segment, or webbed). advance() would still move
# a paused player's playhead, so held thugs are simply not advanced.
var holding := false

# Builds the shared assets once. Returns false (thugs fall back to the old box
# bodies) when the model or the hero's animation library isn't available.
static func prepare_shared(comic_tuning, animation_library: AnimationLibrary, flash: Material) -> bool:
	if not _shared.is_empty():
		return true
	if animation_library == null or not ResourceLoader.exists(MODEL_PATH):
		return false
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		return false
	var probe := scene.instantiate()
	var source_meshes: Array = probe.find_children("*", "MeshInstance3D", true, false)
	if source_meshes.is_empty():
		probe.free()
		return false
	var source_mesh: Mesh = (source_meshes[0] as MeshInstance3D).mesh
	var detail: Texture2D = null
	var first := source_mesh.surface_get_material(0)
	if first is StandardMaterial3D:
		detail = (first as StandardMaterial3D).albedo_texture
	probe.free()
	var per_kind: Array = []
	for kind_outfits in OUTFITS:
		var variants: Array = []
		for outfit in kind_outfits:
			var material := ShaderMaterial.new()
			material.shader = THUG_SHADER
			for i in range(REGION_UNIFORMS.size()):
				# Same comic saturation boost the hero's toon colours get.
				material.set_shader_parameter(
					REGION_UNIFORMS[i],
					comic_tuning._saturate_color(outfit[i], comic_tuning.saturation_multiplier)
				)
			material.set_shader_parameter("detail_texture", detail)
			material.set_shader_parameter("shadow_tint", comic_tuning.shadow_tint)
			material.set_shader_parameter("ambient_fill_strength", comic_tuning.ambient_fill_strength)
			material.set_shader_parameter("rim_color", comic_tuning.rim_color)
			material.set_shader_parameter("rim_strength", comic_tuning.rim_strength)
			material.set_shader_parameter("halftone_strength", comic_tuning.halftone_strength * 0.6)
			variants.append(material)
		per_kind.append(variants)
	var outline_material: Material = comic_tuning.create_outline_material(
		comic_tuning.character_outline_width_px * 0.9,
		comic_tuning.character_outline_color
	)
	# The ink outline rides along as a second pass of the same material, so each
	# thug is one skinned mesh instead of a body plus a duplicate outline body.
	for variants in per_kind:
		for material in variants:
			material.next_pass = outline_material
	_shared = {
		"scene": scene,
		"region_mesh": build_region_mesh(source_mesh),
		"materials": per_kind,
		"outline": outline_material,
		"library": animation_library,
		"flash": flash,
	}
	return true

# Tags every vertex with a clothing region (in COLOR.r), worked out from the
# rest/T-pose so the regions stay put while the body animates. Skin weights are
# kept, so the result drops straight onto the same skeleton.
static func build_region_mesh(source: Mesh) -> ArrayMesh:
	var bounds: AABB = source.get_aabb()
	var height: float = maxf(bounds.size.y, 0.01)
	var half_span: float = maxf(bounds.size.x * 0.5, 0.01)
	var center_x: float = bounds.position.x + bounds.size.x * 0.5
	# ImporterMesh so we can regenerate LODs (rebuilding from arrays drops the
	# import's LODs, and 46k triangles per thug at every distance is too much).
	var importer := ImporterMesh.new()
	for surface in range(source.get_surface_count()):
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		colors.resize(vertices.size())
		for i in range(vertices.size()):
			var v: Vector3 = vertices[i]
			colors[i] = Color((float(region_of(
				(v.y - bounds.position.y) / height,
				absf(v.x - center_x) / half_span
			)) + 0.5) / 8.0, 0.0, 0.0, 1.0)
		arrays[Mesh.ARRAY_COLOR] = colors
		var flags := 0
		var bones = arrays[Mesh.ARRAY_BONES]
		if bones != null and vertices.size() > 0 and bones.size() == vertices.size() * 8:
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		importer.add_surface(source.surface_get_primitive_type(surface), arrays, [], {}, null, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	return importer.get_mesh()

# height and reach are 0..1 fractions of the T-pose bounds.
static func region_of(height: float, reach: float) -> int:
	if reach > 0.8:
		return 1          # hands
	if height > 0.865 and reach < 0.13:
		return 0          # head and neck
	if reach > 0.17 and height > 0.68:
		return 2          # sleeves (arms out in the T-pose)
	if height > 0.53:
		return 3          # torso
	if height > 0.49:
		return 4          # belt
	if height > 0.055:
		return 5          # legs
	return 6              # shoes

static func is_ready() -> bool:
	return not _shared.is_empty()

static func clear_shared() -> void:
	_shared.clear()

func build(owner_thug, kind: int, gun_material: Material) -> void:
	thug = owner_thug
	name = "ThugModel"
	model = (_shared["scene"] as PackedScene).instantiate() as Node3D
	model.name = "Body"
	add_child(model)
	scale = Vector3.ONE * float(KIND_SCALE[kind])
	position = Vector3(0.0, -0.95, 0.0)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.root_node = NodePath("..")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library(LIBRARY_NAME, _shared["library"])
	var variants: Array = _shared["materials"][kind]
	# Tools and tests can pin an outfit with owner_thug.set_meta("outfit", index).
	var outfit_index: int = int(owner_thug.get_meta("outfit", randi() % variants.size())) % variants.size()
	var outfit: Material = variants[outfit_index]
	kind_materials = [outfit]
	flash_material = _shared["flash"]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.mesh = _shared["region_mesh"]
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in range(mesh_instance.mesh.get_surface_count()):
			mesh_instance.set_surface_override_material(s, outfit)
		meshes.append(mesh_instance)
	if kind == K_GUNMAN:
		# Only gunmen need the procedural layer (to aim the pistol).
		pose_modifier = ProceduralPoseModifierScript.new()
		pose_modifier.name = "ThugPose"
		skeleton.add_child(pose_modifier)
		if not pose_modifier.bind(skeleton):
			pose_modifier.queue_free()
			pose_modifier = null
	if kind == K_GUNMAN:  # a pistol in the right hand
		gun_hand = BoneAttachment3D.new()
		gun_hand.bone_name = "mixamorig_RightHand"
		skeleton.add_child(gun_hand)
		var gun := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.09, 0.15, 0.34)
		gun.mesh = box
		gun.position = Vector3(0.0, 0.09, 0.08)
		gun.material_override = gun_material
		gun_hand.add_child(gun)
	_play("idle")

# Node the gunman's shots come from (thug.gd uses right_arm as the muzzle).
func muzzle_node() -> Node3D:
	return gun_hand if gun_hand != null else self

func set_flash(on: bool) -> void:
	if on == flashing:
		return
	flashing = on
	for mesh_instance in meshes:
		for s in range(mesh_instance.mesh.get_surface_count()):
			mesh_instance.set_surface_override_material(
				s, flash_material if on else kind_materials[s % kind_materials.size()]
			)

func update_visual(delta: float) -> void:
	rotation.y = float(thug.facing_yaw) + MODEL_FORWARD_FIX
	var key := _key_for_state()
	if key != current_key:
		_play(key)
	_update_speed()
	_advance_animation(delta)
	_hold_segment_end()
	_update_aim(delta)

func _advance_animation(delta: float) -> void:
	if holding:
		anim_accumulator = 0.0
		return
	anim_accumulator += delta
	anim_tick += 1
	var interval := 1
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var distance: float = camera.global_position.distance_to(global_position)
		if distance > 35.0:
			interval = 4
		elif distance > 15.0:
			interval = 2
	if anim_tick % interval != 0:
		return
	player.advance(anim_accumulator)
	anim_accumulator = 0.0

func _key_for_state() -> String:
	var speed: float = Vector2(thug.velocity.x, thug.velocity.z).length()
	var gunman: bool = int(thug.kind) == K_GUNMAN
	match int(thug.state):
		S_IDLE:
			return "walk" if speed > 0.6 else "idle"
		S_CHASE:
			if speed > 3.0:
				return "run"
			return "walk" if speed > 0.8 else "stance"
		S_WINDUP:
			return "stance" if gunman else "windup"
		S_ATTACK:
			return "stance" if gunman else "strike"
		S_RECOVER:
			return "stance" if gunman else "recover"
		S_STAGGER, S_YANKED:
			return "recoil"
		S_LAUNCHED, S_HELD:
			return "flail"
		S_THROWN:
			return "airborne"
		S_KNOCKDOWN, S_DEFEATED:
			return "down"
		S_GETUP:
			return "getup"
		S_WEBBED:
			return current_key if current_key != "" else "stance"
	return "stance"

func _play(key: String) -> void:
	current_key = key
	var entry: Array = CLIPS[key]
	var clip_name := "%s/%s" % [LIBRARY_NAME, entry[0]]
	if not player.has_animation(clip_name):
		return
	var length: float = player.get_animation(clip_name).length
	var start: float = float(entry[1]) * length
	segment_end = float(entry[2]) * length
	segment_loops = bool(entry[3])
	var speed := 1.0
	var segment: float = maxf(segment_end - start, 0.01)
	match key:
		"windup":
			speed = segment / maxf(float(thug.windup_time), 0.05)
		"strike":
			speed = segment / 0.18
		"recover":
			speed = segment / 0.5
		"getup":
			speed = segment / 0.6
		"recoil":
			speed = segment / 0.3
	player.play(clip_name, BLEND, speed)
	player.seek(start, true)
	holding = int(thug.state) == S_WEBBED

func _hold_segment_end() -> void:
	if segment_loops or holding:
		return
	if player.current_animation_position >= segment_end - 0.001:
		player.seek(segment_end, true)
		holding = true

func _update_speed() -> void:
	if current_key in ["walk", "run"]:
		var speed: float = Vector2(thug.velocity.x, thug.velocity.z).length()
		var reference: float = 1.6 if current_key == "walk" else 6.5
		player.speed_scale = clampf(speed / reference, 0.6, 1.6)
	else:
		player.speed_scale = 1.0

# Gunman raises his pistol at Spider-Man; everyone else flinches their spine
# a little on a stagger. Both go through the procedural pose layer.
func _update_aim(_delta: float) -> void:
	if pose_modifier == null:
		return
	var aiming: bool = int(thug.kind) == K_GUNMAN and int(thug.state) in [S_CHASE, S_WINDUP, S_ATTACK, S_RECOVER]
	if aiming and thug.context != null:
		var target: Vector3 = thug.context.player.global_position + Vector3(0.0, 0.6, 0.0)
		var shoulder: Vector3 = global_position + Vector3(0.0, 1.45, 0.0) * scale.y
		var aim: Vector3 = (target - shoulder).normalized()
		pose_modifier.set_limb("right_arm", aim, aim, 0.9)
	else:
		pose_modifier.set_limb("right_arm", Vector3.DOWN, Vector3.DOWN, 0.0)
