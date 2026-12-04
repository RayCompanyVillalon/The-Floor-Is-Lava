# game_manager.gd - Main game manager for "The Floor Is Lava"
# A 3D platforming survival game.
#
# Controls:
#   WASD / Arrow keys ....... move (relative to the camera)
#   Space ................... jump; press again in mid-air for a double jump
#   Hold Right Mouse + drag . orbit the camera (left/right/up/down)
#   (while airborne next to a climbable wall) move up/down to climb - drains stamina

extends Node3D

# ------------------------------------------------------------------ state

enum GameState { PLAYING, LEVEL_COMPLETE, GAME_OVER }

var current_state: int = GameState.PLAYING
var current_level: int = 0
var total_levels: int = 10
var transition_timer: float = 0.0
var message: String = ""

# objects (rebuilt every level)
var player: CharacterBody3D = null
var player_mesh: MeshInstance3D = null
var lava: StaticBody3D = null
var exit_node: Node3D = null
var moving_platforms: Array = []
var buttons: Array = []
var camera: Camera3D = null

# gameplay values
var stamina: float = 100.0
var stamina_max: float = 150.0
var climbing: bool = false
var dead: bool = false

var level_name: String = ""
var buttons_needed: int = 1
var buttons_pressed: int = 0
var exit_open: bool = false
var level_time: float = 0.0
var lava_started: bool = false
var fall_limit: float = -35.0
var camera_base_distance: float = 10.0
var cannons: Array = []
var projectiles: Array = []
var on_ice: bool = false
var dash_cooldown: float = 0.0
var show_help: bool = true
var debug_open: bool = false
var current_wall: Node3D = null
var current_wall_top: float = 0.0
# grapple state
var grappling: bool = false          # attached and swinging
var firing: bool = false             # tether projectile in flight
var grapple_point: Vector3 = Vector3.ZERO
var grapple_length: float = 0.0
var fire_from: Vector3 = Vector3.ZERO
var fire_to: Vector3 = Vector3.ZERO
var rope_mesh: MeshInstance3D = null
var tether_proj: MeshInstance3D = null
var crosshair: Label = null

# movement tuning
const SPEED: float = 8.0             # target rolling speed
const SPEED_MAX: float = 10.5        # hard cap (momentum can carry you a bit past SPEED)
const GROUND_ACCEL: float = 26.0     # how fast you build speed on the ground
const AIR_ACCEL: float = 11.0        # limited air control
const GROUND_FRICTION: float = 10.0  # how fast you coast to a stop (low = slippery, rolls on)
const AIR_FRICTION: float = 1.5
const ICE_ACCEL: float = 8.0         # very little grip on ice
const ICE_FRICTION: float = 1.2      # almost no friction on ice
const BOUNCE_PAD_SPEED: float = 18.0  # launch speed off a bounce pad (2x the old bounce)
const DASH_SPEED: float = 24.0       # Shift dash burst speed (camera-relative)
const DASH_COOLDOWN: float = 0.7

# grappling hook
const GRAPPLE_RANGE: float = 70.0     # max ray length to find an anchor
const GRAPPLE_MIN_LEN: float = 2.5
const GRAPPLE_MAX_LEN: float = 34.0   # clamp the rope length
const GRAPPLE_REEL: float = 6.0       # metres/sec pulled in while attached
const GRAPPLE_PROJ_SPEED: float = 60.0 # tether projectile travel speed
const GRAVITY: float = 18.0
const JUMP_VELOCITY: float = 11.0         # first jump: higher, snappier arc
const DOUBLE_JUMP_VELOCITY: float = 10.0  # second, mid-air jump
const MAX_JUMPS: int = 2
const CLIMB_SPEED: float = 3.5
const CLIMB_DRAIN: float = 16.0
const CLIMB_REGEN: float = 14.0

# jump state
var jumps_used: int = 0
var was_on_floor: bool = false

# orbit camera (right-mouse drag to look around)
var camera_yaw: float = 0.0
var camera_pitch: float = 0.30
var camera_distance: float = 10.0
var camera_height: float = 1.5
var right_mouse_held: bool = false
const MOUSE_SENS: float = 0.0055
const PITCH_MIN: float = -0.35
const PITCH_MAX: float = 1.25

# ui
var hud: Label = null
var center_msg: Label = null
var debug_label: Label = null
var death_label: Label = null
var death_overlay: ColorRect = null
var death_sfx: AudioStreamPlayer = null
var souls_font: Font = null
var death_fade: float = 0.0

# ------------------------------------------------------------------ setup

var _dbg_t: float = 0.0
var _shot_frames: int = -1
var _dieshot: bool = false
var _grappleshot: bool = false

func _ready():
	print("=== The Floor Is Lava - v1.0 ===")
	setup_input()
	setup_environment()
	setup_ui()
	var args := OS.get_cmdline_user_args()
	var start_level := 0
	for a in args:
		if a.begins_with("--shot="):
			start_level = int(a.substr(7))
			_shot_frames = 0
		elif a.begins_with("--level="):
			start_level = int(a.substr(8))
		elif a == "--shot":
			_shot_frames = 0
		elif a == "--dieshot":
			_shot_frames = 0
			_dieshot = true
		elif a == "--grappleshot":
			_shot_frames = 0
			_grappleshot = true
	current_level = start_level
	load_level(start_level)
	if args.has("--selftest"):
		_run_selftest()

func setup_input():
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("jump", [KEY_SPACE])
	_add_action("dash", [KEY_SHIFT])

func _add_action(action_name: String, keys: Array):
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action_name, ev)

func setup_environment():
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.9
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)

func setup_ui():
	var layer := CanvasLayer.new()
	add_child(layer)

	# load the death font + sfx if present (original OFL font & synthesized sound)
	if ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		souls_font = load("res://assets/fonts/Cinzel.ttf")

	# full-screen darkening overlay for the death screen
	death_overlay = ColorRect.new()
	death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_overlay.color = Color(0, 0, 0, 0)
	death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(death_overlay)

	# "YOU DIED" title
	death_label = Label.new()
	death_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.add_theme_font_size_override("font_size", 110)
	death_label.add_theme_color_override("font_color", Color(0.66, 0.05, 0.05))
	death_label.add_theme_constant_override("outline_size", 10)
	death_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	death_label.add_theme_constant_override("shadow_offset_x", 0)
	death_label.text = "YOU DIED"
	death_label.visible = false
	death_label.modulate = Color(1, 1, 1, 0)
	if souls_font:
		death_label.add_theme_font_override("font", souls_font)
	layer.add_child(death_label)

	death_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/you_died.wav"):
		death_sfx.stream = load("res://assets/audio/you_died.wav")
	death_sfx.volume_db = -3.0
	add_child(death_sfx)

	hud = Label.new()
	hud.position = Vector2(24, 18)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)

	center_msg = Label.new()
	center_msg.set_anchors_preset(Control.PRESET_CENTER)
	center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg.add_theme_font_size_override("font_size", 40)
	center_msg.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	layer.add_child(center_msg)

	debug_label = Label.new()
	debug_label.position = Vector2(24, 120)
	debug_label.add_theme_font_size_override("font_size", 18)
	debug_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	debug_label.visible = false
	layer.add_child(debug_label)

	# grappling crosshair (follows the mouse)
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.custom_minimum_size = Vector2(28, 28)
	crosshair.size = Vector2(28, 28)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 30)
	crosshair.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	crosshair.add_theme_constant_override("outline_size", 4)
	crosshair.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	layer.add_child(crosshair)

	# the visible rope (3D line from player to anchor)
	rope_mesh = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.045
	rm.bottom_radius = 0.045
	rm.height = 1.0
	rope_mesh.mesh = rm
	rope_mesh.material_override = _mat(Color(0.85, 0.85, 0.95))
	rope_mesh.visible = false
	add_child(rope_mesh)

	# the hook projectile (flies from the player to the anchor)
	tether_proj = MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.16
	tm.height = 0.32
	tether_proj.mesh = tm
	tether_proj.material_override = _mat(Color(1.0, 0.9, 0.3), true)
	tether_proj.visible = false
	add_child(tether_proj)

# ------------------------------------------------------------------ loop

func _process(delta: float):
	update_hud()
	# crosshair follows the mouse cursor
	if crosshair and DisplayServer.get_name() != "headless":
		crosshair.position = get_viewport().get_mouse_position() - Vector2(14, 14)
	# optional screenshot mode: run with  -- --shot
	if _shot_frames >= 0:
		_shot_frames += 1
		if _dieshot and _shot_frames == 20:
			kill_player("debug")
		if _grappleshot and _shot_frames == 20:
			grapple_point = player.position + Vector3(2, 12, 3)
			grapple_length = 12.0
			grappling = true
		if _shot_frames == 110:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var shot_path := "/tmp/floor_shot_%d.png" % (current_level + 1)
			img.save_png(shot_path)
			print("[shot] saved ", shot_path)
			get_tree().quit()
			return
	match current_state:
		GameState.GAME_OVER:
			death_fade = min(1.0, death_fade + delta / 1.5)
			if death_overlay:
				death_overlay.color = Color(0, 0, 0, 0.62 * death_fade)
			if death_label:
				death_label.modulate = Color(1, 1, 1, death_fade)
			transition_timer -= delta
			if transition_timer <= 0:
				hide_death_screen()
				respawn_player()
		GameState.LEVEL_COMPLETE:
			transition_timer -= delta
			if transition_timer <= 0:
				advance_level()

func _physics_process(delta: float):
	if current_state != GameState.PLAYING:
		return
	update_game(delta)
	# optional physics probe: run with  -- --debug-physics
	if player and OS.get_cmdline_user_args().has("--debug-physics"):
		_dbg_t += delta
		if _dbg_t >= 1.0:
			_dbg_t = 0.0
			print("[probe] player=%s on_floor=%s lava_y=%.2f stamina=%.0f state=%d" % [
				str(player.position.snapped(Vector3(0.1, 0.1, 0.1))),
				str(player.is_on_floor()), lava.position.y, stamina, current_state])

# input: LMB (hold) = grapple, RMB = orbit camera, wheel = zoom
func _input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_grapple()
		else:
			release_grapple()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		right_mouse_held = event.pressed
	elif event is InputEventMouseMotion and right_mouse_held:
		camera_yaw -= event.relative.x * MOUSE_SENS
		camera_pitch = clamp(camera_pitch + event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = clamp(camera_distance - 1.5, 6.0, 46.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = clamp(camera_distance + 1.5, 6.0, 46.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_K:
				show_help = not show_help
			KEY_Y:
				debug_open = not debug_open
			KEY_P:
				if debug_open:
					skip_level()

func skip_level():
	current_level = (current_level + 1) % total_levels
	print("[debug] skipping to chamber ", current_level + 1)
	load_level(current_level)

# ------------------------------------------------------------------ grappling hook

func _aim_ray() -> Dictionary:
	# ray from the camera through the crosshair (mouse position)
	var mp := get_viewport().get_mouse_position()
	var from: Vector3 = camera.project_ray_origin(mp)
	var dir: Vector3 = camera.project_ray_normal(mp)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * GRAPPLE_RANGE)
	q.collide_with_areas = false
	q.exclude = [player.get_rid()]
	return space.intersect_ray(q)

func press_grapple():
	if dead or grappling or firing or not player or not camera:
		return
	var hit := _aim_ray()
	if hit.is_empty():
		return
	var obj = hit.get("collider")
	if not (obj is StaticBody3D) or obj.get_meta("is_lava", false):
		return                                    # can't grapple lava
	var target: Vector3 = hit.get("position")
	if player.global_position.distance_to(target) < GRAPPLE_MIN_LEN:
		return
	fire_from = player.global_position + Vector3(0, 0.5, 0)
	fire_to = target
	firing = true
	grappling = false
	if tether_proj:
		tether_proj.visible = true
		tether_proj.global_position = fire_from

func release_grapple():
	grappling = false
	firing = false
	if rope_mesh:
		rope_mesh.visible = false
	if tether_proj:
		tether_proj.visible = false

func attach(point: Vector3):
	grapple_point = point
	grapple_length = clamp(player.global_position.distance_to(point), GRAPPLE_MIN_LEN, GRAPPLE_MAX_LEN)
	grappling = true
	firing = false
	if tether_proj:
		tether_proj.visible = false

func update_grapple(delta: float):
	if not player:
		return
	# ---- tether projectile in flight ----
	if firing:
		var cur: Vector3 = tether_proj.global_position if tether_proj else fire_from
		var to_t: Vector3 = fire_to - cur
		var step: float = GRAPPLE_PROJ_SPEED * delta
		if to_t.length() <= step:
			if tether_proj:
				tether_proj.global_position = fire_to
			attach(fire_to)
		elif tether_proj:
			tether_proj.global_position = cur + to_t.normalized() * step
		_draw_rope(tether_proj.global_position if tether_proj else fire_from)
		return
	if not grappling:
		return
	# ---- attached: momentum swing on the rope ----
	var to_anchor: Vector3 = grapple_point - player.position
	var d: float = to_anchor.length()
	if d < 0.15:
		release_grapple()
		return
	var dir: Vector3 = to_anchor / d
	grapple_length = max(GRAPPLE_MIN_LEN, grapple_length - GRAPPLE_REEL * delta)  # reel in
	if d > grapple_length:
		player.position = grapple_point - dir * grapple_length
		var radial: float = player.velocity.dot(dir)
		if radial < 0.0:
			player.velocity -= dir * radial
	_draw_rope(grapple_point)

func _draw_rope(end_point: Vector3):
	if not rope_mesh:
		return
	var vec: Vector3 = end_point - player.position
	var dist: float = vec.length()
	if dist < 0.05:
		rope_mesh.visible = false
		return
	rope_mesh.visible = true
	var dn: Vector3 = vec / dist
	var ref := Vector3.UP if abs(dn.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var xx: Vector3 = ref.cross(dn).normalized()
	var zz: Vector3 = dn.cross(xx).normalized()
	rope_mesh.transform = Transform3D(Basis(xx, dn, zz).scaled(Vector3(1.0, dist, 1.0)), player.position + vec * 0.5)

# automated check of jump / double-jump / mouse-look:  -- --selftest
func _press_jump_for_frames(n: int):
	Input.action_press("jump")
	for i in range(n):
		await get_tree().physics_frame
	Input.action_release("jump")

func _run_selftest():
	# keep hazards from interfering with the checks
	lava_started = false
	for c in cannons:
		c.set_meta("interval", 99999.0)
	# move to a clear column of the chamber (no platform overhead) for the jump tests
	player.position = Vector3(4, 1.0, 4)
	player.velocity = Vector3.ZERO
	jumps_used = 0
	for i in range(14):
		await get_tree().physics_frame
	print("[test] settled y=%.2f on_floor=%s jumps_used=%d" % [player.position.y, str(player.is_on_floor()), jumps_used])

	# jump #1
	await _press_jump_for_frames(3)
	print("[test] jump1 -> vy=%.2f jumps_used=%d on_floor=%s" % [player.velocity.y, jumps_used, str(player.is_on_floor())])

	# rise a little, then double jump
	for i in range(3):
		await get_tree().physics_frame
	var vy_before: float = player.velocity.y
	await _press_jump_for_frames(3)
	print("[test] double-jump vy %.2f -> %.2f  jumps_used=%d (max %d)" % [vy_before, player.velocity.y, jumps_used, MAX_JUMPS])

	# a third press in mid-air must NOT add another jump
	for i in range(2):
		await get_tree().physics_frame
	var vy_before3: float = player.velocity.y
	await _press_jump_for_frames(3)
	print("[test] triple-jump rejected? vy %.2f -> %.2f  jumps_used=%d" % [vy_before3, player.velocity.y, jumps_used])

	# mouse look: right-button down first, then drag
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	Input.parse_input_event(rmb)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[test] right_mouse_held=%s" % str(right_mouse_held))

	var y0: float = camera_yaw
	var p0: float = camera_pitch
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(80, 40)
	Input.parse_input_event(mm)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[test] mouse-drag -> yaw_delta=%.4f pitch_delta=%.4f" % [camera_yaw - y0, camera_pitch - p0])

	var rmb2 := InputEventMouseButton.new()
	rmb2.button_index = MOUSE_BUTTON_RIGHT
	rmb2.pressed = false
	Input.parse_input_event(rmb2)
	await get_tree().process_frame
	print("[test] released -> right_mouse_held=%s" % str(right_mouse_held))

	# ---- dash test ----
	player.position = Vector3(0, 0.8, 0)
	player.velocity = Vector3.ZERO
	for i in range(3):
		await get_tree().physics_frame
	Input.action_press("dash")
	await get_tree().physics_frame
	Input.action_release("dash")
	await get_tree().physics_frame
	print("[test] dash -> speed=%.1f (expect > 10)" % Vector2(player.velocity.x, player.velocity.z).length())

	# ---- cannon test (if the level has any) ----
	if cannons.size() > 0:
		var c0: Node3D = cannons[0]
		var h0: Node3D = c0.get_node_or_null("Head")
		if h0:
			for i in range(15):
				await get_tree().physics_frame
			var aim: Vector3 = -h0.global_transform.basis.z
			var want: Vector3 = (player.position + Vector3(0, 0.4, 0) - h0.global_position).normalized()
			print("[test] cannon barrel aim dot=%.2f (expect ~1.0)" % aim.dot(want))
		var peak_balls := 0
		for i in range(240):
			await get_tree().physics_frame
			peak_balls = max(peak_balls, projectiles.size())
		print("[test] cannons=%d -> peak balls in flight=%d (expect > 0)" % [cannons.size(), peak_balls])

	# ---- climb grip test: grip along the body, released near the top ----
	var cw: Node = null
	for c in get_children():
		if c is StaticBody3D and c.has_meta("climbable"):
			cw = c
			break
	if cw:
		var half: float = cw.get_meta("half_height", 2.0)
		# call the grip check directly at two heights
		player.position = cw.position + Vector3(0.9, half - 0.6, 0)   # mid-wall
		update_climb_target()
		var grip_low: bool = current_wall != null
		player.position = cw.position + Vector3(0.9, half + 0.1, 0)   # above the top edge
		update_climb_target()
		var grip_high: bool = current_wall != null
		print("[test] climb grip mid-wall=%s above-top=%s (expect true/false)" % [grip_low, grip_high])

	# ---- moving platform test (if the level has one) ----
	if moving_platforms.size() > 0:
		var mp0: Node3D = moving_platforms[0]
		var mp_origin: Vector3 = mp0.get_meta("mp_origin", mp0.position)
		var mp_dist: float = mp0.get_meta("mp_dist", 0.0)
		var peak_off: float = 0.0
		for i in range(150):
			await get_tree().physics_frame
			peak_off = max(peak_off, (mp0.position - mp_origin).length())
		print("[test] moving platform dist=%.1f -> peak offset %.2f (expect ~%.1f)" % [mp_dist, peak_off, mp_dist * 0.5])

	# ---- bounce pad test (if the level has one) ----
	var bp: Node = null
	for c in get_children():
		if c is StaticBody3D and c.has_meta("bounce_pad"):
			bp = c
			break
	if bp:
		var pn: Vector3 = bp.get_meta("normal", Vector3.UP)
		player.position = bp.position - pn * 3.0
		player.velocity = pn * 8.0
		var peak: float = 0.0
		for i in range(30):
			await get_tree().physics_frame
			peak = max(peak, player.velocity.dot(pn))
		print("[test] bounce pad -> peak speed along normal = %.2f (expect ~18)" % peak)

	# ---- ice floor test (if the level has one) ----
	var ice: Node = null
	for c in get_children():
		if c is StaticBody3D and c.has_meta("ice"):
			ice = c
			break
	if ice:
		player.position = ice.position + Vector3(0, 2.5, 0)
		player.velocity = Vector3.ZERO
		for i in range(30):
			await get_tree().physics_frame
		print("[test] ice floor -> on_ice=%s (expect true)" % str(on_ice))

	# ---- grapple: fire a tether, then attach ----
	player.position = Vector3(0, 6, 0)
	player.velocity = Vector3.ZERO
	fire_from = player.position + Vector3(0, 0.5, 0)
	fire_to = player.position + Vector3(0, 5, 1.5)
	firing = true
	grappling = false
	if tether_proj:
		tether_proj.visible = true
		tether_proj.global_position = fire_from
	var attached := false
	for i in range(40):
		await get_tree().physics_frame
		if grappling:
			attached = true
			break
	print("[test] grapple fire->attach=%s (expect true)" % str(attached))
	release_grapple()

	# ---- grapple swing test ----
	player.position = Vector3(0, 8, 0)
	player.velocity = Vector3(6, 0, 0)     # give it a push so it swings
	grapple_point = player.position + Vector3(0, 8, 0)
	grapple_length = 8.0
	grappling = true
	var max_dev := 0.0
	for i in range(40):
		await get_tree().physics_frame
		max_dev = max(max_dev, abs(player.position.distance_to(grapple_point) - grapple_length))
	print("[test] grapple swing -> max rope deviation %.2f m (expect small)" % max_dev)
	release_grapple()

	get_tree().quit()

func update_game(delta: float):
	if not player:
		return

	level_time += delta

	# ---- input (camera-relative movement)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis(Vector3.UP, camera_yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	if dir.length() > 0.0:
		dir = dir.normalized()

	# lava only begins rising once the player starts moving (grace period)
	if not lava_started and (dir.length() > 0.0 or Input.is_action_just_pressed("jump")):
		lava_started = true
		print("The lava begins to rise!")

	# ---- ground / jump bookkeeping
	var on_floor := player.is_on_floor()
	if on_floor:
		jumps_used = 0
	elif was_on_floor and jumps_used == 0:
		jumps_used = 1  # walked off a ledge: one air jump remains

	# ---- gravity
	if not on_floor:
		player.velocity.y -= GRAVITY * delta

	# ---- climbing
	update_climb_target()
	climbing = (not on_floor) and current_wall != null

	if climbing:
		var climb_axis := Input.get_axis("move_back", "move_forward")  # forward = up
		if (current_wall_top - player.position.y) < 1.2 and climb_axis > 0.0:
			# near the top edge and pushing up -> vault over the lip onto the ledge
			player.velocity = Vector3(dir.x * SPEED * 0.8, 6.5, dir.z * SPEED * 0.8)
		else:
			player.velocity = Vector3(dir.x * 4.0, climb_axis * CLIMB_SPEED, dir.z * 4.0)
		stamina -= CLIMB_DRAIN * delta
		if stamina <= 0.0:
			stamina = 0.0
			climbing = false
			player.velocity.y = -4.0  # slide down when exhausted
	else:
		# ---- momentum rolling: accelerate toward input, otherwise coast to a stop
		var accel: float = GROUND_ACCEL if on_floor else AIR_ACCEL
		var friction: float = GROUND_FRICTION if on_floor else AIR_FRICTION
		if on_floor and on_ice:
			accel = ICE_ACCEL
			friction = ICE_FRICTION
		var hv := Vector2(player.velocity.x, player.velocity.z)
		if dir.length() > 0.0:
			hv = hv.move_toward(Vector2(dir.x, dir.z) * SPEED, accel * delta)
		else:
			hv = hv.move_toward(Vector2.ZERO, friction * delta)
		hv = hv.limit_length(SPEED_MAX)
		player.velocity.x = hv.x
		player.velocity.z = hv.y
		if stamina < stamina_max:
			stamina = min(stamina + CLIMB_REGEN * delta, stamina_max)

	# ---- jump & double jump (also detaches the grapple with a launch)
	if Input.is_action_just_pressed("jump"):
		if grappling or firing:
			release_grapple()
			player.velocity.y = max(player.velocity.y, JUMP_VELOCITY * 0.9)
		elif on_floor:
			player.velocity.y = JUMP_VELOCITY
			jumps_used = 1
		elif jumps_used < MAX_JUMPS:
			player.velocity.y = max(player.velocity.y, DOUBLE_JUMP_VELOCITY)
			jumps_used += 1

	# ---- camera-relative dash (Shift): thrust towards where the camera is facing
	dash_cooldown = max(0.0, dash_cooldown - delta)
	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0:
		var fwd := Vector3(
			-sin(camera_yaw) * cos(camera_pitch),
			-sin(camera_pitch),
			-cos(camera_yaw) * cos(camera_pitch))
		fwd.y = max(fwd.y, 0.0)          # never dash straight into the floor
		if fwd.length() < 0.05:
			fwd = Vector3(0, 0, -1)
		player.velocity = fwd.normalized() * DASH_SPEED
		dash_cooldown = DASH_COOLDOWN

	was_on_floor = on_floor

	# ---- move
	player.move_and_slide()

	# ---- grappling hook (swing)
	update_grapple(delta)

	# ---- surface interactions: ice floors and bounce walls
	on_ice = false
	for i in range(player.get_slide_collision_count()):
		var col := player.get_slide_collision(i)
		var obj := col.get_collider()
		var nrm := col.get_normal()
		if obj == null:
			continue
		if obj.has_meta("ice") and nrm.y > 0.5:
			on_ice = true
		if obj.has_meta("bounce_pad"):
			var pn: Vector3 = obj.get_meta("normal", Vector3.UP)
			player.velocity = pn.normalized() * BOUNCE_PAD_SPEED

	# ---- cannons aim their barrel at the player and fire along it
	for c in cannons:
		var head: Node3D = c.get_node_or_null("Head")
		if head and player:
			var target: Vector3 = player.position + Vector3(0, 0.4, 0)
			var to_t: Vector3 = target - head.global_position
			# look_at fails when the target is straight up/down; guard against it
			if to_t.length() > 0.5 and Vector2(to_t.x, to_t.z).length() > 0.15:
				head.look_at(target, Vector3.UP)
		var t: float = c.get_meta("timer", 0.0) + delta
		if t >= c.get_meta("interval", 3.0):
			t = 0.0
			fire_ball(c, head)
		c.set_meta("timer", t)
	for b in projectiles.duplicate():
		if not is_instance_valid(b):
			continue
		var next_pos: Vector3 = b.position + b.get_meta("vel") * delta
		# balls are stopped by solid geometry (platforms, walls, ground, lava)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(b.position, next_pos)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit and hit.get("collider") is StaticBody3D:
			projectiles.erase(b)
			b.queue_free()
			continue
		b.position = next_pos
		var life: float = b.get_meta("life", 0.0) + delta
		b.set_meta("life", life)
		if b.position.distance_to(player.position) < 1.2:
			var pdir: Vector3 = b.get_meta("vel", Vector3.FORWARD).normalized()
			player.velocity = pdir * 13.0 + Vector3.UP * 6.0
			projectiles.erase(b)
			b.queue_free()
			continue
		if life > 6.0 or b.position.y < fall_limit:
			projectiles.erase(b)
			b.queue_free()

	# ---- roll the sphere a little for feel
	if player_mesh:
		var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
		if flat.length() > 0.2:
			var axis := Vector3.UP.cross(flat.normalized())
			player_mesh.rotate(axis, flat.length() * delta / 0.5)

	# ---- orbit camera (follows player, rotated by right-mouse drag)
	if camera:
		var pivot := player.position + Vector3(0.0, camera_height, 0.0)
		var offset := Vector3(
			sin(camera_yaw) * cos(camera_pitch),
			sin(camera_pitch),
			cos(camera_yaw) * cos(camera_pitch)
		) * camera_distance
		camera.position = camera.position.lerp(pivot + offset, clamp(delta * 10.0, 0.0, 1.0))
		camera.look_at(player.position + Vector3(0.0, 1.2, 0.0))

	# ---- rising lava
	if lava and lava_started:
		lava.position.y += lava.get_meta("rise_speed", 0.4) * delta

	# ---- moving platforms (ride them across gaps)
	# each platform travels `mp_dist` metres total, centred on its origin
	for mp in moving_platforms:
		var mt: float = mp.get_meta("mp_timer", 0.0) + delta * mp.get_meta("mp_speed", 1.0)
		mp.set_meta("mp_timer", mt)
		var mo: Vector3 = mp.get_meta("mp_origin", mp.position)
		var mdist: float = mp.get_meta("mp_dist", 4.0)
		var moff: float = sin(mt) * (mdist * 0.5)
		match mp.get_meta("mp_axis", "x"):
			"z":
				mp.position = Vector3(mo.x, mo.y, mo.z + moff)
			"y":
				mp.position = Vector3(mo.x, mo.y + moff, mo.z)
			_:
				mp.position = Vector3(mo.x + moff, mo.y, mo.z)

	# ---- death checks
	if player.position.y < fall_limit:
		kill_player("You fell out of the chamber!")
		return
	if lava and player.position.y < lava.position.y + 0.9:
		kill_player("The lava caught you!")
		return

	# ---- buttons
	for b in buttons:
		if not b.get_meta("activated", false):
			if player.position.distance_to(b.position) < 1.6:
				b.set_meta("activated", true)
				b.set_meta("_color", Color(0.2, 1.0, 0.3))
				_recolor(b, Color(0.2, 1.0, 0.3))
				buttons_pressed += 1
				print("Button ", buttons_pressed, "/", buttons_needed)
				if buttons_pressed >= buttons_needed:
					exit_open = true
					if exit_node:
						_recolor(exit_node, Color(0.2, 1.0, 0.3))
					print("Exit unlocked!")

	# ---- exit
	if exit_open and exit_node:
		if player.position.distance_to(exit_node.position) < 2.0:
			complete_level()

func update_climb_target():
	current_wall = null
	for child in get_children():
		if child is StaticBody3D and child.get_meta("climbable", false):
			var dx: float = abs(player.position.x - child.position.x)
			var dz: float = abs(player.position.z - child.position.z)
			var half_h: float = child.get_meta("half_height", 2.0)
			var top: float = child.position.y + half_h
			var bottom: float = child.position.y - half_h
			# grip along the wall body, but release near the top (so you can climb over)
			# and near the bottom; the "short edges" have no grip
			if dx < 1.1 and dz < 1.1 and player.position.y < top - 0.25 and player.position.y > bottom - 0.8:
				current_wall = child
				current_wall_top = top
				return

func update_hud():
	if not hud:
		return
	var dying := current_state == GameState.GAME_OVER
	hud.visible = not dying
	if crosshair:
		crosshair.visible = not dying
		crosshair.add_theme_color_override("font_color",
			Color(1, 0.9, 0.2, 0.95) if (grappling or firing) else Color(1, 1, 1, 0.85))
	var status := ""
	match current_state:
		GameState.GAME_OVER: status = "  <DEAD>"
		GameState.LEVEL_COMPLETE: status = "  <COMPLETE>"
	var climb_txt := "CLIMBING" if climbing else "        "
	var jumps_left: int = max(0, MAX_JUMPS - jumps_used)
	var dash_txt := "DASH" if dash_cooldown > 0.0 else "    "
	hud.text = "Chamber %d/%d  %s    Time %.1fs    Buttons %d/%d    Stamina %3d%%    Jumps %d    %s  %s%s" % [
		current_level + 1, total_levels, level_name, level_time,
		buttons_pressed, buttons_needed, int(stamina), jumps_left, climb_txt, dash_txt, status
	]
	if show_help:
		hud.text += "\nWASD move   Space jump/double-jump   Shift dash   Right-drag look   Scroll zoom   K hide help   Y debug"
	if debug_label:
		if debug_open:
			debug_label.text = ("--- DEBUG MENU (Y to close) ---\n"
				+ "P : skip to next chamber\n"
				+ "Current chamber: %d/%d\n" % [current_level + 1, total_levels]
				+ "Player: %s   FPS: %d" % [str(player.position.snapped(Vector3(0.1, 0.1, 0.1))) if player else "-", Engine.get_frames_per_second()])
			debug_label.visible = true
		else:
			debug_label.visible = false
	if center_msg:
		if message != "" and not dying:
			center_msg.text = message
			center_msg.visible = true
		else:
			center_msg.visible = false

# ------------------------------------------------------------------ flow

func kill_player(reason: String):
	if dead:
		return
	dead = true
	release_grapple()
	print("Death: ", reason)
	message = ""                       # the death screen replaces the text message
	death_fade = 0.0
	if death_label:
		death_label.visible = true
		death_label.modulate = Color(1, 1, 1, 0)
	if death_sfx:
		death_sfx.play()
	current_state = GameState.GAME_OVER
	transition_timer = 2.8

func hide_death_screen():
	death_fade = 0.0
	if death_label:
		death_label.visible = false
		death_label.modulate = Color(1, 1, 1, 0)
	if death_overlay:
		death_overlay.color = Color(0, 0, 0, 0)

func respawn_player():
	dead = false
	message = ""
	if player:
		player.position = spawn_point
		player.velocity = Vector3.ZERO
	if lava:
		lava.position.y = lava.get_meta("start_y", -6.0)
	stamina = stamina_max
	buttons_pressed = 0
	exit_open = false
	level_time = 0.0
	lava_started = false
	jumps_used = 0
	# reset buttons + exit colour
	for b in buttons:
		b.set_meta("activated", false)
		_recolor(b, Color(1.0, 0.35, 0.2))
	if exit_node:
		_recolor(exit_node, Color(0.9, 0.85, 0.3))
	current_state = GameState.PLAYING

func complete_level():
	print("Level ", current_level + 1, " complete in ", snapped(level_time, 0.1), "s!")
	message = "Chamber %d cleared!" % (current_level + 1)
	current_state = GameState.LEVEL_COMPLETE
	transition_timer = 1.6

func advance_level():
	message = ""
	current_level += 1
	if current_level >= total_levels:
		print("=== YOU ESCAPED ALL CHAMBERS ===")
		current_level = 0
	load_level(current_level)

# ------------------------------------------------------------------ builders

var spawn_point: Vector3 = Vector3.ZERO

func _mat(color: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.6
	return m

func _recolor(node: Node3D, color: Color):
	for c in node.get_children():
		if c is MeshInstance3D:
			c.material_override = _mat(color)

func _add_mesh(parent: Node3D, mesh: Mesh, color: Color, glow: bool = false):
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, glow)
	parent.add_child(mi)

func add_platform(name: String, pos: Vector3, size: Vector3, kind: String = "normal"):
	var b := StaticBody3D.new()
	b.name = name
	b.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	var col := Color(0.35, 0.4, 0.5)
	if kind == "ice":
		col = Color(0.62, 0.86, 1.0)
		b.set_meta("ice", true)
	_add_mesh(b, bm, col)
	add_child(b)

func add_bounce_pad(name: String, pos: Vector3, normal: Vector3, size: Vector3):
	var n := normal.normalized()
	var b := StaticBody3D.new()
	b.name = name
	b.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	_add_mesh(b, bm, Color(0.72, 0.18, 1.0), true)  # vivid violet - distinct from ice/buttons/exit
	b.set_meta("bounce_pad", true)
	b.set_meta("normal", n)
	add_child(b)

	# floaty wind effect rising off the pad's face
	var p := CPUParticles3D.new()
	p.name = "Wind"
	p.emitting = true
	p.amount = 28
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var half := size * 0.42
	p.emission_box_extents = Vector3(max(half.x, 0.1), max(half.y, 0.1), max(half.z, 0.1))
	p.direction = n
	p.spread = 16.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.2
	p.damping_min = 0.4
	p.damping_max = 1.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.color = Color(0.85, 0.55, 1.0, 0.8)
	var pm := SphereMesh.new()
	pm.radius = 0.09
	pm.height = 0.18
	p.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.35, 1.0)
	mat.emission_energy_multiplier = 1.6
	p.material_override = mat
	p.position = n * (size.dot(n.abs()) * 0.5 + 0.25)
	b.add_child(p)

func add_cannon(name: String, pos: Vector3, interval: float, speed: float):
	var n := Node3D.new()
	n.name = name
	n.position = pos
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.45
	bm.bottom_radius = 0.62
	bm.height = 0.8
	base.mesh = bm
	base.material_override = _mat(Color(0.25, 0.27, 0.32))
	n.add_child(base)
	# rotating head - the barrel pivots to track the player
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.3, 0)
	n.add_child(head)
	var barrel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.22
	cm.height = 1.3
	barrel.mesh = cm
	barrel.rotation_degrees = Vector3(-90, 0, 0)   # barrel axis points along -Z (forward)
	barrel.position = Vector3(0, 0, -0.55)
	barrel.material_override = _mat(Color(0.95, 0.35, 0.15), true)
	head.add_child(barrel)
	n.set_meta("is_cannon", true)
	n.set_meta("interval", interval)
	n.set_meta("speed", speed)
	n.set_meta("timer", 0.0)
	add_child(n)
	cannons.append(n)

func fire_ball(c: Node3D, head: Node3D = null):
	var from: Vector3 = c.global_position + Vector3(0, 0.5, 0)
	var dir: Vector3
	if head:
		dir = -head.global_transform.basis.z          # fire along the barrel's facing
	else:
		dir = (player.position + Vector3(0, 0.4, 0)) - from
	dir = dir.normalized()
	var b := Area3D.new()
	b.name = "Ball"
	b.position = from + dir * 0.7
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.35
	cs.shape = sp
	b.add_child(cs)
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	_add_mesh(b, sm, Color(1.0, 0.55, 0.1), true)
	b.set_meta("vel", dir * c.get_meta("speed", 12.0))
	b.set_meta("life", 0.0)
	add_child(b)
	projectiles.append(b)

func add_pillar(name: String, pos: Vector3, size: Vector3):
	# tall grapple anchor (solid, not climbable)
	var b := StaticBody3D.new()
	b.name = name
	b.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	_add_mesh(b, bm, Color(0.32, 0.46, 0.58))
	add_child(b)

func add_wall(name: String, pos: Vector3, size: Vector3):
	var b := StaticBody3D.new()
	b.name = name
	b.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	_add_mesh(b, bm, Color(0.6, 0.5, 0.25))
	b.set_meta("climbable", true)
	b.set_meta("half_height", size.y * 0.5)
	add_child(b)

func add_moving_platform(name: String, pos: Vector3, size: Vector3, axis: String, dist: float, speed: float):
	var b := AnimatableBody3D.new()
	b.name = name
	b.position = pos
	b.sync_to_physics = true
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	_add_mesh(b, bm, Color(0.95, 0.72, 0.2))  # amber
	b.set_meta("mp_axis", axis)
	b.set_meta("mp_dist", dist)     # total travel distance in metres
	b.set_meta("mp_speed", speed)
	b.set_meta("mp_origin", pos)
	b.set_meta("mp_timer", 0.0)
	add_child(b)
	moving_platforms.append(b)

func add_button(name: String, pos: Vector3):
	var a := Area3D.new()
	a.name = name
	a.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.25, 0.8)
	cs.shape = box
	a.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.25, 0.8)
	_add_mesh(a, bm, Color(1.0, 0.35, 0.2), true)
	a.set_meta("is_button", true)
	a.set_meta("activated", false)
	add_child(a)
	buttons.append(a)

func add_exit(name: String, pos: Vector3):
	var a := Area3D.new()
	a.name = name
	a.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 3.5, 0.4)
	cs.shape = box
	a.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 3.5, 0.4)
	_add_mesh(a, bm, Color(0.9, 0.85, 0.3), true)
	a.set_meta("is_exit", true)
	add_child(a)
	exit_node = a

func add_player(pos: Vector3):
	var b := CharacterBody3D.new()
	b.name = "Player"
	b.position = pos
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.5
	cs.shape = sp
	b.add_child(cs)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = _mat(Color(0.25, 0.7, 1.0), true)
	b.add_child(mi)
	b.floor_max_angle = deg_to_rad(50)
	add_child(b)
	player = b
	player_mesh = mi

func add_lava(start_y: float, speed: float):
	var a := StaticBody3D.new()
	a.name = "Lava"
	a.position = Vector3(0, start_y, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 0.4, 60)
	cs.shape = box
	a.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = Vector3(60, 0.4, 60)
	_add_mesh(a, bm, Color(1.0, 0.25, 0.02), true)
	a.set_meta("is_lava", true)
	a.set_meta("start_y", start_y)
	a.set_meta("rise_speed", speed)
	add_child(a)
	lava = a

func add_camera(pos: Vector3, target: Vector3):
	var c := Camera3D.new()
	c.name = "Camera3D"
	c.position = pos
	c.fov = 70.0
	c.near = 0.1
	c.far = 300.0
	add_child(c)
	c.look_at(target)
	camera = c

func clear_level():
	player = null
	player_mesh = null
	lava = null
	exit_node = null
	camera = null
	moving_platforms = []
	buttons = []
	cannons = []
	projectiles = []
	on_ice = false
	dead = false
	climbing = false
	stamina = stamina_max
	buttons_pressed = 0
	exit_open = false
	level_time = 0.0
	lava_started = false
	jumps_used = 0
	was_on_floor = false
	camera_yaw = 0.0
	camera_pitch = 0.30
	right_mouse_held = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	release_grapple()
	message = ""
	hide_death_screen()
	for child in get_children():
		if child is CanvasLayer or child is WorldEnvironment or child is DirectionalLight3D:
			continue
		if child == rope_mesh or child == tether_proj:
			continue
		remove_child(child)
		child.queue_free()

func load_level(num: int):
	print("=== Loading chamber %d ===" % (num + 1))
	clear_level()
	match num:
		0: build_level_1()
		1: build_level_2()
		2: build_level_3()
		3: build_level_4()
		4: build_level_5()
		5: build_level_6()
		6: build_level_7()
		7: build_level_8()
		8: build_level_9()
		9: build_level_10()
		_: build_level_1()
	current_state = GameState.PLAYING

# ------------------------------------------------------------------ levels


func build_level_1():
	buttons_needed = 3
	level_name = "Switchback"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -15.0
	camera_base_distance = 16.0
	camera_distance = camera_base_distance
	camera_pitch = 0.44

	# --- tight switchback: twin columns, dead ends, climb up to the high perch ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(12, 0.4, 12))
	add_platform("A", Vector3(-3, 2.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("B", Vector3(3, 2.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("C", Vector3(-3, 4.4, 3), Vector3(3.0, 0.4, 3.0))
	add_platform("D", Vector3(3, 4.4, -3), Vector3(3.0, 0.4, 3.0))
	add_platform("E", Vector3(-3, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("F", Vector3(3, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G", Vector3(-3, 8.8, 3), Vector3(3.0, 0.4, 3.0))
	add_platform("H", Vector3(3, 8.8, -3), Vector3(3.0, 0.4, 3.0))
	add_platform("Top", Vector3(0, 11.0, 0), Vector3(4.5, 0.4, 4.5))
	add_platform("LB", Vector3(0, 4.4, -4), Vector3(3.0, 0.4, 3.0))
	add_platform("RB", Vector3(0, 6.6, 4), Vector3(3.0, 0.4, 3.0))
	add_platform("DE", Vector3(-6, 4.4, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("Perch", Vector3(-6, 8.8, 0), Vector3(2.8, 0.4, 2.8))

	# --- climbable walls ---
	add_wall("Wall1", Vector3(-6, 6.6, 1.8), Vector3(2.6, 4.4, 0.4))

	add_moving_platform("Move1", Vector3(0.0, 5.4, 0.0), Vector3(3.0, 0.4, 3.0), "z", 5.0, 1.5)

	# --- buttons + exit ---
	add_button("Button_LB", Vector3(0, 4.7, -4))
	add_button("Button_RB", Vector3(0, 6.9, 4))
	add_button("Button_Perch", Vector3(-6, 9.1, 0))
	add_exit("Exit", Vector3(0, 12.4, 0))

	add_player(spawn_point)
	add_lava(-5.0, 0.42)
	add_camera(Vector3(0, 8, 12), Vector3(0, 6, 0))

func build_level_2():
	buttons_needed = 3
	level_name = "Twin Columns"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -16.0
	camera_base_distance = 22.0
	camera_distance = camera_base_distance
	camera_pitch = 0.45

	# --- touched-up twin columns: zig-zag towers, bridges, alcove, climb nook ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(14, 0.4, 14))
	add_platform("La", Vector3(-4, 2.2, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Lb", Vector3(-4, 4.4, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Lc", Vector3(-4, 6.6, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Ld", Vector3(-4, 8.8, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Le", Vector3(-4, 11.0, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Lf", Vector3(-4, 13.2, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Lg", Vector3(-4, 15.4, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Ra", Vector3(4, 2.2, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Rb", Vector3(4, 4.4, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Rc", Vector3(4, 6.6, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Rd", Vector3(4, 8.8, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Re", Vector3(4, 11.0, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Rf", Vector3(4, 13.2, 2), Vector3(3.0, 0.4, 3.0))
	add_platform("Rg", Vector3(4, 15.4, -2), Vector3(3.0, 0.4, 3.0))
	add_platform("Br1", Vector3(0, 8.8, 0), Vector3(4.0, 0.4, 4.0))
	add_platform("Br2", Vector3(0, 13.2, 0), Vector3(4.0, 0.4, 4.0))
	add_platform("Alcove", Vector3(-8, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("Nook", Vector3(-8, 11.0, 0), Vector3(2.8, 0.4, 2.8))
	add_platform("Top", Vector3(0, 18.4, 0), Vector3(4.5, 0.4, 4.5))

	# --- climbable walls ---
	add_wall("Wall1", Vector3(-8, 8.8, 2.2), Vector3(2.6, 4.6, 0.4))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0.0, 5.5, 0.0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 1.8)
	add_moving_platform("Move2", Vector3(0.0, 15.6, 0.0), Vector3(3.0, 0.4, 3.0), "y", 2.8, 2.0)

	# --- buttons + exit ---
	add_button("Button_Lc", Vector3(-4, 6.9, 2))
	add_button("Button_Rd", Vector3(4, 9.1, 2))
	add_button("Button_Nook", Vector3(-8, 11.3, 0))
	add_exit("Exit", Vector3(0, 19.8, 0))

	add_player(spawn_point)
	add_lava(-6.0, 0.63)
	add_camera(Vector3(0, 12, 18), Vector3(0, 10, 0))

func build_level_3():
	buttons_needed = 4
	level_name = "Crossroads"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -18.0
	camera_base_distance = 28.0
	camera_distance = camera_base_distance
	camera_pitch = 0.45

	# --- expansive multi-lane maze: three interwoven lanes, side routes, two climb nooks ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(20, 0.4, 20))
	add_platform("A0", Vector3(-6, 2.2, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("B0", Vector3(0, 2.2, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("C0", Vector3(6, 2.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("A1", Vector3(-6, 4.4, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("B1", Vector3(0, 4.4, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("C1", Vector3(6, 4.4, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("A2", Vector3(-6, 6.6, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("B2", Vector3(0, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("C2", Vector3(6, 6.6, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("A3", Vector3(-6, 8.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("B3", Vector3(0, 8.8, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("C3", Vector3(6, 8.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("A4", Vector3(-6, 11.0, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("B4", Vector3(0, 11.0, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("C4", Vector3(6, 11.0, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("A5", Vector3(-6, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("B5", Vector3(0, 13.2, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("C5", Vector3(6, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("A6", Vector3(-6, 15.4, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("B6", Vector3(0, 15.4, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("C6", Vector3(6, 15.4, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("A7", Vector3(-6, 17.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("B7", Vector3(0, 17.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("C7", Vector3(6, 17.6, 4), Vector3(3.2, 0.4, 3.2))
	add_platform("A8", Vector3(-6, 19.8, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("B8", Vector3(0, 19.8, -4), Vector3(3.2, 0.4, 3.2))
	add_platform("C8", Vector3(6, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("Top", Vector3(0, 22.0, 0), Vector3(5.0, 0.4, 5.0))
	add_platform("SideA", Vector3(-11, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SideB", Vector3(11, 11.0, 4), Vector3(3.0, 0.4, 3.0))
	add_platform("SideC", Vector3(-11, 15.4, -4), Vector3(3.0, 0.4, 3.0))
	add_platform("SideD", Vector3(11, 19.8, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("Dead1", Vector3(0, 8.8, 10), Vector3(2.8, 0.4, 2.8))
	add_platform("Dead2", Vector3(0, 15.4, -10), Vector3(2.8, 0.4, 2.8))
	add_platform("Nook3a", Vector3(-11, 12.8, -5.0), Vector3(2.6, 0.4, 2.6))
	add_platform("Nook3b", Vector3(11, 17.2, 9.0), Vector3(2.6, 0.4, 2.6))

	# --- climbable walls ---
	add_wall("Wall1", Vector3(-11, 9.1, -2.0), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall2", Vector3(11, 13.5, 6.0), Vector3(2.6, 4.6, 0.4))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0.0, 5.5, 0.0), Vector3(3.0, 0.4, 3.0), "x", 8.0, 2.0)
	add_moving_platform("Move2", Vector3(0.0, 14.5, 0.0), Vector3(3.0, 0.4, 3.0), "y", 3.0, 2.2)
	add_moving_platform("Move3", Vector3(0.0, 19.4, 0.0), Vector3(3.0, 0.4, 3.0), "x", 4.0, 2.4)

	# --- buttons + exit ---
	add_button("Button_SideA", Vector3(-11, 6.9, 0))
	add_button("Button_SideB", Vector3(11, 11.3, 4))
	add_button("Button_Nook3a", Vector3(-11, 13.1, -5.0))
	add_button("Button_Nook3b", Vector3(11, 17.5, 9.0))
	add_exit("Exit", Vector3(0, 23.4, 0))

	add_player(spawn_point)
	add_lava(-8.0, 0.75)
	add_camera(Vector3(0, 14, 22), Vector3(0, 12, 0))



func build_level_6():
	buttons_needed = 4
	level_name = "The Ladder"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -18.0
	camera_base_distance = 24.0
	camera_distance = camera_base_distance
	camera_pitch = 0.45

	# --- LEVEL 6: switchback ladder - two columns, ice, cannons, climb nooks ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(14, 0.4, 14))
	add_platform("A0", Vector3(-3, 2.2, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("B0", Vector3(3, 2.2, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("A1", Vector3(-3, 4.4, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("B1", Vector3(3, 4.4, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("A2", Vector3(-3, 6.6, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("B2", Vector3(3, 6.6, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("A3", Vector3(-3, 8.8, -3), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("B3", Vector3(3, 8.8, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("A4", Vector3(-3, 11.0, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("B4", Vector3(3, 11.0, -3), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("A5", Vector3(-3, 13.2, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("B5", Vector3(3, 13.2, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("A6", Vector3(-3, 15.4, 3), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("B6", Vector3(3, 15.4, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("A7", Vector3(-3, 17.6, -3), Vector3(3.2, 0.4, 3.2))
	add_platform("B7", Vector3(3, 17.6, 3), Vector3(3.2, 0.4, 3.2))
	add_platform("Top", Vector3(0, 19.8, 0), Vector3(5.0, 0.4, 5.0))
	add_platform("SL2", Vector3(-8, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SR2", Vector3(8, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SL5", Vector3(-8, 13.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SR5", Vector3(8, 13.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("A2_nook", Vector3(-9.4, 12.9, 3), Vector3(2.8, 0.4, 2.8))
	add_platform("B5_nook", Vector3(9.4, 19.5, 3), Vector3(2.8, 0.4, 2.8))

	# --- climbable walls (planted beside their platform) ---
	add_wall("Wall1", Vector3(-6.3, 9.1, 3), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall2", Vector3(6.3, 15.7, 3), Vector3(2.6, 4.6, 0.4))

	# --- bounce pads (2x launch) ---
	add_bounce_pad("Pad1", Vector3(4.0, 3.2, 0.0), Vector3(0, 1, 0), Vector3(2.6, 0.4, 2.6))
	add_bounce_pad("Pad2", Vector3(0.0, 6.6, 4.0), Vector3(0, 0, 1), Vector3(2.6, 2.6, 0.4))
	add_bounce_pad("Pad3", Vector3(-4.0, 10.0, 0.0), Vector3(0, 1, 0), Vector3(2.6, 0.4, 2.6))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-3, 5.1, -3), 3.6, 11.0)
	add_cannon("Cannon2", Vector3(3, 16.1, -3), 3.4, 11.0)

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0.0, 7.6, 0.0), Vector3(3.0, 0.4, 3.0), "x", 5.0, 1.8)
	add_moving_platform("Move2", Vector3(-1.5, 8.8, 3.0), Vector3(2.4, 0.4, 2.4), "y", 2.6, 2.0)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-8, 6.9, 0))
	add_button("Button_SR5", Vector3(8, 13.5, 0))
	add_button("Button_A2_nook", Vector3(-9.4, 13.2, 3))
	add_button("Button_B5_nook", Vector3(9.4, 19.8, 3))
	add_exit("Exit", Vector3(0, 21.2, 0))

	add_player(spawn_point)
	add_lava(-8.0, 0.85)
	add_camera(Vector3(0, 13, 20), Vector3(0, 11, 0))

func build_level_5():
	buttons_needed = 5
	level_name = "Grid Maze"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -19.0
	camera_base_distance = 30.0
	camera_distance = camera_base_distance
	camera_pitch = 0.45

	# --- LEVEL 5: open grid weave - a checkerboard maze in 3D, the widest routes ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(20, 0.4, 20))
	add_platform("G0_0_0", Vector3(-6, 2.2, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_2_0", Vector3(-6, 2.2, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_1_0", Vector3(0, 2.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_0_0", Vector3(6, 2.2, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_2_0", Vector3(6, 2.2, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_1_1", Vector3(-6, 4.4, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_0_1", Vector3(0, 4.4, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_2_1", Vector3(0, 4.4, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_1_1", Vector3(6, 4.4, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_0_2", Vector3(-6, 6.6, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_2_2", Vector3(-6, 6.6, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_1_2", Vector3(0, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_0_2", Vector3(6, 6.6, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_2_2", Vector3(6, 6.6, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_1_3", Vector3(-6, 8.8, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_0_3", Vector3(0, 8.8, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_2_3", Vector3(0, 8.8, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_1_3", Vector3(6, 8.8, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_0_4", Vector3(-6, 11.0, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_2_4", Vector3(-6, 11.0, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_1_4", Vector3(0, 11.0, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_0_4", Vector3(6, 11.0, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_2_4", Vector3(6, 11.0, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_1_5", Vector3(-6, 13.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_0_5", Vector3(0, 13.2, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_2_5", Vector3(0, 13.2, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_1_5", Vector3(6, 13.2, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_0_6", Vector3(-6, 15.4, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_2_6", Vector3(-6, 15.4, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_1_6", Vector3(0, 15.4, 0), Vector3(3.0, 0.4, 3.0), "ice")
	add_platform("G2_0_6", Vector3(6, 15.4, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_2_6", Vector3(6, 15.4, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_1_7", Vector3(-6, 17.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_0_7", Vector3(0, 17.6, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_2_7", Vector3(0, 17.6, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_1_7", Vector3(6, 17.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_0_8", Vector3(-6, 19.8, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_2_8", Vector3(-6, 19.8, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("G1_1_8", Vector3(0, 19.8, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_0_8", Vector3(6, 19.8, -6), Vector3(3.0, 0.4, 3.0))
	add_platform("G2_2_8", Vector3(6, 19.8, 6), Vector3(3.0, 0.4, 3.0))
	add_platform("Top", Vector3(0, 22.0, 0), Vector3(5.0, 0.4, 5.0))
	add_platform("SL2", Vector3(-11, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SR2", Vector3(11, 6.6, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SD2", Vector3(0, 6.6, -11), Vector3(3.0, 0.4, 3.0))
	add_platform("SL6", Vector3(-11, 15.4, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SR6", Vector3(11, 15.4, 0), Vector3(3.0, 0.4, 3.0))
	add_platform("SD6", Vector3(0, 15.4, -11), Vector3(3.0, 0.4, 3.0))
	add_platform("G0_0_2_nook", Vector3(-12.3, 12.9, -6), Vector3(2.8, 0.4, 2.8))
	add_platform("G0_0_4_nook", Vector3(6.3, 17.3, -6), Vector3(2.8, 0.4, 2.8))
	add_platform("G0_0_6_nook", Vector3(-6, 21.7, -0.9), Vector3(2.8, 0.4, 2.8))

	# --- climbable walls (planted beside their platform) ---
	add_wall("Wall1", Vector3(-9.2, 9.1, -6), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall2", Vector3(3.2, 13.5, -6), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall3", Vector3(-6, 17.9, -4.0), Vector3(2.6, 4.6, 0.4))

	# --- bounce pads (2x launch) ---
	add_bounce_pad("Pad1", Vector3(3.0, 3.2, 3.0), Vector3(0, 1, 0), Vector3(2.8, 0.4, 2.8))
	add_bounce_pad("Pad2", Vector3(-3.0, 6.6, 0.0), Vector3(1, 0, 0), Vector3(0.4, 2.8, 2.8))
	add_bounce_pad("Pad3", Vector3(3.2, 9.0, 6.0), Vector3(0, 1, 0), Vector3(2.8, 0.4, 2.8))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-6, 2.9, -6), 3.3, 12.0)
	add_cannon("Cannon2", Vector3(-6, 7.3, -6), 3.1, 12.0)
	add_cannon("Cannon3", Vector3(-6, 16.1, -6), 2.9, 12.0)

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0.0, 7.6, 0.0), Vector3(3.0, 0.4, 3.0), "x", 7.0, 2.0)
	add_moving_platform("Move2", Vector3(1.5, 6.5, 4.5), Vector3(3.0, 0.4, 3.0), "y", 2.5, 2.2)
	add_moving_platform("Move3", Vector3(6.0, 18.6, 0.0), Vector3(3.0, 0.4, 3.0), "x", 7.0, 2.4)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-11, 6.9, 0))
	add_button("Button_SR6", Vector3(11, 15.7, 0))
	add_button("Button_G0_0_2_nook", Vector3(-12.3, 13.2, -6))
	add_button("Button_G0_0_4_nook", Vector3(6.3, 17.6, -6))
	add_button("Button_G0_0_6_nook", Vector3(-6, 22.0, -0.9))
	add_exit("Exit", Vector3(0, 23.4, 0))

	add_player(spawn_point)
	add_lava(-9.0, 0.95)
	add_camera(Vector3(0, 14, 22), Vector3(0, 12, 0))

func build_level_4():
	buttons_needed = 6
	level_name = "Spiral Tower"
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -20.0
	camera_base_distance = 32.0
	camera_distance = camera_base_distance
	camera_pitch = 0.45

	# --- LEVEL 4: spiral tower - tall rotational climb with cannons and bounce pads ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(18, 0.4, 18))
	add_platform("S0", Vector3(7.0, 2.2, 0.0), Vector3(3.2, 0.4, 3.2))
	add_platform("S1", Vector3(5.7, 4.4, 4.07), Vector3(3.2, 0.4, 3.2))
	add_platform("S2", Vector3(2.27, 6.6, 6.62), Vector3(3.2, 0.4, 3.2))
	add_platform("S3", Vector3(-2.0, 8.8, 6.71), Vector3(3.2, 0.4, 3.2))
	add_platform("S4", Vector3(-5.52, 11.0, 4.3), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("S5", Vector3(-6.99, 13.2, 0.29), Vector3(3.2, 0.4, 3.2))
	add_platform("S6", Vector3(-5.86, 15.4, -3.83), Vector3(3.2, 0.4, 3.2))
	add_platform("S7", Vector3(-2.55, 17.6, -6.52), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("S8", Vector3(1.72, 19.8, -6.79), Vector3(3.2, 0.4, 3.2))
	add_platform("S9", Vector3(5.34, 22.0, -4.53), Vector3(3.2, 0.4, 3.2))
	add_platform("S10", Vector3(6.98, 24.2, -0.58), Vector3(3.2, 0.4, 3.2))
	add_platform("S11", Vector3(6.02, 26.4, 3.58), Vector3(3.2, 0.4, 3.2), "ice")
	add_platform("S12", Vector3(2.82, 28.6, 6.41), Vector3(3.2, 0.4, 3.2))
	add_platform("Top", Vector3(0, 30.8, 0), Vector3(5.0, 0.4, 5.0))
	add_platform("BS2", Vector3(3.9, 6.6, 11.35), Vector3(3.0, 0.4, 3.0))
	add_platform("BS5", Vector3(-11.99, 13.2, 0.5), Vector3(3.0, 0.4, 3.0))
	add_platform("BS8", Vector3(2.94, 19.8, -11.63), Vector3(3.0, 0.4, 3.0))
	add_platform("BS11", Vector3(10.31, 26.4, 6.14), Vector3(3.0, 0.4, 3.0))
	add_platform("S2_nook", Vector3(7.47, 12.9, 6.62), Vector3(2.8, 0.4, 2.8))
	add_platform("S6_nook", Vector3(-5.86, 21.7, 1.37), Vector3(2.8, 0.4, 2.8))
	add_platform("S10_nook", Vector3(-4.22, 30.5, -0.58), Vector3(2.8, 0.4, 2.8))

	# --- climbable walls (planted beside their platform) ---
	add_wall("Wall1", Vector3(4.37, 9.1, 6.62), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall2", Vector3(-5.86, 17.9, -1.73), Vector3(2.6, 4.6, 0.4))
	add_wall("Wall3", Vector3(-1.12, 26.7, -0.58), Vector3(2.6, 4.6, 0.4))

	# --- bounce pads (2x launch) ---
	add_bounce_pad("Pad1", Vector3(-2.0, 10.4, 6.71), Vector3(0, 1, 0), Vector3(2.6, 0.4, 2.6))
	add_bounce_pad("Pad2", Vector3(-0.4600000000000004, 17.0, -3.83), Vector3(1, 0, 0), Vector3(0.4, 2.6, 2.6))
	add_bounce_pad("Pad3", Vector3(5.34, 23.6, -4.53), Vector3(0, 1, 0), Vector3(2.6, 0.4, 2.6))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(5.7, 5.1, 4.07), 3.0, 13.0)
	add_cannon("Cannon2", Vector3(-6.99, 13.9, 0.29), 3.0, 13.0)
	add_cannon("Cannon3", Vector3(5.34, 22.7, -4.53), 3.0, 13.0)
	add_cannon("Cannon4", Vector3(2.82, 29.3, 6.41), 3.0, 13.0)

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0.0, 8.0, 0.0), Vector3(3.0, 0.4, 3.0), "y", 6.0, 2.2)
	add_moving_platform("Move2", Vector3(5.34, 23.8, -4.53), Vector3(3.0, 0.4, 3.0), "x", 3.5, 2.4)

	# --- buttons + exit ---
	add_button("Button_BS2", Vector3(3.9, 6.9, 11.35))
	add_button("Button_BS8", Vector3(2.94, 20.1, -11.63))
	add_button("Button_BS11", Vector3(10.31, 26.7, 6.14))
	add_button("Button_S2_nook", Vector3(7.47, 13.2, 6.62))
	add_button("Button_S6_nook", Vector3(-5.86, 22.0, 1.37))
	add_button("Button_S10_nook", Vector3(-4.22, 30.8, -0.58))
	add_exit("Exit", Vector3(0, 32.2, 0))

	add_player(spawn_point)
	add_lava(-10.0, 1.10)
	add_camera(Vector3(0, 20, 30), Vector3(0, 16, 0))

func build_level_7():
	level_name = "Skyline"
	buttons_needed = 4
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -20.0
	camera_base_distance = 34.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- expansive arena ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(26, 0.4, 26))
	add_platform("L0_0", Vector3(-9, 2.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_0", Vector3(-3, 2.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_0", Vector3(3, 2.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_0", Vector3(9, 2.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_1", Vector3(-9, 4.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_1", Vector3(-3, 4.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_1", Vector3(3, 4.4, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_1", Vector3(9, 4.4, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_2", Vector3(-9, 6.6, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_2", Vector3(-3, 6.6, -3), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L2_2", Vector3(3, 6.6, 0), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L3_2", Vector3(9, 6.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_3", Vector3(-9, 8.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_3", Vector3(-3, 8.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_3", Vector3(3, 8.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_3", Vector3(9, 8.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_4", Vector3(-9, 11.0, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_4", Vector3(-3, 11.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_4", Vector3(3, 11.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_4", Vector3(9, 11.0, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_5", Vector3(-9, 13.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_5", Vector3(-3, 13.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_5", Vector3(3, 13.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_5", Vector3(9, 13.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_6", Vector3(-9, 15.4, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_6", Vector3(-3, 15.4, -3), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L2_6", Vector3(3, 15.4, 0), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L3_6", Vector3(9, 15.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_7", Vector3(-9, 17.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_7", Vector3(-3, 17.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_7", Vector3(3, 17.6, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_7", Vector3(9, 17.6, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_8", Vector3(-9, 19.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_8", Vector3(-3, 19.8, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_8", Vector3(3, 19.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_8", Vector3(9, 19.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_9", Vector3(-9, 22.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_9", Vector3(-3, 22.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_9", Vector3(3, 22.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_9", Vector3(9, 22.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_10", Vector3(-9, 24.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_10", Vector3(-3, 24.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_10", Vector3(3, 24.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_10", Vector3(9, 24.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("Top", Vector3(0, 26.4, 0), Vector3(5.5, 0.4, 5.5))
	add_platform("SL2", Vector3(-14, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR2", Vector3(14, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL5", Vector3(-14, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR5", Vector3(14, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL8", Vector3(-14, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR8", Vector3(14, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL10", Vector3(-14, 24.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR10", Vector3(14, 24.2, 0), Vector3(3.2, 0.4, 3.2))

	# --- tall pillars (grapple anchors) ---
	add_pillar("Pillar1", Vector3(-6.0, 15.2, -7), Vector3(2.6, 32.4, 2.6))
	add_pillar("Pillar2", Vector3(-6.0, 15.2, 7), Vector3(2.6, 32.4, 2.6))
	add_pillar("Pillar3", Vector3(0.0, 15.2, -7), Vector3(2.6, 32.4, 2.6))
	add_pillar("Pillar4", Vector3(0.0, 15.2, 7), Vector3(2.6, 32.4, 2.6))
	add_pillar("Pillar5", Vector3(6.0, 15.2, -7), Vector3(2.6, 32.4, 2.6))
	add_pillar("Pillar6", Vector3(6.0, 15.2, 7), Vector3(2.6, 32.4, 2.6))

	# --- climbable walls ---

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(-9, 24.2, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move2", Vector3(-3, 24.2, 6), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 13.2, 0), Vector3(0, 1, 0), Vector3(3.0, 0.4, 3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-9, 7.3, 3), 3.2, 13.0)
	add_cannon("Cannon2", Vector3(-3, 13.9, 0), 3.2, 13.0)
	add_cannon("Cannon3", Vector3(3, 20.5, 0), 3.2, 13.0)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-14, 6.9, 0))
	add_button("Button_SR2", Vector3(14, 6.9, 0))
	add_button("Button_SL5", Vector3(-14, 13.5, 0))
	add_button("Button_SR5", Vector3(14, 13.5, 0))
	add_exit("Exit", Vector3(0, 27.8, 0))

	add_player(spawn_point)
	add_lava(-10.0, 1.15)
	add_camera(Vector3(0, 17, 26), Vector3(0, 14, 0))

func build_level_8():
	level_name = "Highrise"
	buttons_needed = 5
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -21.0
	camera_base_distance = 36.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- expansive arena ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(28, 0.4, 28))
	add_platform("L0_0", Vector3(-9, 2.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_0", Vector3(-3, 2.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_0", Vector3(3, 2.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_0", Vector3(9, 2.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_1", Vector3(-9, 4.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_1", Vector3(-3, 4.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_1", Vector3(3, 4.4, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_1", Vector3(9, 4.4, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_2", Vector3(-9, 6.6, 3), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L1_2", Vector3(-3, 6.6, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_2", Vector3(3, 6.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_2", Vector3(9, 6.6, 0), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L0_3", Vector3(-9, 8.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_3", Vector3(-3, 8.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_3", Vector3(3, 8.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_3", Vector3(9, 8.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_4", Vector3(-9, 11.0, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_4", Vector3(-3, 11.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_4", Vector3(3, 11.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_4", Vector3(9, 11.0, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_5", Vector3(-9, 13.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_5", Vector3(-3, 13.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_5", Vector3(3, 13.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_5", Vector3(9, 13.2, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_6", Vector3(-9, 15.4, 3), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L1_6", Vector3(-3, 15.4, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_6", Vector3(3, 15.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_6", Vector3(9, 15.4, 0), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L0_7", Vector3(-9, 17.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_7", Vector3(-3, 17.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_7", Vector3(3, 17.6, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_7", Vector3(9, 17.6, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_8", Vector3(-9, 19.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_8", Vector3(-3, 19.8, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_8", Vector3(3, 19.8, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_8", Vector3(9, 19.8, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_9", Vector3(-9, 22.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_9", Vector3(-3, 22.0, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_9", Vector3(3, 22.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_9", Vector3(9, 22.0, 3), Vector3(3.4, 0.4, 3.4))
	add_platform("L0_10", Vector3(-9, 24.2, 3), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L1_10", Vector3(-3, 24.2, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_10", Vector3(3, 24.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_10", Vector3(9, 24.2, 0), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("L0_11", Vector3(-9, 26.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L1_11", Vector3(-3, 26.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("L2_11", Vector3(3, 26.4, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("L3_11", Vector3(9, 26.4, -3), Vector3(3.4, 0.4, 3.4))
	add_platform("Top", Vector3(0, 28.6, 0), Vector3(5.5, 0.4, 5.5))
	add_platform("SL2", Vector3(-14, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR2", Vector3(14, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL5", Vector3(-14, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR5", Vector3(14, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL8", Vector3(-14, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR8", Vector3(14, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL11", Vector3(-14, 26.4, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR11", Vector3(14, 26.4, 0), Vector3(3.2, 0.4, 3.2))

	# --- tall pillars (grapple anchors) ---
	add_pillar("Pillar1", Vector3(-6.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar2", Vector3(-6.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar3", Vector3(0.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar4", Vector3(0.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar5", Vector3(6.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar6", Vector3(6.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))

	# --- climbable walls ---

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(-9, 26.400000000000002, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move2", Vector3(-3, 26.400000000000002, 6), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move3", Vector3(3, 26.400000000000002, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 15.4, 0), Vector3(0, 1, 0), Vector3(3.0, 0.4, 3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-9, 7.3, 3), 3.2, 13.0)
	add_cannon("Cannon2", Vector3(-3, 13.9, 0), 3.2, 13.0)
	add_cannon("Cannon3", Vector3(3, 20.5, 0), 3.2, 13.0)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-14, 6.9, 0))
	add_button("Button_SR2", Vector3(14, 6.9, 0))
	add_button("Button_SL5", Vector3(-14, 13.5, 0))
	add_button("Button_SR5", Vector3(14, 13.5, 0))
	add_button("Button_SL8", Vector3(-14, 20.1, 0))
	add_exit("Exit", Vector3(0, 30.0, 0))

	add_player(spawn_point)
	add_lava(-11.0, 1.25)
	add_camera(Vector3(0, 18, 28), Vector3(0, 15, 0))

func build_level_9():
	level_name = "Vertigo"
	buttons_needed = 5
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -22.0
	camera_base_distance = 40.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- expansive arena ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(32, 0.4, 32))
	add_platform("L0_0", Vector3(-12, 2.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_0", Vector3(-6, 2.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_0", Vector3(0, 2.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_0", Vector3(6, 2.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_0", Vector3(12, 2.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_1", Vector3(-12, 4.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_1", Vector3(-6, 4.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_1", Vector3(0, 4.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_1", Vector3(6, 4.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_1", Vector3(12, 4.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_2", Vector3(-12, 6.6, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_2", Vector3(-6, 6.6, -3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L2_2", Vector3(0, 6.6, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_2", Vector3(6, 6.6, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L4_2", Vector3(12, 6.6, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_3", Vector3(-12, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_3", Vector3(-6, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_3", Vector3(0, 8.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_3", Vector3(6, 8.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_3", Vector3(12, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_4", Vector3(-12, 11.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_4", Vector3(-6, 11.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_4", Vector3(0, 11.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_4", Vector3(6, 11.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_4", Vector3(12, 11.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_5", Vector3(-12, 13.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_5", Vector3(-6, 13.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_5", Vector3(0, 13.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_5", Vector3(6, 13.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_5", Vector3(12, 13.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_6", Vector3(-12, 15.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_6", Vector3(-6, 15.4, -3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L2_6", Vector3(0, 15.4, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_6", Vector3(6, 15.4, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L4_6", Vector3(12, 15.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_7", Vector3(-12, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_7", Vector3(-6, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_7", Vector3(0, 17.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_7", Vector3(6, 17.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_7", Vector3(12, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_8", Vector3(-12, 19.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_8", Vector3(-6, 19.8, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_8", Vector3(0, 19.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_8", Vector3(6, 19.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_8", Vector3(12, 19.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_9", Vector3(-12, 22.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_9", Vector3(-6, 22.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_9", Vector3(0, 22.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_9", Vector3(6, 22.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_9", Vector3(12, 22.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_10", Vector3(-12, 24.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_10", Vector3(-6, 24.2, -3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L2_10", Vector3(0, 24.2, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_10", Vector3(6, 24.2, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L4_10", Vector3(12, 24.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_11", Vector3(-12, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_11", Vector3(-6, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_11", Vector3(0, 26.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_11", Vector3(6, 26.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_11", Vector3(12, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("Top", Vector3(0, 28.6, 0), Vector3(5.5, 0.4, 5.5))
	add_platform("SL2", Vector3(-17, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR2", Vector3(17, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL5", Vector3(-17, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR5", Vector3(17, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL8", Vector3(-17, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR8", Vector3(17, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL11", Vector3(-17, 26.4, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR11", Vector3(17, 26.4, 0), Vector3(3.2, 0.4, 3.2))

	# --- tall pillars (grapple anchors) ---
	add_pillar("Pillar1", Vector3(-9.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar2", Vector3(-9.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar3", Vector3(-3.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar4", Vector3(-3.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar5", Vector3(3.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar6", Vector3(3.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar7", Vector3(9.0, 16.3, -7), Vector3(2.6, 34.6, 2.6))
	add_pillar("Pillar8", Vector3(9.0, 16.3, 7), Vector3(2.6, 34.6, 2.6))

	# --- climbable walls ---

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(-12, 26.400000000000002, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move2", Vector3(-6, 26.400000000000002, 6), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move3", Vector3(0, 26.400000000000002, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 15.4, 0), Vector3(0, 1, 0), Vector3(3.0, 0.4, 3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-12, 7.3, 3), 3.2, 13.0)
	add_cannon("Cannon2", Vector3(-6, 13.9, 0), 3.2, 13.0)
	add_cannon("Cannon3", Vector3(0, 20.5, 0), 3.2, 13.0)
	add_cannon("Cannon4", Vector3(6, 27.1, -3), 3.2, 13.0)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-17, 6.9, 0))
	add_button("Button_SR2", Vector3(17, 6.9, 0))
	add_button("Button_SL5", Vector3(-17, 13.5, 0))
	add_button("Button_SR5", Vector3(17, 13.5, 0))
	add_button("Button_SL8", Vector3(-17, 20.1, 0))
	add_exit("Exit", Vector3(0, 30.0, 0))

	add_player(spawn_point)
	add_lava(-12.0, 1.35)
	add_camera(Vector3(0, 18, 28), Vector3(0, 15, 0))

func build_level_10():
	level_name = "The Ascent"
	buttons_needed = 6
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -23.0
	camera_base_distance = 44.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- expansive arena ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(36, 0.4, 36))
	add_platform("L0_0", Vector3(-12, 2.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_0", Vector3(-6, 2.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_0", Vector3(0, 2.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_0", Vector3(6, 2.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_0", Vector3(12, 2.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_1", Vector3(-12, 4.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_1", Vector3(-6, 4.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_1", Vector3(0, 4.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_1", Vector3(6, 4.4, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_1", Vector3(12, 4.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_2", Vector3(-12, 6.6, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L1_2", Vector3(-6, 6.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_2", Vector3(0, 6.6, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_2", Vector3(6, 6.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_2", Vector3(12, 6.6, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L0_3", Vector3(-12, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_3", Vector3(-6, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_3", Vector3(0, 8.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_3", Vector3(6, 8.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_3", Vector3(12, 8.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_4", Vector3(-12, 11.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_4", Vector3(-6, 11.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_4", Vector3(0, 11.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_4", Vector3(6, 11.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_4", Vector3(12, 11.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_5", Vector3(-12, 13.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_5", Vector3(-6, 13.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_5", Vector3(0, 13.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_5", Vector3(6, 13.2, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_5", Vector3(12, 13.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_6", Vector3(-12, 15.4, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L1_6", Vector3(-6, 15.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_6", Vector3(0, 15.4, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_6", Vector3(6, 15.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_6", Vector3(12, 15.4, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L0_7", Vector3(-12, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_7", Vector3(-6, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_7", Vector3(0, 17.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_7", Vector3(6, 17.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_7", Vector3(12, 17.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_8", Vector3(-12, 19.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_8", Vector3(-6, 19.8, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_8", Vector3(0, 19.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_8", Vector3(6, 19.8, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_8", Vector3(12, 19.8, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_9", Vector3(-12, 22.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_9", Vector3(-6, 22.0, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_9", Vector3(0, 22.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_9", Vector3(6, 22.0, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_9", Vector3(12, 22.0, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_10", Vector3(-12, 24.2, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L1_10", Vector3(-6, 24.2, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_10", Vector3(0, 24.2, 0), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L3_10", Vector3(6, 24.2, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_10", Vector3(12, 24.2, 3), Vector3(3.3, 0.4, 3.3), "ice")
	add_platform("L0_11", Vector3(-12, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_11", Vector3(-6, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_11", Vector3(0, 26.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_11", Vector3(6, 26.4, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_11", Vector3(12, 26.4, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L0_12", Vector3(-12, 28.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L1_12", Vector3(-6, 28.6, 3), Vector3(3.3, 0.4, 3.3))
	add_platform("L2_12", Vector3(0, 28.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("L3_12", Vector3(6, 28.6, -3), Vector3(3.3, 0.4, 3.3))
	add_platform("L4_12", Vector3(12, 28.6, 0), Vector3(3.3, 0.4, 3.3))
	add_platform("Top", Vector3(0, 30.8, 0), Vector3(5.5, 0.4, 5.5))
	add_platform("SL2", Vector3(-17, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR2", Vector3(17, 6.6, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL5", Vector3(-17, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR5", Vector3(17, 13.2, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL8", Vector3(-17, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR8", Vector3(17, 19.8, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SL11", Vector3(-17, 26.4, 0), Vector3(3.2, 0.4, 3.2))
	add_platform("SR11", Vector3(17, 26.4, 0), Vector3(3.2, 0.4, 3.2))

	# --- tall pillars (grapple anchors) ---
	add_pillar("Pillar1", Vector3(-9.0, 17.4, -7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar2", Vector3(-9.0, 17.4, 7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar3", Vector3(-3.0, 17.4, -7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar4", Vector3(-3.0, 17.4, 7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar5", Vector3(3.0, 17.4, -7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar6", Vector3(3.0, 17.4, 7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar7", Vector3(9.0, 17.4, -7), Vector3(2.6, 36.8, 2.6))
	add_pillar("Pillar8", Vector3(9.0, 17.4, 7), Vector3(2.6, 36.8, 2.6))

	# --- climbable walls ---

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(-12, 28.6, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move2", Vector3(-6, 28.6, 6), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move3", Vector3(0, 28.6, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move4", Vector3(6, 28.6, 6), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 15.4, 0), Vector3(0, 1, 0), Vector3(3.0, 0.4, 3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-12, 7.3, 3), 3.2, 13.0)
	add_cannon("Cannon2", Vector3(-6, 13.9, 0), 3.2, 13.0)
	add_cannon("Cannon3", Vector3(0, 20.5, 0), 3.2, 13.0)
	add_cannon("Cannon4", Vector3(6, 27.1, -3), 3.2, 13.0)

	# --- buttons + exit ---
	add_button("Button_SL2", Vector3(-17, 6.9, 0))
	add_button("Button_SR2", Vector3(17, 6.9, 0))
	add_button("Button_SL5", Vector3(-17, 13.5, 0))
	add_button("Button_SR5", Vector3(17, 13.5, 0))
	add_button("Button_SL8", Vector3(-17, 20.1, 0))
	add_button("Button_SR8", Vector3(17, 20.1, 0))
	add_exit("Exit", Vector3(0, 32.2, 0))

	add_player(spawn_point)
	add_lava(-13.0, 1.50)
	add_camera(Vector3(0, 20, 30), Vector3(0, 16, 0))
