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
var total_levels: int = 3
var transition_timer: float = 0.0
var message: String = ""

# objects (rebuilt every level)
var player: CharacterBody3D = null
var player_mesh: MeshInstance3D = null
var lava: StaticBody3D = null
var exit_node: Node3D = null
var saws: Array = []
var buttons: Array = []
var camera: Camera3D = null

# gameplay values
var stamina: float = 100.0
var stamina_max: float = 150.0
var climbing: bool = false
var dead: bool = false

var buttons_needed: int = 1
var buttons_pressed: int = 0
var exit_open: bool = false
var level_time: float = 0.0
var lava_started: bool = false
var fall_limit: float = -35.0
var camera_base_distance: float = 10.0

# movement tuning
const SPEED: float = 7.0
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

# ------------------------------------------------------------------ setup

var _dbg_t: float = 0.0
var _shot_frames: int = -1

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
		elif a == "--shot":
			_shot_frames = 0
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

# ------------------------------------------------------------------ loop

func _process(delta: float):
	update_hud()
	# optional screenshot mode: run with  -- --shot
	if _shot_frames >= 0:
		_shot_frames += 1
		if _shot_frames == 90:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var shot_path := "/tmp/floor_shot_%d.png" % (current_level + 1)
			img.save_png(shot_path)
			print("[shot] saved ", shot_path)
			get_tree().quit()
			return
	match current_state:
		GameState.GAME_OVER:
			transition_timer -= delta
			if transition_timer <= 0:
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

# mouse-look: hold right button and drag to orbit the camera; wheel to zoom
func _input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		right_mouse_held = event.pressed
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if right_mouse_held else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and right_mouse_held:
		camera_yaw -= event.relative.x * MOUSE_SENS
		camera_pitch = clamp(camera_pitch + event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = clamp(camera_distance - 1.5, 6.0, 30.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = clamp(camera_distance + 1.5, 6.0, 30.0)

# automated check of jump / double-jump / mouse-look:  -- --selftest
func _press_jump_for_frames(n: int):
	Input.action_press("jump")
	for i in range(n):
		await get_tree().physics_frame
	Input.action_release("jump")

func _run_selftest():
	# move to a clear column of the chamber (no platform overhead) for the jump tests
	player.position = Vector3(7, 1.0, 7)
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
	climbing = false
	if not on_floor and is_near_climbable():
		climbing = true

	if climbing:
		var climb_axis := Input.get_axis("move_back", "move_forward")  # forward = up
		player.velocity = Vector3(dir.x * 2.0, climb_axis * CLIMB_SPEED, dir.z * 2.0)
		stamina -= CLIMB_DRAIN * delta
		if stamina <= 0.0:
			stamina = 0.0
			climbing = false
			player.velocity.y = -4.0  # slide down when exhausted
	else:
		if dir.length() > 0.0:
			player.velocity.x = dir.x * SPEED
			player.velocity.z = dir.z * SPEED
		else:
			player.velocity.x = move_toward(player.velocity.x, 0.0, SPEED * 4.0 * delta * 60.0 * 0.05)
			player.velocity.z = move_toward(player.velocity.z, 0.0, SPEED * 4.0 * delta * 60.0 * 0.05)
		if stamina < stamina_max:
			stamina = min(stamina + CLIMB_REGEN * delta, stamina_max)

	# ---- jump & double jump
	if Input.is_action_just_pressed("jump"):
		if on_floor:
			player.velocity.y = JUMP_VELOCITY
			jumps_used = 1
		elif jumps_used < MAX_JUMPS:
			player.velocity.y = max(player.velocity.y, DOUBLE_JUMP_VELOCITY)
			jumps_used += 1

	was_on_floor = on_floor

	# ---- move
	player.move_and_slide()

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

	# ---- saws
	for s in saws:
		move_saw(s, delta)
		if player.position.distance_to(s.position) < 1.0:
			kill_player("You were sliced by a saw blade!")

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

func is_near_climbable() -> bool:
	for child in get_children():
		if child is StaticBody3D and child.get_meta("climbable", false):
			var dx: float = abs(player.position.x - child.position.x)
			var dz: float = abs(player.position.z - child.position.z)
			var dy: float = abs(player.position.y - child.position.y)
			var half_h: float = child.get_meta("half_height", 2.0)
			if dx < 1.6 and dz < 1.6 and dy < half_h + 1.0:
				return true
	return false

func move_saw(saw: Node3D, delta: float):
	var t: float = saw.get_meta("timer", 0.0) + delta * saw.get_meta("speed", 1.0)
	saw.set_meta("timer", t)
	var r: float = saw.get_meta("range", 2.0)
	var origin: Vector3 = saw.get_meta("origin", saw.position)
	var off: float = sin(t) * r
	match saw.get_meta("axis", "x"):
		"z":
			saw.position.z = origin.z + off
		"y":
			saw.position.y = origin.y + off
		_:
			saw.position.x = origin.x + off

func update_hud():
	if not hud:
		return
	var status := ""
	match current_state:
		GameState.GAME_OVER: status = "  <DEAD>"
		GameState.LEVEL_COMPLETE: status = "  <COMPLETE>"
	var climb_txt := "CLIMBING" if climbing else "        "
	var jumps_left: int = max(0, MAX_JUMPS - jumps_used)
	hud.text = "Level %d/%d    Time %.1fs    Buttons %d/%d    Stamina %3d%%    Jumps %d    %s%s\nWASD move    Space jump / double-jump    Right-drag look    Scroll zoom" % [
		current_level + 1, total_levels, level_time,
		buttons_pressed, buttons_needed, int(stamina), jumps_left, climb_txt, status
	]
	if center_msg:
		if message != "":
			center_msg.text = message
			center_msg.visible = true
		else:
			center_msg.visible = false

# ------------------------------------------------------------------ flow

func kill_player(reason: String):
	if dead:
		return
	dead = true
	print("Death: ", reason)
	message = reason + "\nRespawning..."
	current_state = GameState.GAME_OVER
	transition_timer = 1.5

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

func add_platform(name: String, pos: Vector3, size: Vector3, color: Color = Color(0.35, 0.4, 0.5)):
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
	_add_mesh(b, bm, color)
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

func add_saw(name: String, pos: Vector3, radius: float, axis: String, rng: float, speed: float):
	var a := Area3D.new()
	a.name = name
	a.position = pos
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 0.2
	cs.shape = cyl
	a.add_child(cs)
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.2
	_add_mesh(a, cm, Color(0.85, 0.85, 0.9))
	a.set_meta("is_saw", true)
	a.set_meta("axis", axis)
	a.set_meta("range", rng)
	a.set_meta("speed", speed)
	a.set_meta("origin", pos)
	a.set_meta("timer", 0.0)
	add_child(a)
	saws.append(a)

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
	c.name = "Camera"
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
	saws = []
	buttons = []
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	message = ""
	for child in get_children():
		if child is CanvasLayer or child is WorldEnvironment or child is DirectionalLight3D:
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
		_: build_level_1()
	current_state = GameState.PLAYING

# ------------------------------------------------------------------ levels


func build_level_1():
	buttons_needed = 2
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -22.0
	camera_base_distance = 15.0
	camera_distance = camera_base_distance
	camera_pitch = 0.27

	# --- main climbing route (zig-zags around a 16x16 floor) ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(16, 0.6, 16))
	add_platform("S1", Vector3(0, 2.2, 4), Vector3(4, 0.4, 4))
	add_platform("S2", Vector3(5, 4.4, 4), Vector3(3.6, 0.4, 3.6))
	add_platform("S3", Vector3(5, 6.6, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("S4", Vector3(0, 8.8, -4), Vector3(4, 0.4, 4))
	add_platform("S5", Vector3(-5, 11.0, -4), Vector3(3.6, 0.4, 3.6))
	add_platform("S6", Vector3(-5, 13.2, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("ExitPlat", Vector3(0, 15.4, 0), Vector3(5, 0.4, 5))

	# --- side branches (extra room to move / alternate routes) ---
	add_platform("Alt1", Vector3(0, 4.4, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("Alt2", Vector3(3, 8.8, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("Alt3", Vector3(-3, 11.0, 0), Vector3(3.6, 0.4, 3.6))

	add_wall("Wall1", Vector3(-7.5, 4, 0), Vector3(0.4, 8, 3))
	add_wall("Wall2", Vector3(7.5, 8, 0), Vector3(0.4, 8, 3))

	add_button("Button1", Vector3(5, 6.9, 0))
	add_button("Button2", Vector3(-3, 11.3, 0))
	add_exit("Exit", Vector3(0, 16.8, 0))

	add_player(spawn_point)
	add_lava(-12.0, 0.35)
	add_camera(Vector3(0, 14, 18), Vector3(0, 8, 0))

func build_level_2():
	buttons_needed = 3
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -26.0
	camera_base_distance = 18.0
	camera_distance = camera_base_distance
	camera_pitch = 0.26

	# --- main route ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(13, 0.6, 13))
	add_platform("S1", Vector3(0, 2.2, 5), Vector3(4, 0.4, 4))
	add_platform("S2", Vector3(4.5, 4.4, 5), Vector3(3.6, 0.4, 3.6))
	add_platform("S3", Vector3(6, 6.6, 1), Vector3(3.6, 0.4, 3.6))
	add_platform("S4", Vector3(4.5, 8.8, -4), Vector3(3.6, 0.4, 3.6))
	add_platform("S5", Vector3(0, 11.0, -5), Vector3(4, 0.4, 4))
	add_platform("S6", Vector3(-4.5, 13.2, -4), Vector3(3.6, 0.4, 3.6))
	add_platform("S7", Vector3(-6, 15.4, 1), Vector3(3.6, 0.4, 3.6))
	add_platform("S8", Vector3(-4.5, 17.6, 5), Vector3(3.6, 0.4, 3.6))
	add_platform("S9", Vector3(0, 19.8, 5), Vector3(4, 0.4, 4))
	add_platform("ExitPlat", Vector3(0, 22.0, 0), Vector3(5, 0.4, 5))

	# --- side branches ---
	add_platform("Alt1", Vector3(0, 6.6, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("Alt2", Vector3(0, 13.2, 0), Vector3(3.6, 0.4, 3.6))
	add_platform("Alt3", Vector3(-3, 19.8, 0), Vector3(3.6, 0.4, 3.6))

	add_wall("Wall1", Vector3(-7.5, 5, 0), Vector3(0.4, 10, 3))
	add_wall("Wall2", Vector3(7.5, 9, 0), Vector3(0.4, 10, 3))

	add_saw("Saw1", Vector3(0, 9.9, 0), 0.8, "x", 3.0, 1.8)
	add_saw("Saw2", Vector3(0, 18.7, 0), 0.8, "x", 3.0, 1.8)

	add_button("Button1", Vector3(4.5, 4.9, 5))
	add_button("Button2", Vector3(-4.5, 13.7, -4))
	add_button("Button3", Vector3(-3, 20.1, 0))
	add_exit("Exit", Vector3(0, 23.4, 0))

	add_player(spawn_point)
	add_lava(-16.0, 0.5)
	add_camera(Vector3(0, 17, 22), Vector3(0, 10, 0))

func build_level_3():
	buttons_needed = 4
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -30.0
	camera_base_distance = 20.0
	camera_distance = camera_base_distance
	camera_pitch = 0.25

	# --- main route ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(11, 0.6, 11))
	add_platform("S1", Vector3(0, 2.2, 4), Vector3(3.8, 0.4, 3.8))
	add_platform("S2", Vector3(4, 4.4, 4), Vector3(3.4, 0.4, 3.4))
	add_platform("S3", Vector3(5.5, 6.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("S4", Vector3(4, 8.8, -4), Vector3(3.4, 0.4, 3.4))
	add_platform("S5", Vector3(0, 11.0, -5), Vector3(3.8, 0.4, 3.8))
	add_platform("S6", Vector3(-4, 13.2, -4), Vector3(3.4, 0.4, 3.4))
	add_platform("S7", Vector3(-5.5, 15.4, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("S8", Vector3(-4, 17.6, 4), Vector3(3.4, 0.4, 3.4))
	add_platform("S9", Vector3(0, 19.8, 5), Vector3(3.8, 0.4, 3.8))
	add_platform("S10", Vector3(4, 22.0, 4), Vector3(3.4, 0.4, 3.4))
	add_platform("S11", Vector3(5.5, 24.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("S12", Vector3(0, 26.4, 0), Vector3(3.8, 0.4, 3.8))
	add_platform("ExitPlat", Vector3(0, 28.6, 0), Vector3(5, 0.4, 5))

	# --- side branches ---
	add_platform("Alt1", Vector3(-4, 11.0, -5), Vector3(3.4, 0.4, 3.4))
	add_platform("Alt2", Vector3(4, 19.8, 5), Vector3(3.4, 0.4, 3.4))
	add_platform("Alt3", Vector3(-3, 26.4, 0), Vector3(3.4, 0.4, 3.4))

	add_wall("Wall1", Vector3(-7, 6, 2), Vector3(0.4, 12, 3))
	add_wall("Wall2", Vector3(7, 10, -2), Vector3(0.4, 12, 3))
	add_wall("Wall3", Vector3(-7, 20, 2), Vector3(0.4, 12, 3))
	add_wall("Wall4", Vector3(7, 24, -2), Vector3(0.4, 10, 3))

	add_saw("Saw1", Vector3(0, 9.9, 0), 0.8, "x", 2.5, 2.0)
	add_saw("Saw2", Vector3(0, 18.7, 0), 0.8, "x", 2.5, 2.0)
	add_saw("Saw3", Vector3(0, 25.3, 0), 0.8, "x", 2.5, 2.2)

	add_button("Button1", Vector3(5.5, 6.9, 0))
	add_button("Button2", Vector3(-4, 11.3, -5))
	add_button("Button3", Vector3(4, 20.1, 5))
	add_button("Button4", Vector3(-3, 26.7, 0))
	add_exit("Exit", Vector3(0, 30.0, 0))

	add_player(spawn_point)
	add_lava(-20.0, 0.6)
	add_camera(Vector3(0, 20, 26), Vector3(0, 12, 0))