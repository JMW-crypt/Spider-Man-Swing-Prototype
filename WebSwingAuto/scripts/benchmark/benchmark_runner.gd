extends Node

# Scripted benchmark / soak run. Started by world.gd when the game is launched
# with user args after `--`:
#   --benchmark             one ~60 s route, then quit
#   --soak=600              repeat the route for N seconds, sampling memory
#   --label=name            tag for this run in benchmark_log.txt
#   --scale=0.85            3D render scale for the run (default 1.0)
#   --uncapped=0            keep vsync / FPS cap (default: uncapped, to measure headroom)
#
# The route is keyed to physics ticks (60 Hz), not wall time, so every run feeds
# the game the same inputs whatever the frame rate. Results are appended to
# benchmark_log.txt in the Godot root folder.

const ThugScript = preload("res://scripts/combat/thug.gd")
const BENCH_SEED := 12027
const HITCH_MS := 33.3
const ROUTE_TICKS := 3600  # 60 s at 60 Hz
const PHASES := [
	["settle", 0, 120],
	["on_foot", 120, 720],
	["swing", 720, 1920],
	["wall_crawl", 1920, 2400],
	["fight", 2400, 3600],
]
const MOVE_ACTIONS := ["move_forward", "move_backward", "move_left", "move_right",
	"camera_left", "camera_right", "web_swing", "jump", "combat_punch",
	"combat_kick", "combat_web", "combat_grab"]

var world
var label := "run"
var soak_seconds := 0.0
var render_scale := 1.0
var uncapped := true
var no_crime := false  # diagnostic: no street-crime spawning
var disabled_nodes: PackedStringArray = []  # diagnostic: switch systems off by node name

var tick := 0
var loop_index := 0
var started_usec := 0
var last_frame_usec := 0
var startup_ms := 0
var frame_times := PackedFloat32Array()  # ms, measured frames only (packed: the soak keeps ~100k)
var phase_frames: Dictionary = {}           # phase -> {"ms": float, "frames": int, "draws": int}
var draw_calls_sum := 0.0
var draw_calls_max := 0
var primitives_sum := 0.0
var primitives_max := 0
var objects_max := 0
var video_mem_max := 0
var static_mem_max := 0
var soak_samples: Array = []
var next_sample_s := 0.0
var errors := 0
var warnings := 0
var error_samples: Array[String] = []
var logger = null
var wall_target := {}
var finished := false

func _init(owner_world) -> void:
	world = owner_world
	name = "BenchmarkRunner"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	startup_ms = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--label="):
			label = arg.get_slice("=", 1)
		elif arg.begins_with("--soak="):
			soak_seconds = float(arg.get_slice("=", 1))
		elif arg.begins_with("--scale="):
			render_scale = float(arg.get_slice("=", 1))
		elif arg == "--uncapped=0":
			uncapped = false
		elif arg.begins_with("--trace="):
			trace_from = int(arg.get_slice("=", 1))
		elif arg == "--nocrime":
			no_crime = true
		elif arg.begins_with("--disable="):
			disabled_nodes = arg.get_slice("=", 1).split(",")
	_install_logger()
	seed(BENCH_SEED)
	if world.crime_spawner != null:
		world.crime_spawner.rng.seed = BENCH_SEED
		if no_crime:
			world.crime_spawner.max_groups = 0
	call_deferred("_apply_display")

func _apply_display() -> void:
	for node_name in disabled_nodes:
		var node: Node = world.find_child(node_name, true, false)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node is CanvasItem or node is Node3D:
				node.visible = false
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = render_scale
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	if uncapped:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0

func _install_logger() -> void:
	var logger_script = load("res://scripts/benchmark/benchmark_logger.gd")
	if logger_script == null or not OS.has_method("add_logger"):
		return
	logger = logger_script.new()
	logger.runner = self
	OS.add_logger(logger)

func note_log(is_error: bool, text: String) -> void:
	if is_error:
		errors += 1
	else:
		warnings += 1
	if error_samples.size() < 12 and not error_samples.has(text):
		error_samples.append(text)

# ------------------------------------------------------------------ route

func _physics_process(_delta: float) -> void:
	if finished or world.loading:
		return
	if world.wall_crawl_controller.active:
		wall_crawl_seen = true
	if world.web_active:
		web_ticks += 1
	var t := tick
	_drive(t)
	tick += 1
	if tick >= ROUTE_TICKS:
		loop_index += 1
		if soak_seconds > 0.0 and _elapsed_s() < soak_seconds:
			tick = PHASES[1][1]  # Loop the route without the settle phase.
			_cleanup_fight()
		else:
			_finish()

func _drive(t: int) -> void:
	world.combat.invulnerable = 999.0
	world.combat.health = world.combat_tuning.player_max_health
	match _phase_of(t):
		"settle":
			if t == 0:
				_release_all()
				world.reset_player()
		"on_foot":
			_hold("move_forward", true)
			_hold("camera_right", t >= 300 and t < 390)
			_hold("move_right", t >= 480 and t < 600)
		"swing":
			if t == 720:
				_release_all()
				world.reset_player()
				world.player.global_position = Vector3(0.0, 45.0, -40.0)
				world.player.velocity = Vector3(0.0, 0.0, -30.0)
			_hold("move_forward", true)
			# Hold R2 ~2 s, let go ~0.5 s: release boost, regrab, across chunks.
			_hold("web_swing", (t - 720) % 150 < 120)
		"wall_crawl":
			if t == 1920:
				_release_all()
				_place_at_wall()
			_hold("move_forward", true)
			_hold("jump", t >= 1922 and t < 1926)
		"fight":
			if t == 2400:
				_release_all()
				world.reset_player()
				world.player.global_position = Vector3(0.0, 1.0, 0.0)
				_spawn_fight()
			var f := t - 2400
			_hold("combat_punch", f % 14 < 2)
			_hold("combat_kick", f % 70 >= 40 and f % 70 < 42)
			_hold("combat_web", f % 110 >= 90 and f % 110 < 92)
			_hold("combat_grab", f % 300 >= 200 and f % 300 < 202 or f % 300 >= 230 and f % 300 < 232)
			_hold("move_left", f % 240 < 60)

func _phase_of(t: int) -> String:
	for phase in PHASES:
		if t >= phase[1] and t < phase[2]:
			return phase[0]
	return "fight"

func _hold(action: String, down: bool) -> void:
	if down and not Input.is_action_pressed(action):
		Input.action_press(action, 1.0)
	elif not down and Input.is_action_pressed(action):
		Input.action_release(action)

func _release_all() -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)

# Put the player in the air just off the nearest wall, facing it, so holding
# forward auto-grabs it and crawls up.
func _place_at_wall() -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var origin: Vector3 = world.player.global_position
	origin.y = maxf(origin.y, 6.0)
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 120.0, 1, [world.player.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty() or absf(hit["normal"].y) > 0.3:
			continue
		world.reset_player()
		world.player.global_position = hit["position"] + hit["normal"] * 1.4
		world.player.velocity = -hit["normal"] * 6.0 + Vector3(0.0, 4.0, 0.0)
		world.character_heading_yaw = atan2(hit["normal"].x, hit["normal"].z)
		wall_target = hit
		return

var fight_thugs: Array = []

func _spawn_fight() -> void:
	_cleanup_fight()
	var spawner = world.crime_spawner
	for i in range(6):
		var angle := TAU * float(i) / 6.0
		var thug = ThugScript.new()
		spawner.add_child(thug)
		var kind: int = [ThugScript.Kind.BRAWLER, ThugScript.Kind.GUNMAN, ThugScript.Kind.BRUISER][i % 3]
		thug.setup(world.combat, kind, spawner.shared, world.player.global_position + Vector3(sin(angle), 0.0, cos(angle)) * 6.0)
		fight_thugs.append(thug)

func _cleanup_fight() -> void:
	for thug in fight_thugs:
		if is_instance_valid(thug):
			thug.queue_free()
	fight_thugs.clear()

# ------------------------------------------------------------------ measuring

func _process(_delta: float) -> void:
	if finished or world.loading:
		return
	var now := Time.get_ticks_usec()
	if started_usec == 0:
		started_usec = now
		last_frame_usec = now
		return
	var frame_ms := float(now - last_frame_usec) / 1000.0
	last_frame_usec = now
	var phase := _phase_of(tick)
	if phase == "settle" and loop_index == 0:
		return
	frame_times.append(frame_ms)
	process_ms_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	physics_ms_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var chunk_count: int = world.city_streamer.get_loaded_chunk_count() if world.city_streamer != null else 0
	if frame_ms > HITCH_MS and hitch_log.size() < 20:
		hitch_log.append("hitch %.1f ms (process %.1f, physics %.1f, draws %d)  tick=%d phase=%s loop=%d chunks %d->%d web=%s thugs=%d" % [
			frame_ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			tick, phase, loop_index, last_chunk_count, chunk_count, str(world.web_active),
			get_tree().get_nodes_in_group("combat_enemies").size()])
		var vp_rid := get_viewport().get_viewport_rid()
		hitch_log.append("      render cpu=%.1f ms gpu=%.1f ms (previous frame %.1f/%.1f)" % [
			RenderingServer.viewport_get_measured_render_time_cpu(vp_rid),
			RenderingServer.viewport_get_measured_render_time_gpu(vp_rid), last_render_cpu, last_render_gpu])
		hitch_log.append("      state=%s anim=%s->%s speed=%.1f on_wall=%s pos=%s" % [
			world.get_traversal_state_name(), last_anim,
			world.mixamo_hero_presentation.get_active_animation_state() if world.mixamo_hero_presentation != null else "-",
			world.player.velocity.length(), str(world.player.is_on_wall()), str(world.player.global_position.snapped(Vector3.ONE))])
	last_chunk_count = chunk_count
	if trace_from >= 0 and tick >= trace_from and tick < trace_from + 40:
		trace_log.append("  trace tick=%d %.1f ms chunks=%d queue=%d z=%.1f anim=%s speed=%.1f render=%.1f/%.1f" % [
			tick, frame_ms, chunk_count, world.city_streamer.build_queue.size(), world.player.global_position.z, world.mixamo_hero_presentation.get_active_animation_state(), Vector2(world.player.velocity.x, world.player.velocity.z).length(),
			RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	last_render_cpu = RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
	last_render_gpu = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	render_gpu_sum += last_render_gpu
	render_cpu_sum += last_render_cpu
	if world.mixamo_hero_presentation != null:
		last_anim = world.mixamo_hero_presentation.get_active_animation_state()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	draw_calls_sum += draws
	draw_calls_max = maxi(draw_calls_max, draws)
	primitives_sum += prims
	primitives_max = maxi(primitives_max, prims)
	objects_max = maxi(objects_max, objects)
	video_mem_max = maxi(video_mem_max, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
	static_mem_max = maxi(static_mem_max, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	var bucket: Dictionary = phase_frames.get(phase, {"ms": 0.0, "frames": 0, "draws": 0, "worst": 0.0})
	bucket["ms"] += frame_ms
	bucket["frames"] += 1
	bucket["draws"] += draws
	bucket["worst"] = maxf(bucket["worst"], frame_ms)
	phase_frames[phase] = bucket
	if soak_seconds > 0.0 and _elapsed_s() >= next_sample_s:
		next_sample_s += 30.0
		soak_samples.append(_memory_sample())

func _elapsed_s() -> float:
	return float(Time.get_ticks_usec() - started_usec) / 1000000.0 if started_usec > 0 else 0.0

func _memory_sample() -> Dictionary:
	return {
		"t": int(_elapsed_s()),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
	}

func _remove_logger() -> void:
	# The engine logs at shutdown (after scripts are torn down); a GDScript logger
	# still registered then can crash the process on exit.
	if logger != null and OS.has_method("remove_logger"):
		OS.remove_logger(logger)
		logger = null

func _exit_tree() -> void:
	_remove_logger()

func _finish() -> void:
	finished = true
	_release_all()
	var report := build_report()
	print(report)
	var path := ProjectSettings.globalize_path("res://").path_join("../benchmark_log.txt").simplify_path()
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_string(report + "\n")
		file.close()
	get_tree().quit(0)

func build_report() -> String:
	var count := frame_times.size()
	var total_ms := 0.0
	var worst := 0.0
	var hitches := 0
	for ms in frame_times:
		total_ms += ms
		worst = maxf(worst, ms)
		if ms > HITCH_MS:
			hitches += 1
	var sorted := frame_times.duplicate()
	sorted.sort()
	var low_count := maxi(1, count / 100)
	var low_ms := 0.0
	for i in range(low_count):
		low_ms += sorted[count - 1 - i]
	low_ms /= float(low_count)
	var avg_fps := 1000.0 * count / maxf(total_ms, 0.001)
	var lines: Array[String] = []
	lines.append("===== %s  [%s]  %s  renderer=%s  scale=%.2f  uncapped=%s  window=%s" % [
		label, Time.get_datetime_string_from_system(false, true), "soak %ds" % int(soak_seconds) if soak_seconds > 0.0 else "benchmark",
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), render_scale, str(uncapped),
		str(get_viewport().get_visible_rect().size)])
	lines.append("frames=%d  avg_fps=%.1f  1%%_low_fps=%.1f  max_frame_ms=%.1f  hitches(>33ms)=%d" % [
		count, avg_fps, 1000.0 / maxf(low_ms, 0.001), worst, hitches])
	lines.append("draw_calls avg=%d max=%d  primitives avg=%d max=%d  objects max=%d" % [
		int(draw_calls_sum / maxf(count, 1)), draw_calls_max,
		int(primitives_sum / maxf(count, 1)), primitives_max, objects_max])
	lines.append("per frame: render cpu avg=%.2f ms  render gpu avg=%.2f ms  (engine monitors: process %.2f, physics %.2f)" % [
		render_cpu_sum / maxf(count, 1), render_gpu_sum / maxf(count, 1),
		process_ms_sum / maxf(count, 1), physics_ms_sum / maxf(count, 1)])
	lines.append("video_mem max=%.0f MB  static_mem max=%.0f MB  startup(engine+world ready)=%d ms  loading screen=%.1f s" % [
		video_mem_max / 1048576.0, static_mem_max / 1048576.0, startup_ms, world.loading_seconds])
	for phase in PHASES:
		var bucket: Dictionary = phase_frames.get(phase[0], {})
		if bucket.is_empty():
			continue
		lines.append("  %-10s avg_fps=%.1f  worst_ms=%.1f  draws_avg=%d" % [
			phase[0], 1000.0 * bucket["frames"] / maxf(bucket["ms"], 0.001), bucket["worst"],
			int(bucket["draws"] / maxf(bucket["frames"], 1))])
	var hurt := 0
	for thug in fight_thugs:
		if is_instance_valid(thug) and thug.health < thug.max_health:
			hurt += 1
	lines.append("  route check: web attached %.1f s, wall crawl reached=%s, thugs hurt %d/%d, end pos=%s" % [
		web_ticks / 60.0, str(wall_crawl_seen), hurt, fight_thugs.size(), str(world.player.global_position.snapped(Vector3.ONE))])
	for entry in trace_log:
		lines.append(entry)
	for entry in hitch_log:
		lines.append("  " + entry)
	lines.append("errors=%d warnings=%d" % [errors, warnings])
	for sample in error_samples:
		lines.append("  log: " + sample.substr(0, 160))
	for sample in soak_samples:
		lines.append("  soak t=%4ds static=%.1fMB video=%.1fMB objects=%d nodes=%d orphans=%d resources=%d" % [
			sample["t"], sample["static_mb"], sample["video_mb"], sample["objects"],
			sample["nodes"], sample["orphans"], sample["resources"]])
	return "\n".join(lines)

var wall_crawl_seen := false
var web_ticks := 0
var hitch_log: Array[String] = []
var process_ms_sum := 0.0
var physics_ms_sum := 0.0
var last_chunk_count := 0
var last_anim := ""
var trace_from := -1  # diagnostic: --trace=TICK logs every frame for 40 ticks
var trace_log: Array[String] = []
var last_render_cpu := 0.0
var last_render_gpu := 0.0
var render_gpu_sum := 0.0
var render_cpu_sum := 0.0
var anim_changes: Array[String] = []
