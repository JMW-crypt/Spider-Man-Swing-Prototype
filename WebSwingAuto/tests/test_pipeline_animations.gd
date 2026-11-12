extends SceneTree

# Animation-pipeline clips in the hero presentation. The GLBs are git-ignored
# (like local_reference/), so on a machine without them this only checks the
# fallback; with them it checks loading, loop flags and the new states.

const Presentation = preload("res://scripts/presentation/mixamo_hero_presentation.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _ground(presentation, speed: float, frames: int) -> void:
	for i in range(frames):
		presentation.update_presentation(1.0 / 60.0, Vector3(0.0, 0.0, -speed), true, "none", false, "", Vector2.ZERO)
		presentation.animation_tree.advance(1.0 / 60.0)

func _run_tests() -> void:
	var presentation = Presentation.new()
	root.add_child(presentation)
	if not presentation.initialize():
		_fail("Presentation initializes with pipeline clips present or absent")
		return
	var library: AnimationLibrary = presentation.character_animation_player.get_animation_library(
		Presentation.ANIMATION_LIBRARY_NAME
	)
	var available := true
	for clip_name in Presentation.PIPELINE_SOURCES:
		var path: String = Presentation.PIPELINE_ROOT + String(Presentation.PIPELINE_SOURCES[clip_name][0])
		if not ResourceLoader.exists(path):
			available = false
	var state_machine := presentation.animation_tree.tree_root as AnimationNodeStateMachine
	if not available:
		var idle_node := state_machine.get_node("idle") as AnimationNodeAnimation
		if idle_node == null or String(idle_node.animation) != "mixamo/idle":
			_fail("Without pipeline files the original idle clip is used")
			return
		print("Pipeline animation tests passed (pipeline files absent: fallback only).")
		quit(0)
		return

	for clip_name in Presentation.PIPELINE_SOURCES:
		if not library.has_animation(clip_name):
			_fail("Pipeline clip %s is loaded and retargeted to the Mixamo rig" % clip_name)
			return
		var animation: Animation = library.get_animation(clip_name)
		var loops: bool = bool(Presentation.PIPELINE_SOURCES[clip_name][1])
		if (animation.loop_mode == Animation.LOOP_LINEAR) != loops:
			_fail("Pipeline clip %s has the right loop mode" % clip_name)
			return
		for t in range(animation.get_track_count()):
			var bone := String(animation.track_get_path(t).get_subname(0)) if animation.track_get_path(t).get_subname_count() > 0 else ""
			if bone != "" and not bone in ["position", "rotation", "scale"] and presentation.character_skeleton.find_bone(bone) < 0:
				_fail("Pipeline clip %s targets only bones of the hero rig (%s)" % [clip_name, bone])
				return
	var idle := state_machine.get_node("idle") as AnimationNodeAnimation
	if idle == null or String(idle.animation) != "mixamo/pipe_ninja_idle":
		_fail("Idle uses the ninja idle")
		return
	if not state_machine.has_node(Presentation.SKID_STOP_STATE) or not state_machine.has_node(Presentation.CROUCH_IDLE_STATE):
		_fail("Skid stop and crouched idle states exist")
		return

	# A fast run that stops dead plays the skid.
	_ground(presentation, 14.0, 30)
	if presentation.get_active_animation_state() != "run":
		_fail("Running at 14 m/s uses the run state (got %s)" % presentation.get_active_animation_state())
		return
	_ground(presentation, 1.0, 4)
	if presentation.get_active_animation_state() != Presentation.SKID_STOP_STATE:
		_fail("Stopping from a fast run plays the skid stop (got %s)" % presentation.get_active_animation_state())
		return
	# A gentle stop does not.
	presentation.reset_presentation()
	_ground(presentation, 0.0, 60)
	_ground(presentation, 3.0, 30)
	_ground(presentation, 0.0, 6)
	if presentation.get_active_animation_state() == Presentation.SKID_STOP_STATE:
		_fail("Stopping from a slow jog does not skid")
		return
	# Standing still long enough drops into the crouched idle; moving leaves it.
	_ground(presentation, 0.0, int(Presentation.CROUCH_IDLE_DELAY * 60.0) + 20)
	if presentation.get_active_animation_state() != Presentation.CROUCH_IDLE_STATE:
		_fail("Standing still drops into the crouched idle (got %s)" % presentation.get_active_animation_state())
		return
	_ground(presentation, 6.0, 20)
	if presentation.get_active_animation_state() != "run":
		_fail("Moving leaves the crouched idle")
		return
	# Airborne never shows the ground-only states.
	presentation.update_presentation(1.0 / 60.0, Vector3(0.0, -5.0, -1.0), false, "none", false, "", Vector2.ZERO)
	presentation.animation_tree.advance(0.25)
	if presentation.get_active_animation_state() in [Presentation.SKID_STOP_STATE, Presentation.CROUCH_IDLE_STATE]:
		_fail("Skid and crouch states are ground-only")
		return
	print("Pipeline animation tests passed.")
	quit(0)

func _fail(test_name: String) -> void:
	push_error("Pipeline animation test failed: " + test_name)
	quit(1)
