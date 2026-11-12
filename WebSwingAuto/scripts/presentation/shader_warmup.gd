extends Node

# Startup shader warm-up. The Compatibility renderer compiles a material's shader
# the first time it is drawn, which showed up as 40-75 ms hitches the first time
# a crime group appeared (thug toon/outline materials, web cocoon and splat, the
# "!" beacon glyph) and on the first web strand / hit flash.
#
# Behind a brief LOADING overlay, this draws one of everything just in front of
# the camera for a few frames, then removes it. Skipped when headless (nothing is
# rendered there, and the tests shouldn't see probe thugs).

const ThugScript = preload("res://scripts/combat/thug.gd")
const CrimeSpawnerScript = preload("res://scripts/combat/crime_spawner.gd")
const WARMUP_FRAMES := 6
# A few seconds after the window opens the driver/engine has a one-off settling
# stall (measured 70-250 ms, ~3 s after the first frame, even with the player
# idle and most systems off). Keep the loading screen up past it, then wait for
# half a second of clean frames, so it never lands in gameplay.
const MIN_LOADING_SECONDS := 3.5
const QUIET_SECONDS := 0.5
const QUIET_FRAME_MS := 30.0
const MAX_LOADING_SECONDS := 6.0

var world
var probes: Array = []
var probe_thugs: Array = []
var frames_left := WARMUP_FRAMES
var overlay: CanvasLayer
var started := false
var probes_done := false
var loading_start_usec := 0
var last_frame_usec := 0
var last_slow_usec := 0

func _init(owner_world) -> void:
	world = owner_world
	name = "ShaderWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		world.loading = false
		queue_free()
		return
	_create_overlay()
	# Wait one frame so the camera has its first real position.
	call_deferred("_spawn_probes")

func _create_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.04, 0.10, 1.0)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(back)
	var label := Label.new()
	label.text = "LOADING..."
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_outline_color", Color(0.75, 0.05, 0.08))
	label.add_theme_constant_override("outline_size", 8)
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.position -= Vector2(110.0, 30.0)
	overlay.add_child(label)

func _spawn_probes() -> void:
	var camera: Camera3D = world.camera
	if camera == null:
		_finish()
		return
	var forward: Vector3 = -camera.global_basis.z
	var right: Vector3 = camera.global_basis.x
	var base: Vector3 = camera.global_position + forward * 7.0 - Vector3(0.0, 1.0, 0.0)
	var spawner = world.crime_spawner
	if spawner != null and not spawner.shared.is_empty():
		for kind in [ThugScript.Kind.BRAWLER, ThugScript.Kind.GUNMAN, ThugScript.Kind.BRUISER]:
			var thug = ThugScript.new()
			spawner.add_child(thug)
			thug.setup(world.combat, kind, spawner.shared, base + right * (float(kind) - 1.0) * 2.2)
			thug.remove_from_group("combat_enemies")
			thug.process_mode = Node.PROCESS_MODE_DISABLED
			thug.cocoon.visible = true
			thug.threat_bubble.visible = true
			thug.web_splat.visible = true
			probe_thugs.append(thug)
		var beacon: Label3D = CrimeSpawnerScript.make_beacon()
		spawner.add_child(beacon)
		beacon.global_position = base + Vector3(0.0, 3.0, 0.0)
		probes.append(beacon)
	var fx = world.comic_fx
	if fx != null:
		fx.hit_flash(base + Vector3(0.0, 1.0, 0.0), 1.0)
		fx.add_strand(base - right * 3.0 + Vector3(0.0, 3.0, 0.0), base + right * 3.0, 0.5, 0.4)
		if not probe_thugs.is_empty():
			fx.trigger_spider_sense(probe_thugs[0], 0.2)
	started = true

func _process(_delta: float) -> void:
	if not started:
		return
	var now := Time.get_ticks_usec()
	if loading_start_usec == 0:
		loading_start_usec = now
		last_slow_usec = now
	elif float(now - last_frame_usec) / 1000.0 > QUIET_FRAME_MS:
		last_slow_usec = now
	last_frame_usec = now
	if probes_done:
		var elapsed := float(now - loading_start_usec) / 1000000.0
		var quiet := float(now - last_slow_usec) / 1000000.0
		var min_seconds: float = 0.0 if "--quick-load" in OS.get_cmdline_user_args() else MIN_LOADING_SECONDS
		if (elapsed >= min_seconds and quiet >= QUIET_SECONDS) or elapsed >= MAX_LOADING_SECONDS:
			_close_loading()
		return
	# The camera only takes its real position on the first physics tick, so keep
	# the probes in front of wherever it is now; off-screen probes are culled and
	# would never compile anything.
	var camera: Camera3D = world.camera
	var forward: Vector3 = -camera.global_basis.z
	var right: Vector3 = camera.global_basis.x
	var up: Vector3 = camera.global_basis.y
	var base: Vector3 = camera.global_position + forward * 7.0 - up * 1.0
	for i in range(probe_thugs.size()):
		probe_thugs[i].global_position = base + right * (float(i) - 1.0) * 2.2
	for node in probes:
		node.global_position = base + up * 2.5
	var fx = world.comic_fx
	if fx != null:
		fx.hit_flash(base + up * 1.0, 1.0)
		if fx.strands.is_empty():
			fx.add_strand(base - right * 3.0 + up * 3.0, base + right * 3.0, 0.5, 0.4)
		else:
			fx.strands[0]["from"] = base - right * 3.0 + up * 3.0
			fx.strands[0]["to"] = base + right * 3.0
	if world.web_anchor_marker != null:
		world.web_anchor_marker.visible = true
		world.web_anchor_marker.global_position = base + up * 1.5 + right * 1.5
	frames_left -= 1
	if frames_left <= 0:
		_finish()

func _finish() -> void:
	probes_done = true
	for thug in probe_thugs:
		if is_instance_valid(thug):
			thug.queue_free()
	for node in probes:
		if is_instance_valid(node):
			node.queue_free()
	probe_thugs.clear()
	probes.clear()
	var fx = world.comic_fx
	if fx != null:
		fx.strands.clear()
		fx.spider_sense_time = 0.0
		for entry in fx.flashes:
			entry["life"] = 0.0
			entry["mesh"].visible = false
	if world.web_anchor_marker != null:
		world.web_anchor_marker.visible = false
	if world.camera == null:
		_close_loading()

func _close_loading() -> void:
	started = false
	world.loading = false
	world.loading_seconds = float(Time.get_ticks_usec() - loading_start_usec) / 1000000.0 if loading_start_usec > 0 else 0.0
	queue_free()
