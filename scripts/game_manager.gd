# game_manager.gd - Main game manager for "The Floor Is Lava"
# A 3D platforming survival game using CharacterBody3D

extends Node3D

enum GameState {
	MENU,
	PLAYING,
	PAUSED,
	LEVEL_COMPLETE,
	GAME_OVER
}

var current_state: int = GameState.MENU
var current_level: int = 0
var total_levels: int = 3
var transition_timer: float = 0.0

# Game objects
var player_body: CharacterBody3D = null
var lava_body: Area3D = null
var saw_blades: Array = []
var buttons: Array = []

# Player state
var player_stamina: float = 100.0
var player_stamina_max: float = 100.0
var player_dead: bool = false
var player_on_ground: bool = false
var player_climbing: bool = false

# Level state
var level_buttons_needed: int = 1
var level_buttons_pressed: int = 0
var level_exit_open: bool = false
var level_timer: float = 0.0

const SPEED: float = 6.0
const JUMP_VEL: float = 7.0
const CLIMB_SPEED: float = 3.0
const DRAIN_RATE: float = 12.0
const REGEN_RATE: float = 6.0

func _ready():
	print("=== The Floor Is Lava - v1.0 ===")
	Input.add_joy_mapping("default", true)
	load_level(0)

func _process(delta: float):
	match current_state:
		GameState.PLAYING:
			game_update(delta)
		GameState.GAME_OVER:
			transition_timer -= delta
			if transition_timer <= 0: respawn_player()
		GameState.LEVEL_COMPLETE:
			transition_timer -= delta
			if transition_timer <= 0: next_level()

# ==================== GAME LOOP ====================

func game_update(delta: float):
	if not player_body or player_dead: return
	level_timer += delta
	
	# 1. Player input
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var move_dir := Vector3(input_dir.x, 0, input_dir.y)
	if move_dir.length() > 0: move_dir = move_dir.normalized()
	
	# 2. Ground check
	var ground_y = get_ground_y(player_body.position)
	player_on_ground = (player_body.position.y - 0.5) <= (ground_y + 0.15) and player_body.velocity.y <= 0.1
	
	# 3. Climb check
	player_climbing = false
	if not player_on_ground:
		for child in get_children():
			if child is Area3D and child.get_meta("climbable", false):
				var c = child as Area3D
				if abs(player_body.position.x - c.position.x) < 1.2 and abs(player_body.position.z - c.position.z) < 1.2:
					if abs(player_body.position.y - c.position.y) < 2.5:
						player_climbing = true
						break
	
	# 4. Jump
	if Input.is_action_just_pressed("ui_up") and player_on_ground:
		player_body.velocity.y = JUMP_VEL
		player_on_ground = false
	
	# 5. Movement
	if player_climbing:
		var climb_input := Input.get_axis("ui_down", "ui_up")
		player_body.velocity = Vector3(input_dir.x * 2.5, climb_input * CLIMB_SPEED, 0.0)
		player_stamina -= DRAIN_RATE * delta
		if player_stamina <= 0:
			player_stamina = 0
			player_climbing = false
	else:
		if move_dir.length() > 0:
			player_body.velocity.x = move_dir.x * SPEED
			player_body.velocity.z = move_dir.z * SPEED
		else:
			player_body.velocity.x = move_toward(player_body.velocity.x, 0.0, SPEED * 2)
			player_body.velocity.z = move_toward(player_body.velocity.z, 0.0, SPEED * 2)
		if player_stamina < player_stamina_max:
			player_stamina = min(player_stamina + REGEN_RATE * delta, player_stamina_max)
	
	# 6. Lava rise
	if lava_body:
		var speed = lava_body.get_meta("rise_speed", 0.3)
		lava_body.position.y += speed * delta
	
	# 7. Hazards
	for saw in saw_blades:
		if saw:
			move_saw(saw, delta)
			if abs(player_body.position.x - saw.position.x) < 1.0 and abs(player_body.position.y - saw.position.y) < 1.0 and abs(player_body.position.z - saw.position.z) < 1.0:
				kill_player("hit a saw blade")
				return
	
	# 8. Death checks
	if player_body.position.y < -20.0:
		kill_player("fell out of bounds")
		return
	if lava_body and player_body.position.y < lava_body.position.y + 0.8:
		kill_player("touched the lava")
		return
	
	# 9. Button interaction
	for btn in buttons:
		if btn and not btn.get_meta("activated", false):
			if player_body.position.distance_to(btn.position) < 1.5:
				btn.set_meta("activated", true)
				level_buttons_pressed += 1
				print("Button ", level_buttons_pressed, "/", level_buttons_needed)
				if level_buttons_pressed >= level_buttons_needed:
					level_exit_open = true
					print("Exit unlocked!")
	
	# 10. Exit check
	if level_exit_open:
		var exit_node = get_node_or_null("Exit")
		if exit_node and player_body.position.distance_to(exit_node.position) < 2.0:
			current_state = GameState.LEVEL_COMPLETE
			transition_timer = 1.5
			print("Level ", current_level + 1, " done in ", snapped(level_timer, 0.1), "s!")

func get_ground_y(pos: Vector3) -> float:
	var best_y: float = -999.0
	for child in get_children():
		if child is Area3D and not child.get_meta("is_lava", false) and not child.get_meta("is_saw", false) and not child.get_meta("is_button", false) and not child.get_meta("is_exit", false) and not child.get_meta("climbable", false):
			var a = child as Area3D
			var cy = a.position.y
			var ch = 0.25
			if abs(pos.x - a.position.x) < 2.0 and abs(pos.z - a.position.z) < 2.0:
				if cy + ch > best_y and cy + ch <= pos.y - 0.3:
					best_y = cy + ch
	return best_y

func move_saw(saw: Area3D, delta: float):
	var t = saw.get_meta("timer", 0.0) + delta * saw.get_meta("speed", 1.0)
	saw.set_meta("timer", t)
	var r = saw.get_meta("range", 2.0)
	var origin = saw.get_meta("origin", saw.position)
	var axis = saw.get_meta("axis", "x")
	var off = sin(t) * r
	match axis:
		"x": saw.position.x = origin.x + off
		"z": saw.position.z = origin.z + off
		_ : saw.position.x = origin.x + off

# ==================== GAME FLOW ====================

func kill_player(msg: String):
	if player_dead: return
	player_dead = true
	print("Death: ", msg)
	current_state = GameState.GAME_OVER
	transition_timer = 1.0

func respawn_player():
	if player_body:
		player_body.position = Vector3(0, 1, 0)
		player_body.velocity = Vector3(0, 0, 0)
	if lava_body:
		lava_body.position.y = lava_body.get_meta("start_y", -5.0)
	player_dead = false
	player_stamina = player_stamina_max
	level_buttons_pressed = 0
	level_exit_open = false
	level_timer = 0.0
	current_state = GameState.PLAYING

func next_level():
	current_level += 1
	if current_level >= total_levels:
		print("!!! YOU WIN !!!")
		current_level = 0
	load_level(current_level)

# ==================== LEVEL BUILDING ====================

func make_box(parent: Node3D, size: Vector3):
	var box = BoxShape3D.new()
	box.size = size
	var cs = CollisionShape3D.new()
	cs.shape = box
	parent.add_child(cs)

func make_cylinder(parent: Node3D, radius: float, height: float):
	var cyl = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	var cs = CollisionShape3D.new()
	cs.shape = cyl
	parent.add_child(cs)

func make_sphere(parent: Node3D, radius: float):
	var sp = SphereShape3D.new()
	sp.radius = radius
	var cs = CollisionShape3D.new()
	cs.shape = sp
	parent.add_child(cs)

func add_platform(name: String, pos: Vector3, size: Vector3):
	var a = Area3D.new()
	a.name = name
	a.position = pos
	make_box(a, size)
	add_child(a)

func add_wall(name: String, pos: Vector3, size: Vector3):
	var a = Area3D.new()
	a.name = name
	a.position = pos
	make_box(a, size)
	a.set_meta("climbable", true)
	add_child(a)

func add_saw(name: String, pos: Vector3, radius: float, axis: String, range: float, speed: float):
	var a = Area3D.new()
	a.name = name
	a.position = pos
	make_cylinder(a, radius, 0.15)
	a.set_meta("is_saw", true)
	a.set_meta("axis", axis)
	a.set_meta("range", range)
	a.set_meta("speed", speed)
	a.set_meta("origin", pos)
	a.set_meta("timer", 0.0)
	add_child(a)
	saw_blades.append(a)

func add_button(name: String, pos: Vector3):
	var a = Area3D.new()
	a.name = name
	a.position = pos
	make_box(a, Vector3(0.6, 0.2, 0.6))
	a.set_meta("is_button", true)
	a.set_meta("activated", false)
	add_child(a)
	buttons.append(a)

func add_exit(name: String, pos: Vector3):
	var a = Area3D.new()
	a.name = name
	a.position = pos
	make_box(a, Vector3(2.0, 3.0, 0.3))
	a.set_meta("is_exit", true)
	add_child(a)

func add_player(pos: Vector3):
	var b = CharacterBody3D.new()
	b.name = "Player"
	b.position = pos
	make_sphere(b, 0.5)
	add_child(b)
	player_body = b

func add_lava(start_y: float, speed: float):
	var a = Area3D.new()
	a.name = "Lava"
	a.position = Vector3(0, start_y, 0)
	make_box(a, Vector3(40.0, 0.3, 40.0))
	a.set_meta("is_lava", true)
	a.set_meta("start_y", start_y)
	a.set_meta("rise_speed", speed)
	add_child(a)
	lava_body = a

func add_camera(pos: Vector3, target: Vector3):
	var c = Camera3D.new()
	c.name = "Camera"
	c.position = pos
	c.fov = 65.0
	c.near = 0.1
	c.far = 100.0
	add_child(c)
	c.look_at(target)

func clear_level():
	player_body = null
	lava_body = null
	saw_blades = []
	buttons = []
	player_dead = false
	player_stamina = player_stamina_max
	level_buttons_pressed = 0
	level_exit_open = false
	level_timer = 0.0
	for child in get_children():
		remove_child(child)
		child.queue_free()

func load_level(num: int):
	print("=== Level ", num + 1, " ===")
	clear_level()
	match num:
		0: build_level_1()
		1: build_level_2()
		2: build_level_3()
		_: build_level_1()
	current_state = GameState.PLAYING

# ==================== LEVELS ====================

func build_level_1():
	level_buttons_needed = 1
	add_platform("Gnd", Vector3(0, 0, 0), Vector3(8, 0.5, 8))
	add_platform("Mid", Vector3(0, 3, 0), Vector3(4, 0.3, 4))
	add_platform("L", Vector3(-3, 5.5, 0), Vector3(2, 0.3, 2))
	add_platform("R", Vector3(3, 5.5, 2), Vector3(2, 0.3, 2))
	add_platform("Up", Vector3(0, 8, 0), Vector3(3, 0.3, 3))
	add_platform("ExitPlat", Vector3(0, 10, 0), Vector3(3, 0.4, 3))
	add_wall("W1", Vector3(3, 1.5, 3), Vector3(0.3, 3, 2))
	add_wall("W2", Vector3(-3, 4, 3), Vector3(0.3, 3, 2))
	add_button("Btn1", Vector3(-3, 6, 0))
	add_exit("Exit", Vector3(0, 10, 2))
	add_player(Vector3(0, 1, 0))
	add_lava(-5.0, 0.3)
	add_camera(Vector3(0, 8, 12), Vector3(0, 4, 0))

func build_level_2():
	level_buttons_needed = 2
	add_platform("Gnd", Vector3(0, 0, 0), Vector3(6, 0.5, 6))
	add_platform("P1", Vector3(-2, 3, 0), Vector3(2, 0.3, 2))
	add_platform("P2", Vector3(2, 3, 0), Vector3(2, 0.3, 2))
	add_platform("P3", Vector3(0, 5, 0), Vector3(3, 0.3, 3))
	add_platform("P4", Vector3(-4, 7, 0), Vector3(2, 0.3, 2))
	add_platform("P5", Vector3(4, 7, 0), Vector3(2, 0.3, 2))
	add_platform("P6", Vector3(0, 9, 0), Vector3(4, 0.3, 4))
	add_platform("P7", Vector3(-2, 11, 2), Vector3(2, 0.3, 2))
	add_platform("ExitPlat", Vector3(2, 14, 0), Vector3(3, 0.4, 3))
	add_wall("W1", Vector3(0, 2, 3), Vector3(0.3, 4, 2))
	add_wall("W2", Vector3(3, 6, 3), Vector3(0.3, 3, 2))
	add_wall("W3", Vector3(-3, 8, 3), Vector3(0.3, 3, 2))
	add_saw("S1", Vector3(0, 5.5, 0), 0.6, "x", 2.0, 1.5)
	add_button("B1", Vector3(-4, 7.5, 0))
	add_button("B2", Vector3(4, 7.5, 0))
	add_exit("Exit", Vector3(2, 14, 2))
	add_player(Vector3(0, 1, 0))
	add_lava(-5.0, 0.5)
	add_camera(Vector3(0, 10, 14), Vector3(0, 6, 0))

func build_level_3():
	level_buttons_needed = 3
	var ps = [Vector3(0, 0, 0), Vector3(0, 3, 0), Vector3(-3, 3, 0), Vector3(3, 3, 0),
		Vector3(0, 5, 0), Vector3(-3, 7, 2), Vector3(3, 8, -2), Vector3(0, 10, 0),
		Vector3(-3, 12, 0), Vector3(3, 13, 0), Vector3(0, 15, 0)]
	var sz = [Vector3(5, 0.5, 5), Vector3(2, 0.3, 2), Vector3(2, 0.3, 2), Vector3(2, 0.3, 2),
		Vector3(3, 0.3, 3), Vector3(2, 0.3, 2), Vector3(2, 0.3, 2), Vector3(3, 0.3, 3),
		Vector3(2, 0.3, 2), Vector3(2, 0.3, 2), Vector3(3, 0.3, 3)]
	for i in range(ps.size()): add_platform("P"+str(i), ps[i], sz[i])
	add_platform("ExitPlat", Vector3(0, 18, 0), Vector3(3, 0.4, 3))
	add_wall("W0", Vector3(-2, 2, 3), Vector3(0.3, 4, 3))
	add_wall("W1", Vector3(2, 6, 3), Vector3(0.3, 4, 3))
	add_wall("W2", Vector3(-2, 10, 3), Vector3(0.3, 4, 3))
	add_wall("W3", Vector3(2, 14, 3), Vector3(0.3, 4, 3))
	add_saw("S1", Vector3(0, 5.5, 0), 0.7, "x", 3.0, 2.0)
	add_saw("S2", Vector3(0, 11, 0), 0.7, "x", 3.0, 2.0)
	add_button("B1", Vector3(-3, 7.5, 2))
	add_button("B2", Vector3(3, 8.5, -2))
	add_button("B3", Vector3(0, 15.5, 0))
	add_exit("Exit", Vector3(0, 18, 2))
	add_player(Vector3(0, 1, 0))
	add_lava(-5.0, 0.7)
	add_camera(Vector3(0, 12, 16), Vector3(0, 8, 0))