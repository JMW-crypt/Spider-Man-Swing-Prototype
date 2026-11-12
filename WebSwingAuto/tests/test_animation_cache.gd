extends SceneTree

# The hero's animation library is cached in user:// (startup went from ~2.6 s
# to ~0.15 s). The cached library must be the same as a freshly built one.

const Presentation = preload("res://scripts/presentation/mixamo_hero_presentation.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	# A cached presentation (loads the cache, or builds and saves it).
	var first = Presentation.new()
	root.add_child(first)
	if not first.initialize():
		_fail("Presentation initializes with the animation cache enabled")
		return
	# Second one must hit the cache.
	var cached = Presentation.new()
	root.add_child(cached)
	if not cached.initialize() or not cached.animation_cache_hit:
		_fail("A second presentation loads the hero animations from the cache")
		return
	# Fresh build with the cache off, to compare against.
	var fresh = Presentation.new()
	fresh.use_animation_cache = false
	root.add_child(fresh)
	if not fresh.initialize() or fresh.animation_cache_hit:
		_fail("Presentation builds the library from source with the cache off")
		return

	var cached_library: AnimationLibrary = cached.character_animation_player.get_animation_library(Presentation.ANIMATION_LIBRARY_NAME)
	var fresh_library: AnimationLibrary = fresh.character_animation_player.get_animation_library(Presentation.ANIMATION_LIBRARY_NAME)
	var fresh_names := fresh_library.get_animation_list()
	var cached_names := cached_library.get_animation_list()
	fresh_names.sort()
	cached_names.sort()
	if fresh_names != cached_names:
		_fail("Cached library has the same clips (%d vs %d)" % [cached_names.size(), fresh_names.size()])
		return
	for clip_name in fresh_names:
		var a: Animation = fresh_library.get_animation(clip_name)
		var b: Animation = cached_library.get_animation(clip_name)
		if not is_equal_approx(a.length, b.length) or a.loop_mode != b.loop_mode or a.get_track_count() != b.get_track_count():
			_fail("Clip '%s' matches in length, loop and track count" % clip_name)
			return
		for t in range(a.get_track_count()):
			if a.track_get_path(t) != b.track_get_path(t) or a.track_get_type(t) != b.track_get_type(t):
				_fail("Clip '%s' track %d matches" % [clip_name, t])
				return
			for i in range(5):
				var time := a.length * float(i) / 4.0
				var va = _sample(a, t, time)
				var vb = _sample(b, t, time)
				if not _close(va, vb):
					_fail("Clip '%s' track %d matches at %.2f s (%s vs %s)" % [clip_name, t, time, va, vb])
					return
	if cached.superhero_clips.keys().size() != fresh.superhero_clips.keys().size():
		_fail("Cached presentation knows the same Superhero/pipeline clips")
		return
	for field in Presentation.FLIP_CACHE_FIELDS:
		if str(cached.get(field)) != str(fresh.get(field)):
			_fail("Cached flip info '%s' matches (%s vs %s)" % [field, cached.get(field), fresh.get(field)])
			return
	print("Animation cache tests passed. %d clips identical." % fresh_names.size())
	quit(0)

func _sample(animation: Animation, track: int, time: float):
	match animation.track_get_type(track):
		Animation.TYPE_POSITION_3D:
			return animation.position_track_interpolate(track, time)
		Animation.TYPE_ROTATION_3D:
			return animation.rotation_track_interpolate(track, time)
		Animation.TYPE_SCALE_3D:
			return animation.scale_track_interpolate(track, time)
	return animation.track_get_key_count(track)

func _close(a, b) -> bool:
	if a is Vector3:
		return (a - b).length() < 0.0005
	if a is Quaternion:
		return absf(a.dot(b)) > 0.99999
	return a == b

func _fail(message: String) -> void:
	push_error("Animation cache test failed: " + message)
	quit(1)
