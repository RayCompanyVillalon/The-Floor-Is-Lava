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

enum GameState { PLAYING, LEVEL_COMPLETE, GAME_OVER, MENU, STATS, CUSTOMIZATION, CREDITS }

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
var platform_boxes: Array = []      # {pos, size} of every non-rotated platform (for seating the exit portal)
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
const DASH_SPEED: float = 48.0       # Shift dash burst speed (camera-relative) - 2x boost
const DASH_COOLDOWN: float = 0.7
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
var pixel_font: Font = null
var controls_panel: PanelContainer = null
var death_label: Label = null
var death_overlay: ColorRect = null
var death_sfx: AudioStreamPlayer = null
var souls_font: Font = null
var death_fade: float = 0.0
var win_label: Label = null
var win_sub_label: Label = null
var win_overlay: ColorRect = null
var win_fade: float = 0.0
var game_finished: bool = false

# ------------------------------------------------------------------ menus, stats & customization
const SAVE_PATH: String = "user://floor_is_lava.cfg"

# grading: total time (seconds) plus a penalty per death; sub-3-minute clear = S+
const GRADE_S_PLUS_TIME: float = 180.0
const GRADE_DEATH_PENALTY: float = 20.0

# overall (run) statistics - persist across levels and restarts
var stat_deaths: int = 0
var stat_jumps: int = 0
var stat_shifts: int = 0
var stat_total_time: float = 0.0
var stat_levels: Array = []          # one dict per completed level

# live per-level counters
var lv_deaths: int = 0
var lv_jumps: int = 0
var lv_shifts: int = 0
var _level_recorded: bool = false

# player customization
var ball_color: Color = Color(0.20, 0.55, 1.00)
const USER_TEX_PATH: String = "user://ball_texture.png"
var ball_texture: ImageTexture = null
var ball_tex_glow: Color = Color(1.0, 1.0, 1.0)

# portal exit (rebuilt each level)
var exit_portal_mat: StandardMaterial3D = null
var exit_particles: CPUParticles3D = null
var exit_light: OmniLight3D = null
var game_env: Environment = null
var post_mat: ShaderMaterial = null

# settings (persisted)
var set_grayscale: bool = false
var set_bloom: int = 0            # 0 = normal, 1 = low, 2 = off
var set_fog: bool = true
var set_grade: bool = true
var set_vignette: bool = true
var set_surface: int = 0          # 0 = lava, 1 = acid, 2 = water

# lava refs (rebuilt each level)
var lava_mat: ShaderMaterial = null
var lava_pops: CPUParticles3D = null
var lava_glow_light: OmniLight3D = null

# pause
var paused: bool = false
var pause_root: Control = null
var pause_info: Label = null
var settings_root: Control = null
var settings_from_pause: bool = false
var settings_buttons: Dictionary = {}
var exit_is_open: bool = false
var _exit_scroll: float = 0.0

# ui roots
var ui_layer: CanvasLayer = null
var menu_root: Control = null
var stats_root: Control = null
var custom_root: Control = null
var credits_root: Control = null
var credits_clip: Control = null
var credits_vbox: VBoxContainer = null
var _credits_started: bool = false
var _credits_speed: float = 0.0
var _credits_time: float = 0.0
var menu_first_button: Button = null
var grade_label: Label = null
var stats_overall_label: Label = null
var stats_grid: GridContainer = null
var stats_back_btn: Button = null
var stats_again_btn: Button = null
var stats_menu_btn: Button = null
var stats_quit_btn: Button = null
var _stats_is_end: bool = false
var custom_preview: TextureRect = null
var custom_sliders: Dictionary = {}
var custom_value_labels: Dictionary = {}
var texture_label: Label = null
var png_dialog: FileDialog = null
var _web_png_callback = null

var _cli_mode: bool = false
var _no_save: bool = false

# ------------------------------------------------------------------ setup

var _dbg_t: float = 0.0
var _shot_frames: int = -1
var _dieshot: bool = false
var _winshot: bool = false
var _winshot_final: bool = false
var _shot_menu: String = ""
var _shot_end: bool = false
var _shot_portal: bool = false
var _shot_portal_open: bool = false
var _shot_png: String = ""
var _credits_at: float = -1.0
var _shot_pause: bool = false
var _cli_gray: bool = false
var _cli_bloom: int = -1
var _cli_surface: int = -1

func _ready():
	print("=== The Floor Is Lava - v1.0 ===")
	setup_input()
	setup_environment()
	var args := OS.get_cmdline_user_args()
	var start_level := 0
	for a in args:
		if a.begins_with("--shot="):
			start_level = int(a.substr(7))
			_shot_frames = 0
			_cli_mode = true
		elif a.begins_with("--level="):
			start_level = int(a.substr(8))
			_cli_mode = true
		elif a == "--shot":
			_shot_frames = 0
			_cli_mode = true
		elif a == "--portalshot":
			_shot_frames = 0
			_shot_portal = true
			_cli_mode = true
		elif a == "--portalshotopen":
			_shot_frames = 0
			_shot_portal = true
			_shot_portal_open = true
			_cli_mode = true
		elif a == "--dieshot":
			_shot_frames = 0
			_dieshot = true
			_cli_mode = true
		elif a == "--winshot":
			_shot_frames = 0
			_winshot = true
			_cli_mode = true
		elif a == "--finalshot":
			_shot_frames = 0
			_winshot = true
			_winshot_final = true
			_cli_mode = true
		elif a == "--endshot":
			_shot_frames = 0
			_winshot = true
			_winshot_final = true
			_shot_end = true
			_cli_mode = true
		elif a == "--shotmenu":
			_shot_frames = 0
			_shot_menu = "menu"
		elif a == "--shotstats":
			_shot_frames = 0
			_shot_menu = "stats"
		elif a == "--shotcustom":
			_shot_frames = 0
			_shot_menu = "custom"
		elif a.begins_with("--pngshot="):
			_shot_frames = 0
			_shot_png = a.substr(10)
		elif a.begins_with("--creditsat="):
			_credits_at = float(a.substr(12))
		elif a == "--shotcredits":
			_shot_frames = 0
			_shot_menu = "credits"
		elif a == "--shotsettings":
			_shot_frames = 0
			_shot_menu = "settings"
		elif a == "--shotpause":
			_shot_frames = 0
			_shot_pause = true
			_cli_mode = true
		elif a == "--gray":
			_cli_gray = true
		elif a.begins_with("--bloom="):
			_cli_bloom = int(a.substr(8))
		elif a == "--acid":
			_cli_surface = 1
		elif a.begins_with("--surface="):
			_cli_surface = int(a.substr(10))
	if args.has("--selftest") or args.has("--endtest") or args.has("--debug-physics"):
		_cli_mode = true
	if args.has("--selftest") or args.has("--endtest"):
		_no_save = true
	if _shot_frames >= 0:
		_no_save = true
	load_save()
	setup_ui()
	_apply_settings()
	if _cli_gray:
		set_grayscale = true
		_apply_settings()
	if _cli_bloom >= 0:
		set_bloom = _cli_bloom
		_apply_settings()
	if _cli_surface >= 0:
		set_surface = _cli_surface
		_apply_settings()
	current_level = start_level
	if _cli_mode:
		# automated test / screenshot modes skip the menu and load a level directly
		load_level(start_level)
	else:
		show_main_menu()
		if _shot_menu == "stats":
			# seed some sample rows so the stats layout is visible in screenshots
			stat_levels.clear()
			for i in range(10):
				stat_levels.append({"num": i + 1, "name": "Chamber %d" % (i + 1), "deaths": i % 3, "jumps": 6 + i, "shifts": i, "time": 9.5 + i * 3.25})
			stat_deaths = 7
			stat_jumps = 61
			stat_shifts = 19
			stat_total_time = 216.4
			show_stats_screen(false)
		elif _shot_menu == "custom":
			show_customization()
		elif _shot_menu == "credits":
			show_credits()
		elif _shot_menu == "settings":
			show_settings(false)
	if _shot_png != "":
		var pimg := Image.new()
		if pimg.load(_shot_png) == OK:
			ball_texture = ImageTexture.create_from_image(pimg)
			ball_tex_glow = _average_color(pimg)
			if player_mesh:
				apply_ball_color()
			_update_ball_preview()
			_update_texture_label()
	if args.has("--selftest"):
		_run_selftest()
	if args.has("--endtest"):
		current_level = total_levels - 1
		complete_level()
		transition_timer = 1.0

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
	# tone mapping + HDR glow (bloom) so emissive surfaces light the scene
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.2
	env.glow_hdr_scale = 1.5
	env.glow_hdr_luminance_cap = 6.0
	# subtle depth fog for atmosphere
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.11, 0.18)
	env.fog_light_energy = 0.8
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	# gentle grade
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	we.environment = env
	add_child(we)
	game_env = env

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.97, 0.92)
	add_child(sun)

func setup_ui():
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer

	# full-screen post-process vignette (above the 3D view, below the UI layer)
	var vig_shader: Shader = load("res://shaders/vignette.gdshader")
	if vig_shader:
		var post := CanvasLayer.new()
		post.layer = 0
		add_child(post)
		var vig := ColorRect.new()
		vig.set_anchors_preset(Control.PRESET_FULL_RECT)
		vig.color = Color(1, 1, 1, 1)
		vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vig_mat := ShaderMaterial.new()
		vig_mat.shader = vig_shader
		vig.material = vig_mat
		post.add_child(vig)
		post_mat = vig_mat

	# load the death font + sfx if present (original OFL font & synthesized sound)
	if ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		souls_font = load("res://assets/fonts/Cinzel.ttf")
	if ResourceLoader.exists("res://assets/fonts/Silkscreen.ttf"):
		pixel_font = load("res://assets/fonts/Silkscreen.ttf")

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
	layer.add_child(death_sfx)

	# WIN overlay
	win_overlay = ColorRect.new()
	win_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_overlay.color = Color(0, 0, 0, 0)
	win_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(win_overlay)

	# "YOU WIN" title (orange, souls-style serif)
	win_label = Label.new()
	win_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_label.offset_top = -60
	win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	win_label.add_theme_font_size_override("font_size", 110)
	win_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.08))
	win_label.add_theme_constant_override("outline_size", 10)
	win_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	win_label.text = "YOU WIN"
	win_label.visible = false
	win_label.modulate = Color(1, 1, 1, 0)
	if souls_font:
		win_label.add_theme_font_override("font", souls_font)
	layer.add_child(win_label)

	win_sub_label = Label.new()
	win_sub_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_sub_label.offset_top = 90
	win_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	win_sub_label.add_theme_font_size_override("font_size", 30)
	win_sub_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	win_sub_label.add_theme_constant_override("outline_size", 6)
	win_sub_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	win_sub_label.text = ""
	win_sub_label.visible = false
	win_sub_label.modulate = Color(1, 1, 1, 0)
	if souls_font:
		win_sub_label.add_theme_font_override("font", souls_font)
	layer.add_child(win_sub_label)

	hud = Label.new()
	hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color.WHITE)
	if pixel_font:
		hud.add_theme_font_override("font", pixel_font)
	hud.add_theme_constant_override("outline_size", 6)
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	layer.add_child(hud)

	center_msg = Label.new()
	center_msg.set_anchors_preset(Control.PRESET_CENTER)
	center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg.add_theme_font_size_override("font_size", 40)
	center_msg.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	if pixel_font:
		center_msg.add_theme_font_override("font", pixel_font)
	layer.add_child(center_msg)

	debug_label = Label.new()
	debug_label.position = Vector2(24, 120)
	debug_label.add_theme_font_size_override("font_size", 16)
	debug_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	debug_label.visible = false
	if pixel_font:
		debug_label.add_theme_font_override("font", pixel_font)
	layer.add_child(debug_label)

	# ---- bottom-left controls panel ----
	controls_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.72)
	sb.border_color = Color(1, 1, 1, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	controls_panel.add_theme_stylebox_override("panel", sb)
	var cl := Label.new()
	cl.text = "CONTROLS & ABILITIES\n\nWASD / Arrows   Move\nSpace           Jump  (x2 = double jump)\nShift           Dash boost\nRight-drag      Orbit camera\nMouse wheel     Zoom\nF11             Fullscreen\nK               Hide / show this panel\nY               Debug menu   (P = skip)"
	cl.add_theme_font_size_override("font_size", 16)
	cl.add_theme_color_override("font_color", Color(0.93, 0.95, 1.0))
	cl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	cl.add_theme_constant_override("shadow_offset_y", 1)
	if pixel_font:
		cl.add_theme_font_override("font", pixel_font)
	controls_panel.add_child(cl)
	layer.add_child(controls_panel)

	# ---- menu / stats / customization screens ----
	build_main_menu()
	build_stats_screen()
	build_customization_screen()
	build_credits_screen()
	build_settings_screen()
	build_pause_screen()

# ------------------------------------------------------------------ loop

func _process(delta: float):
	update_hud()
	if paused:
		_update_pause_info()
	else:
		_animate_portal(delta)
	if current_state == GameState.CREDITS:
		_update_credits(delta)
	# optional screenshot mode: run with  -- --shot
	if _shot_frames >= 0:
		_shot_frames += 1
		if _dieshot and _shot_frames == 20:
			kill_player("debug")
		if _shot_pause and _shot_frames == 20:
			pause_game()
		if _shot_portal and _shot_frames == 20 and player and exit_node:
			set_exit_open(_shot_portal_open)
			camera_distance = 8.0
		if _shot_portal and _shot_frames >= 20 and player and exit_node:
			player.position = exit_node.position + Vector3(0.0, 0.0, -3.6)
			player.velocity = Vector3.ZERO
		if _winshot and _shot_frames == 20:
			if _winshot_final:
				current_level = total_levels - 1
				if _shot_end:
					stat_levels.clear()
					for i in range(9):
						stat_levels.append({"num": i + 1, "name": "Chamber %d" % (i + 1), "deaths": i % 3, "jumps": 6 + i, "shifts": i, "time": 9.5 + i * 3.25})
					stat_deaths = 2
					stat_jumps = 61
					stat_shifts = 19
					stat_total_time = 165.0
			complete_level()
			win_fade = 1.0
			if _shot_end:
				transition_timer = 0.0
		if _shot_frames == 110:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var shot_path := "/tmp/floor_shot_%d.png" % (current_level + 1)
			if _shot_menu != "":
				shot_path = "/tmp/menu_shot_%s.png" % _shot_menu
			elif _shot_end:
				shot_path = "/tmp/end_shot.png"
			elif _shot_pause:
				shot_path = "/tmp/pause_shot.png"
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
			win_fade = min(1.0, win_fade + delta / 1.1)
			if win_overlay:
				win_overlay.color = Color(0, 0, 0, 0.55 * win_fade)
			if win_label:
				win_label.modulate = Color(1, 1, 1, win_fade)
			if win_sub_label:
				win_sub_label.modulate = Color(1, 1, 1, max(0.0, (win_fade - 0.35) / 0.65))
			transition_timer -= delta
			if transition_timer <= 0:
				if game_finished:
					print("=== CONGRATULATIONS - ALL CHAMBERS CLEARED ===")
					hide_win_screen()
					show_stats_screen(true)
					return
				hide_win_screen()
				advance_level()

func _physics_process(delta: float):
	if current_state != GameState.PLAYING or paused:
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

# input: RMB (hold) = orbit camera, wheel = zoom
func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F12:
			toggle_pause()
			return
		if event.physical_keycode == KEY_F11:
			toggle_fullscreen()
			return
		if event.physical_keycode == KEY_ESCAPE:
			if settings_root and settings_root.visible:
				close_settings()
				return
			if paused:
				resume_game()
				return
			if current_state == GameState.STATS or current_state == GameState.CUSTOMIZATION or current_state == GameState.CREDITS:
				show_main_menu()
				return
			if current_state == GameState.PLAYING:
				pause_game()
				return
	if paused:
		return
	if current_state != GameState.PLAYING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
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

func toggle_fullscreen():
	if DisplayServer.get_name() == "headless":
		return
	var w := get_window()
	if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED
	else:
		w.mode = Window.MODE_FULLSCREEN

func skip_level():
	current_level = (current_level + 1) % total_levels
	print("[debug] skipping to chamber ", current_level + 1)
	load_level(current_level)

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
	# can the player move from the actual spawn?
	var sp0: Vector3 = player.position
	for i in range(6):
		await get_tree().physics_frame
	var settle := player.position
	Input.action_press("move_forward")
	for i in range(40):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var moved: float = Vector2(player.position.x - settle.x, player.position.z - settle.z).length()
	print("[test] spawn=%s move-from-spawn=%.2f m (expect > 1)" % [str(sp0.snapped(Vector3(0.1, 0.1, 0.1))), moved])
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
		player.position = bp.position + pn * 3.0
		player.velocity = -pn * 8.0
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

	# ---- jump & double jump
	if Input.is_action_just_pressed("jump"):
		if on_floor:
			player.velocity.y = JUMP_VELOCITY
			jumps_used = 1
			lv_jumps += 1
			stat_jumps += 1
		elif jumps_used < MAX_JUMPS:
			player.velocity.y = max(player.velocity.y, DOUBLE_JUMP_VELOCITY)
			jumps_used += 1
			lv_jumps += 1
			stat_jumps += 1

	# ---- dash (Shift): boost in the direction the player is already moving
	dash_cooldown = max(0.0, dash_cooldown - delta)
	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0:
		var md := Vector3(player.velocity.x, 0.0, player.velocity.z)
		if md.length() < 0.5:
			md = Vector3(dir.x, 0.0, dir.z)          # no real momentum -> use input
		if md.length() < 0.05:
			md = Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))  # standing still -> camera facing
		md = md.normalized()
		player.velocity.x = md.x * DASH_SPEED
		player.velocity.z = md.z * DASH_SPEED
		dash_cooldown = DASH_COOLDOWN
		lv_shifts += 1
		stat_shifts += 1

	was_on_floor = on_floor

	# ---- move
	player.move_and_slide()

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
			# bounce away from whatever face was hit (top -> up, underside -> down, sides -> out),
			# so the player never gets wedged under a pad
			var bn := nrm
			if bn.length() < 0.1:
				bn = obj.get_meta("normal", Vector3.UP)
			player.velocity = bn.normalized() * BOUNCE_PAD_SPEED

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
					set_exit_open(true)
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
	var winning := current_state == GameState.LEVEL_COMPLETE
	var in_menu := current_state == GameState.MENU or current_state == GameState.STATS or current_state == GameState.CUSTOMIZATION or current_state == GameState.CREDITS or paused
	hud.visible = not dying and not winning and not in_menu
	var status := ""
	match current_state:
		GameState.GAME_OVER: status = "  <DEAD>"
		GameState.LEVEL_COMPLETE: status = "  <COMPLETE>"
	var climb_txt := "CLIMBING" if climbing else "        "
	var jumps_left: int = max(0, MAX_JUMPS - jumps_used)
	var dash_txt := "DASH" if dash_cooldown > 0.0 else "    "
	hud.text = "CHAMBER %d/%d  -  %s    TIME %.1fs    BUTTONS %d/%d    DEATHS %d    STAMINA %3d%%    JUMPS %d    %s%s%s" % [
		current_level + 1, total_levels, level_name.to_upper(), level_time,
		buttons_pressed, buttons_needed, stat_deaths, int(stamina), jumps_left, climb_txt, dash_txt, status
	]
	if controls_panel:
		controls_panel.visible = show_help and not dying and not winning and not in_menu
		if controls_panel.visible:
			controls_panel.position = Vector2(24, get_viewport().get_visible_rect().size.y - controls_panel.size.y - 24)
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
		if message != "" and not dying and not in_menu:
			center_msg.text = message
			center_msg.visible = true
		else:
			center_msg.visible = false

# ------------------------------------------------------------------ flow

func kill_player(reason: String):
	if dead:
		return
	dead = true
	stat_deaths += 1
	lv_deaths += 1
	save_game()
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
	set_exit_open(false)
	current_state = GameState.PLAYING

func complete_level():
	print("Level ", current_level + 1, " complete in ", snapped(level_time, 0.1), "s!")
	message = ""
	# record this level's statistics (once)
	if not _level_recorded:
		_level_recorded = true
		stat_total_time += level_time
		stat_levels.append({
			"num": current_level + 1,
			"name": level_name,
			"deaths": lv_deaths,
			"jumps": lv_jumps,
			"shifts": lv_shifts,
			"time": level_time,
		})
		save_game()
	game_finished = (current_level + 1 >= total_levels)
	win_fade = 0.0
	if win_label:
		win_label.text = "YOU WIN"
		win_label.visible = true
		win_label.modulate = Color(1, 1, 1, 0)
	if win_sub_label:
		if game_finished:
			win_sub_label.text = "CONGRATULATIONS\nYou escaped every chamber.\nTotal time: %s" % fmt_time(stat_total_time)
		else:
			win_sub_label.text = "Chamber %d of %d cleared\nTime: %s" % [current_level + 1, total_levels, fmt_time(level_time)]
		win_sub_label.visible = true
		win_sub_label.modulate = Color(1, 1, 1, 0)
	current_state = GameState.LEVEL_COMPLETE
	if game_finished:
		transition_timer = 3.2     # read the ending, then show the statistics screen
	else:
		transition_timer = 2.0

func hide_win_screen():
	win_fade = 0.0
	for l in [win_label, win_sub_label]:
		if l:
			l.visible = false
			l.modulate = Color(1, 1, 1, 0)
	if win_overlay:
		win_overlay.color = Color(0, 0, 0, 0)

func advance_level():
	message = ""
	current_level += 1
	if current_level >= total_levels:
		print("=== YOU ESCAPED ALL CHAMBERS ===")
		current_level = 0
	load_level(current_level)

# ------------------------------------------------------------------ menus & persistence

func load_save():
	ball_color = Color(0.20, 0.55, 1.00)
	ball_texture = null
	ball_tex_glow = Color(1.0, 1.0, 1.0)
	stat_deaths = 0
	stat_jumps = 0
	stat_shifts = 0
	stat_total_time = 0.0
	stat_levels = []
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		ball_color = Color(
			cf.get_value("player", "r", ball_color.r),
			cf.get_value("player", "g", ball_color.g),
			cf.get_value("player", "b", ball_color.b))
		stat_deaths = int(cf.get_value("stats", "deaths", 0))
		stat_jumps = int(cf.get_value("stats", "jumps", 0))
		stat_shifts = int(cf.get_value("stats", "shifts", 0))
		stat_total_time = float(cf.get_value("stats", "total_time", 0.0))
		var lv = cf.get_value("stats", "levels", [])
		if lv is Array:
			stat_levels = lv
		set_grayscale = bool(cf.get_value("settings", "grayscale", false))
		set_bloom = int(cf.get_value("settings", "bloom", 0))
		set_fog = bool(cf.get_value("settings", "fog", true))
		set_grade = bool(cf.get_value("settings", "grade", true))
		set_vignette = bool(cf.get_value("settings", "vignette", true))
		set_surface = int(cf.get_value("settings", "surface", 0))
		if cf.get_value("settings", "acid", false):
			set_surface = 1
	_load_ball_texture()

func _load_ball_texture():
	ball_texture = null
	if not FileAccess.file_exists(USER_TEX_PATH):
		return
	var img := Image.new()
	if img.load(USER_TEX_PATH) != OK:
		return
	ball_texture = ImageTexture.create_from_image(img)
	ball_tex_glow = _average_color(img)

func save_game():
	if _no_save:
		return
	var cf := ConfigFile.new()
	cf.set_value("player", "r", ball_color.r)
	cf.set_value("player", "g", ball_color.g)
	cf.set_value("player", "b", ball_color.b)
	cf.set_value("stats", "deaths", stat_deaths)
	cf.set_value("stats", "jumps", stat_jumps)
	cf.set_value("stats", "shifts", stat_shifts)
	cf.set_value("stats", "total_time", stat_total_time)
	cf.set_value("stats", "levels", stat_levels)
	cf.set_value("settings", "grayscale", set_grayscale)
	cf.set_value("settings", "bloom", set_bloom)
	cf.set_value("settings", "fog", set_fog)
	cf.set_value("settings", "grade", set_grade)
	cf.set_value("settings", "vignette", set_vignette)
	cf.set_value("settings", "surface", set_surface)
	cf.save(SAVE_PATH)

func _apply_settings():
	if game_env:
		if set_bloom == 2:
			game_env.glow_enabled = false
		elif set_bloom == 1:
			game_env.glow_enabled = true
			game_env.glow_intensity = 0.30
			game_env.glow_bloom = 0.02
		else:
			game_env.glow_enabled = true
			game_env.glow_intensity = 0.50
			game_env.glow_bloom = 0.05
		game_env.fog_enabled = set_fog
		game_env.adjustment_enabled = set_grade
	if post_mat:
		post_mat.set_shader_parameter("grayscale", 1.0 if set_grayscale else 0.0)
		post_mat.set_shader_parameter("vignette_strength", 0.5 if set_vignette else 0.0)
	_apply_lava_theme()

func _apply_lava_theme():
	# Surface look: 0 = lava (orange), 1 = acid (green), 2 = water (blue waves).
	if lava_mat:
		match set_surface:
			1:  # acid
				lava_mat.set_shader_parameter("wave_mode", 0.0)
				lava_mat.set_shader_parameter("emission_boost", 0.35)
				lava_mat.set_shader_parameter("col_dark", Color(0.02, 0.14, 0.02))
				lava_mat.set_shader_parameter("col_red", Color(0.06, 0.42, 0.07))
				lava_mat.set_shader_parameter("col_orange", Color(0.28, 0.86, 0.12))
				lava_mat.set_shader_parameter("col_yellow", Color(0.78, 1.0, 0.35))
			2:  # water (Minecraft-style blocky blue)
				lava_mat.set_shader_parameter("wave_mode", 1.0)
				lava_mat.set_shader_parameter("water_scale", 5.0)
				lava_mat.set_shader_parameter("water_speed", 1.0)
				lava_mat.set_shader_parameter("col_dark", Color(0.10, 0.26, 0.66))
				lava_mat.set_shader_parameter("col_red", Color(0.24, 0.46, 0.89))
				lava_mat.set_shader_parameter("col_orange", Color(0.42, 0.64, 0.98))
				lava_mat.set_shader_parameter("col_yellow", Color(0.78, 0.92, 1.0))
			_:  # lava
				lava_mat.set_shader_parameter("wave_mode", 0.0)
				lava_mat.set_shader_parameter("emission_boost", 0.35)
				lava_mat.set_shader_parameter("col_dark", Color(0.28, 0.04, 0.0))
				lava_mat.set_shader_parameter("col_red", Color(0.72, 0.12, 0.02))
				lava_mat.set_shader_parameter("col_orange", Color(1.0, 0.42, 0.05))
				lava_mat.set_shader_parameter("col_yellow", Color(1.0, 0.82, 0.26))
	if lava_pops:
		lava_pops.emitting = (set_surface != 2)   # water has no pop particles
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		if set_surface == 1:
			grad.colors = PackedColorArray([
				Color(1.6, 2.4, 0.9, 1.0),
				Color(0.5, 1.7, 0.35, 0.9),
				Color(0.05, 0.4, 0.05, 0.0),
			])
		else:
			grad.colors = PackedColorArray([
				Color(2.4, 1.5, 0.55, 1.0),
				Color(1.7, 0.5, 0.10, 0.9),
				Color(0.5, 0.06, 0.0, 0.0),
			])
		lava_pops.color_ramp = grad
	if lava_glow_light:
		match set_surface:
			1:
				lava_glow_light.light_color = Color(0.30, 1.0, 0.25)
			2:
				lava_glow_light.light_color = Color(0.25, 0.60, 1.0)
			_:
				lava_glow_light.light_color = Color(1.0, 0.35, 0.08)

func apply_ball_color():
	if player_mesh and player_mesh.material_override is StandardMaterial3D:
		_apply_ball_material(player_mesh.material_override)

func _make_ball_mat() -> StandardMaterial3D:
	var m := _tex_mat("ball", Vector3(3.0, 3.0, 3.0))
	m.emission_enabled = true
	return m

func _apply_ball_material(m: StandardMaterial3D):
	if ball_texture:
		# wrap the user's PNG around the sphere (SphereMesh UVs are equirectangular)
		m.albedo_texture = ball_texture
		m.albedo_color = Color.WHITE
		m.emission = ball_tex_glow
		m.emission_enabled = true
		m.emission_energy_multiplier = 0.45
	else:
		m.albedo_texture = _make_tex("ball")
		m.albedo_color = ball_color
		m.emission = ball_color
		m.emission_enabled = true
		m.emission_energy_multiplier = 0.7

func _average_color(img: Image) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return Color(1.0, 1.0, 1.0)
	var step := maxi(1, int(float(w) / 24.0))
	var total := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	for y in range(0, h, step):
		for x in range(0, w, step):
			total += img.get_pixel(x, y)
			count += 1
	if count == 0:
		return Color(1.0, 1.0, 1.0)
	return Color(total.r / count, total.g / count, total.b / count)

func reset_run_stats():
	stat_deaths = 0
	stat_jumps = 0
	stat_shifts = 0
	stat_total_time = 0.0
	stat_levels = []
	lv_deaths = 0
	lv_jumps = 0
	lv_shifts = 0
	save_game()

func start_new_game():
	reset_run_stats()
	paused = false
	current_state = GameState.PLAYING
	hide_all_menus()
	current_level = 0
	load_level(0)

func quit_game():
	get_tree().quit()

func hide_all_menus():
	if menu_root:
		menu_root.visible = false
	if stats_root:
		stats_root.visible = false
	if custom_root:
		custom_root.visible = false
	if credits_root:
		credits_root.visible = false
	if settings_root:
		settings_root.visible = false
	if pause_root:
		pause_root.visible = false

func show_main_menu():
	paused = false
	current_state = GameState.MENU
	hide_all_menus()
	if menu_root:
		menu_root.visible = true
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_msg:
		center_msg.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if menu_first_button and menu_first_button.is_inside_tree():
		menu_first_button.grab_focus()

func show_customization():
	current_state = GameState.CUSTOMIZATION
	_sync_custom_widgets()
	hide_all_menus()
	if custom_root:
		custom_root.visible = true
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_msg:
		center_msg.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_credits():
	current_state = GameState.CREDITS
	hide_all_menus()
	if credits_root:
		credits_root.visible = true
	_credits_started = false
	_credits_time = 0.0
	_credits_speed = 0.0
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_msg:
		center_msg.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_stats_screen(is_end: bool):
	_stats_is_end = is_end
	current_state = GameState.STATS
	refresh_stats()
	hide_all_menus()
	if stats_root:
		stats_root.visible = true
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_msg:
		center_msg.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if stats_back_btn:
		stats_back_btn.visible = not is_end
	if stats_again_btn:
		stats_again_btn.visible = is_end
	if stats_menu_btn:
		stats_menu_btn.visible = is_end
	if stats_quit_btn:
		stats_quit_btn.visible = is_end

func refresh_stats():
	if stats_overall_label == null:
		return
	stats_overall_label.text = "OVERALL        Deaths: %d        Jumps: %d        Shifts: %d        Total time: %s" % [
		stat_deaths, stat_jumps, stat_shifts, fmt_time(stat_total_time)]
	if grade_label:
		var completed := stat_levels.size() >= total_levels
		grade_label.visible = completed
		if completed:
			var g := compute_grade()
			grade_label.text = "RANK:  %s" % g
			grade_label.add_theme_color_override("font_color", grade_color(g))
	for c in stats_grid.get_children():
		stats_grid.remove_child(c)
		c.queue_free()
	_grid_cell("LEVEL", Color(1.0, 0.75, 0.3), true)
	_grid_cell("DEATHS", Color(1.0, 0.75, 0.3), true)
	_grid_cell("JUMPS", Color(1.0, 0.75, 0.3), true)
	_grid_cell("SHIFTS", Color(1.0, 0.75, 0.3), true)
	_grid_cell("TIME", Color(1.0, 0.75, 0.3), true)
	if stat_levels.is_empty():
		for i in range(5):
			_grid_cell("-" if i == 0 else "0", Color(0.72, 0.74, 0.82), false)
	else:
		for row in stat_levels:
			_grid_cell("%d. %s" % [int(row.get("num", 0)), str(row.get("name", ""))], Color(0.93, 0.95, 1.0), false)
			_grid_cell(str(int(row.get("deaths", 0))), Color(0.93, 0.95, 1.0), false)
			_grid_cell(str(int(row.get("jumps", 0))), Color(0.93, 0.95, 1.0), false)
			_grid_cell(str(int(row.get("shifts", 0))), Color(0.93, 0.95, 1.0), false)
			_grid_cell(fmt_time(float(row.get("time", 0.0))), Color(0.93, 0.95, 1.0), false)

# Rank from total completion time and deaths; a sub-3-minute clear is always S+.
func compute_grade() -> String:
	if stat_total_time < GRADE_S_PLUS_TIME:
		return "S+"
	var score: float = stat_total_time + float(stat_deaths) * GRADE_DEATH_PENALTY
	if score < 240.0:
		return "A"
	elif score < 300.0:
		return "B"
	elif score < 360.0:
		return "C"
	elif score < 420.0:
		return "D"
	return "F"

func grade_color(g: String) -> Color:
	match g:
		"S+":
			return Color(1.0, 0.85, 0.20)
		"A":
			return Color(0.40, 1.0, 0.45)
		"B":
			return Color(0.40, 0.80, 1.0)
		"C":
			return Color(0.95, 0.90, 0.40)
		"D":
			return Color(1.0, 0.60, 0.25)
		_:
			return Color(1.0, 0.30, 0.25)

func _grid_cell(text: String, col: Color, header: bool):
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", 18 if header else 16)
	if pixel_font:
		l.add_theme_font_override("font", pixel_font)
	stats_grid.add_child(l)

func _sync_custom_widgets():
	var r := int(round(ball_color.r * 255.0))
	var g := int(round(ball_color.g * 255.0))
	var b := int(round(ball_color.b * 255.0))
	for pair in [["r", r], ["g", g], ["b", b]]:
		var which: String = pair[0]
		var val: int = pair[1]
		if custom_sliders.has(which):
			custom_sliders[which].set_value_no_signal(val)
		if custom_value_labels.has(which):
			custom_value_labels[which].text = str(val)
	_update_ball_preview()
	_update_texture_label()

func _on_color_changed(value: float, which: String):
	var r := ball_color.r
	var g := ball_color.g
	var b := ball_color.b
	match which:
		"r": r = value / 255.0
		"g": g = value / 255.0
		"b": b = value / 255.0
	ball_color = Color(r, g, b)
	_update_ball_preview()
	if custom_value_labels.has(which):
		custom_value_labels[which].text = str(int(round(value)))
	apply_ball_color()
	save_game()

# ---- ball PNG texture

func _solid_tex(c: Color) -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)

func _update_ball_preview():
	if custom_preview == null:
		return
	if ball_texture:
		custom_preview.texture = ball_texture
	else:
		custom_preview.texture = _solid_tex(ball_color)

func _update_texture_label():
	if texture_label == null:
		return
	if ball_texture:
		texture_label.text = "Custom PNG applied (wraps around the ball)"
		texture_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
	else:
		texture_label.text = "No custom texture - using the RGB colour"
		texture_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.8))

func _open_png_picker():
	if OS.has_feature("web"):
		_open_web_png_picker()
	elif png_dialog:
		png_dialog.popup_centered_ratio(0.7)

func _on_png_selected(path: String):
	var img := Image.new()
	if img.load(path) != OK:
		return
	_set_ball_from_image(img)

func _set_ball_from_image(img: Image):
	if img == null or img.get_width() == 0 or img.get_height() == 0:
		return
	ball_texture = ImageTexture.create_from_image(img)
	ball_tex_glow = _average_color(img)
	if not _no_save:
		img.save_png(USER_TEX_PATH)
	apply_ball_color()
	_update_ball_preview()
	_update_texture_label()
	save_game()

func _clear_ball_texture():
	ball_texture = null
	ball_tex_glow = Color(1.0, 1.0, 1.0)
	if not _no_save and FileAccess.file_exists(USER_TEX_PATH):
		DirAccess.remove_absolute(USER_TEX_PATH)
	apply_ball_color()
	_update_ball_preview()
	_update_texture_label()
	save_game()

# Web build: use a hidden HTML <input type=file> so the player can pick a PNG from disk.
func _open_web_png_picker():
	if not Engine.has_singleton("JavaScriptBridge"):
		return
	var jb := Engine.get_singleton("JavaScriptBridge")
	var cb = jb.create_callback(_on_web_png_callback)
	_web_png_callback = cb
	var window = jb.get_interface("window")
	window.godotPngSelected = cb
	jb.eval("""
(function () {
  var id = 'godot_png_input';
  var input = document.getElementById(id);
  if (!input) {
    input = document.createElement('input');
    input.type = 'file';
    input.accept = 'image/png';
    input.id = id;
    input.style.display = 'none';
    document.body.appendChild(input);
    input.addEventListener('change', function () {
      var f = input.files && input.files[0];
      if (!f) { return; }
      var reader = new FileReader();
      reader.onload = function (e) { window.godotPngSelected(e.target.result); };
      reader.readAsDataURL(f);
      input.value = '';
    });
  }
  input.click();
})();
""")

func _on_web_png_callback(args):
	if args.size() < 1:
		return
	var data_url: String = str(args[0])
	var comma := data_url.find(",")
	if comma < 0:
		return
	var bytes := Marshalls.base64_to_raw(data_url.substr(comma + 1))
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return
	_set_ball_from_image(img)

# ---- menu widgets

func _menu_stylebox(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _style_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 56)
	b.focus_mode = Control.FOCUS_ALL
	if pixel_font:
		b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.32))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.78, 0.32))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.62, 0.2))
	b.add_theme_stylebox_override("normal", _menu_stylebox(Color(0.10, 0.11, 0.15, 0.92), Color(1.0, 0.55, 0.12, 0.75)))
	b.add_theme_stylebox_override("hover", _menu_stylebox(Color(0.20, 0.14, 0.08, 0.96), Color(1.0, 0.78, 0.32, 1.0)))
	b.add_theme_stylebox_override("pressed", _menu_stylebox(Color(0.30, 0.16, 0.06, 0.98), Color(1.0, 0.62, 0.2, 1.0)))
	b.add_theme_stylebox_override("focus", _menu_stylebox(Color(0.20, 0.14, 0.08, 0.96), Color(1.0, 0.78, 0.32, 1.0)))
	b.add_theme_stylebox_override("disabled", _menu_stylebox(Color(0.10, 0.11, 0.15, 0.92), Color(1.0, 0.55, 0.12, 0.4)))
	return b

func _make_label(text: String, size: int, color: Color, use_souls: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if use_souls and souls_font:
		l.add_theme_font_override("font", souls_font)
	elif pixel_font:
		l.add_theme_font_override("font", pixel_font)
	return l

func build_main_menu():
	menu_root = Control.new()
	menu_root.name = "MainMenu"
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_root.visible = false
	ui_layer.add_child(menu_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.05, 0.97)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var title := _make_label("THE FLOOR IS LAVA", 72, Color(1.0, 0.5, 0.08), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	vb.add_child(title)

	var sub := _make_label("a rising-lava platformer", 18, Color(0.75, 0.78, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vb.add_child(spacer)

	var b_start := _style_button("START")
	b_start.pressed.connect(start_new_game)
	vb.add_child(b_start)
	menu_first_button = b_start

	var b_stats := _style_button("STATS")
	b_stats.pressed.connect(func(): show_stats_screen(false))
	vb.add_child(b_stats)

	var b_cust := _style_button("CUSTOMIZATION")
	b_cust.pressed.connect(show_customization)
	vb.add_child(b_cust)

	var b_settings := _style_button("SETTINGS")
	b_settings.pressed.connect(func(): show_settings(false))
	vb.add_child(b_settings)

	var b_credits := _style_button("CREDITS")
	b_credits.pressed.connect(show_credits)
	vb.add_child(b_credits)

	var b_end := _style_button("END")
	b_end.pressed.connect(quit_game)
	vb.add_child(b_end)

	var ver := _make_label("v1.0   -   mouse, or arrow keys + Enter", 14, Color(0.5, 0.52, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.offset_top = -40
	ver.offset_bottom = -16
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(ver)

func build_stats_screen():
	stats_root = Control.new()
	stats_root.name = "StatsScreen"
	stats_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	stats_root.visible = false
	ui_layer.add_child(stats_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.05, 0.97)
	stats_root.add_child(bg)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 80
	vb.offset_right = -80
	vb.offset_top = 28
	vb.offset_bottom = -22
	vb.add_theme_constant_override("separation", 14)
	stats_root.add_child(vb)

	var title := _make_label("STATISTICS", 48, Color(1.0, 0.5, 0.08), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	grade_label = _make_label("", 42, Color(1.0, 0.85, 0.20), true)
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_label.add_theme_constant_override("outline_size", 8)
	grade_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	grade_label.visible = false
	vb.add_child(grade_label)

	stats_overall_label = _make_label("", 20, Color(0.95, 0.93, 0.85))
	stats_overall_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(stats_overall_label)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _menu_stylebox(Color(0.05, 0.05, 0.08, 1.0), Color(1, 1, 1, 0.15)))
	vb.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	stats_grid = GridContainer.new()
	stats_grid.columns = 5
	stats_grid.add_theme_constant_override("h_separation", 44)
	stats_grid.add_theme_constant_override("v_separation", 4)
	margin.add_child(stats_grid)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)

	stats_back_btn = _style_button("BACK")
	stats_back_btn.pressed.connect(show_main_menu)
	hb.add_child(stats_back_btn)

	stats_again_btn = _style_button("PLAY AGAIN")
	stats_again_btn.pressed.connect(start_new_game)
	hb.add_child(stats_again_btn)

	stats_menu_btn = _style_button("MAIN MENU")
	stats_menu_btn.pressed.connect(show_main_menu)
	hb.add_child(stats_menu_btn)

	stats_quit_btn = _style_button("END")
	stats_quit_btn.pressed.connect(quit_game)
	hb.add_child(stats_quit_btn)

func build_customization_screen():
	custom_root = Control.new()
	custom_root.name = "CustomScreen"
	custom_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	custom_root.visible = false
	ui_layer.add_child(custom_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.05, 0.97)
	custom_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	custom_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var title := _make_label("CUSTOMIZATION", 56, Color(1.0, 0.5, 0.08), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := _make_label("Choose your ball colour (R / G / B)", 18, Color(0.75, 0.78, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var pv_center := CenterContainer.new()
	vb.add_child(pv_center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _menu_stylebox(Color(0.08, 0.08, 0.11, 1.0), Color(1, 1, 1, 0.22)))
	pv_center.add_child(frame)
	custom_preview = TextureRect.new()
	custom_preview.custom_minimum_size = Vector2(160, 160)
	custom_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	custom_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_preview.texture = _solid_tex(ball_color)
	frame.add_child(custom_preview)

	for spec in [["r", "RED"], ["g", "GREEN"], ["b", "BLUE"]]:
		var which: String = spec[0]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		vb.add_child(hb)
		var lab := _make_label(spec[1], 20, Color(0.95, 0.93, 0.85))
		lab.custom_minimum_size = Vector2(90, 0)
		hb.add_child(lab)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 255
		sl.step = 1
		sl.custom_minimum_size = Vector2(340, 28)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.value_changed.connect(_on_color_changed.bind(which))
		hb.add_child(sl)
		custom_sliders[which] = sl
		var vl := _make_label("0", 20, Color(0.9, 0.9, 0.95))
		vl.custom_minimum_size = Vector2(56, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(vl)
		custom_value_labels[which] = vl

	# ---- custom PNG texture for the ball ----
	var tex_title := _make_label("BALL TEXTURE (PNG)", 18, Color(0.75, 0.78, 0.9))
	tex_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tex_title)

	var tex_row := HBoxContainer.new()
	tex_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tex_row.add_theme_constant_override("separation", 12)
	vb.add_child(tex_row)

	var choose_btn := _style_button("CHOOSE PNG...")
	choose_btn.custom_minimum_size = Vector2(250, 50)
	choose_btn.add_theme_font_size_override("font_size", 18)
	choose_btn.pressed.connect(_open_png_picker)
	tex_row.add_child(choose_btn)

	var clear_btn := _style_button("CLEAR")
	clear_btn.custom_minimum_size = Vector2(150, 50)
	clear_btn.add_theme_font_size_override("font_size", 18)
	clear_btn.pressed.connect(_clear_ball_texture)
	tex_row.add_child(clear_btn)

	texture_label = _make_label("", 16, Color(0.7, 0.72, 0.8))
	texture_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(texture_label)

	png_dialog = FileDialog.new()
	png_dialog.title = "Choose a PNG for your ball"
	png_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	png_dialog.access = FileDialog.ACCESS_FILESYSTEM
	png_dialog.filters = PackedStringArray(["*.png ; PNG Images"])
	png_dialog.file_selected.connect(_on_png_selected)
	ui_layer.add_child(png_dialog)

	var bc := CenterContainer.new()
	vb.add_child(bc)
	var back := _style_button("BACK")
	back.pressed.connect(show_main_menu)
	bc.add_child(back)

# ------------------------------------------------------------------ credits

func build_credits_screen():
	credits_root = Control.new()
	credits_root.name = "CreditsScreen"
	credits_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_root.mouse_filter = Control.MOUSE_FILTER_STOP
	credits_root.visible = false
	ui_layer.add_child(credits_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.015, 0.025, 1.0)
	credits_root.add_child(bg)

	credits_clip = Control.new()
	credits_clip.name = "Clip"
	credits_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_clip.clip_contents = true
	credits_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits_root.add_child(credits_clip)

	credits_vbox = VBoxContainer.new()
	credits_vbox.name = "CreditsScroll"
	credits_vbox.custom_minimum_size = Vector2(900, 0)
	credits_vbox.size = Vector2(900, 0)
	credits_vbox.add_theme_constant_override("separation", 6)
	credits_clip.add_child(credits_vbox)

	_credits_build_content()

	# fixed "return" controls in the top corners (clear of the centred scroll)
	var back := _style_button("BACK")
	back.custom_minimum_size = Vector2(150, 46)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(show_main_menu)
	back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -174.0
	back.offset_right = -24.0
	back.offset_top = 20.0
	back.offset_bottom = 66.0
	credits_root.add_child(back)

	var hint := _make_label("ESC to return", 14, Color(0.5, 0.52, 0.62))
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.position = Vector2(24, 30)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits_root.add_child(hint)

func _credit_line(text: String, size: int, color: Color, use_souls: bool, pad_after: float):
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if use_souls and souls_font:
		l.add_theme_font_override("font", souls_font)
	elif pixel_font:
		l.add_theme_font_override("font", pixel_font)
	l.add_theme_constant_override("outline_size", maxi(2, int(size / 12.0)))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	credits_vbox.add_child(l)
	if pad_after > 0.0:
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, pad_after)
		credits_vbox.add_child(sp)

func _credit_person(person_name: String, main_role: String, roles: Array):
	_credit_line(person_name, 46, Color(1.0, 0.58, 0.12), true, 6)
	_credit_line(main_role, 22, Color(0.88, 0.88, 0.92), false, 18)
	for r in roles:
		_credit_line(str(r), 17, Color(0.62, 0.64, 0.72), false, 6)
	# extra breathing room between people
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 34)
	credits_vbox.add_child(sp)

func _credits_build_content():
	_credit_line("RAYCOMPANYVILLALON", 40, Color(1.0, 0.55, 0.10), true, 10)
	_credit_line("PRESENTS", 16, Color(0.76, 0.73, 0.66), false, 34)
	_credit_line("THE FLOOR IS LAVA", 64, Color(0.95, 0.20, 0.08), true, 14)
	_credit_line("A 3D platforming survival game", 18, Color(0.80, 0.80, 0.86), false, 56)
	_credit_line("CREDITS", 30, Color(1.0, 0.85, 0.40), true, 44)

	_credit_line("BLAKE", 46, Color(1.0, 0.58, 0.12), true, 6)
	_credit_line("Texture & Visual Development", 22, Color(0.88, 0.88, 0.92), false, 18)
	for r in [
		"Texture Artist",
		"Environment Texture Designer",
		"Material Designer",
		"Surface Detail Artist",
		"3D Asset Texturer",
		"Terrain Texture Artist",
		"Visual Asset Designer",
		"Texture Quality Specialist",
		"Environmental Art Developer",
		"Visual Design Contributor",
	]:
		_credit_line(r, 17, Color(0.62, 0.64, 0.72), false, 6)
	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(0, 34)
	credits_vbox.add_child(sp1)

	_credit_line("THARUK", 46, Color(1.0, 0.58, 0.12), true, 6)
	_credit_line("Secondary Lead Development", 22, Color(0.88, 0.88, 0.92), false, 18)
	for r in [
		"Senior Developer",
		"Gameplay Systems Developer",
		"Game Mechanics Programmer",
		"Backend Developer",
		"Systems Programmer",
		"Game Feature Developer",
		"Technical Designer",
		"Performance Optimization Developer",
		"Texture Artist",
		"Development Contributor",
	]:
		_credit_line(r, 17, Color(0.62, 0.64, 0.72), false, 6)
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 34)
	credits_vbox.add_child(sp2)

	_credit_line("RAYMOND", 46, Color(1.0, 0.58, 0.12), true, 6)
	_credit_line("Main Development", 22, Color(0.88, 0.88, 0.92), false, 18)
	for r in [
		"Lead Developer",
		"Head Programmer",
		"Primary Game Developer",
		"Software Architect",
		"Core Systems Developer",
		"Main Gameplay Programmer",
		"Game Engine Developer",
		"Feature Implementation Lead",
		"Technical Director",
		"Project Development Lead",
	]:
		_credit_line(r, 17, Color(0.62, 0.64, 0.72), false, 6)
	var sp3 := Control.new()
	sp3.custom_minimum_size = Vector2(0, 44)
	credits_vbox.add_child(sp3)

	_credit_line("SPECIAL THANKS", 26, Color(1.0, 0.80, 0.35), true, 30)
	_credit_line("Everyone who playtested and gave feedback", 16, Color(0.78, 0.78, 0.84), false, 8)
	_credit_line("The Godot community", 16, Color(0.78, 0.78, 0.84), false, 44)

	_credit_line("BUILT WITH", 26, Color(1.0, 0.80, 0.35), true, 30)
	_credit_line("Godot Engine 4.7.2", 16, Color(0.78, 0.78, 0.84), false, 8)
	_credit_line("GDScript", 16, Color(0.78, 0.78, 0.84), false, 8)
	_credit_line("Silkscreen & Cinzel fonts (SIL OFL 1.1)", 16, Color(0.78, 0.78, 0.84), false, 8)
	_credit_line("All textures and audio generated procedurally - no copyrighted assets", 16, Color(0.78, 0.78, 0.84), false, 64)

	_credit_line("THANK YOU FOR PLAYING", 34, Color(1.0, 0.55, 0.10), true, 24)
	_credit_line("THE FLOOR IS LAVA", 52, Color(0.95, 0.20, 0.08), true, 20)
	_credit_line("RayCompanyVillalon", 18, Color(0.75, 0.75, 0.80), false, 80)

# ~2-minute cinematic scroll: speed is derived from the content height each time.
func _update_credits(delta: float):
	if credits_vbox == null or credits_clip == null:
		return
	if not _credits_started:
		_credits_started = true
		var vw: float = credits_clip.size.x
		var vh: float = credits_clip.size.y
		var content: float = credits_vbox.get_combined_minimum_size().y
		credits_vbox.size = Vector2(900.0, content)
		var start_y: float = vh + 40.0 - maxf(_credits_at, 0.0)
		credits_vbox.position = Vector2((vw - 900.0) * 0.5, start_y)
		_credits_speed = (vh + content + 80.0) / 120.0
		_credits_time = 0.0
	_credits_time += delta
	credits_vbox.position.y -= _credits_speed * delta
	if credits_vbox.position.y < -(credits_vbox.size.y + 80.0):
		show_main_menu()

# ------------------------------------------------------------------ settings & pause

func _setting_button(parent: Node, label: String, cb: Callable) -> Button:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var lab := _make_label(label, 20, Color(0.92, 0.92, 0.96))
	lab.custom_minimum_size = Vector2(260, 0)
	row.add_child(lab)
	var b := _style_button("")
	b.custom_minimum_size = Vector2(200, 50)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	row.add_child(b)
	return b

func build_settings_screen():
	settings_root = Control.new()
	settings_root.name = "SettingsScreen"
	settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_root.visible = false
	ui_layer.add_child(settings_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.05, 0.97)
	settings_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	var title := _make_label("SETTINGS", 56, Color(1.0, 0.5, 0.08), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := _make_label("Visual options", 16, Color(0.75, 0.78, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	vb.add_child(spacer)

	settings_buttons["grayscale"] = _setting_button(vb, "BLACK & WHITE", _toggle_grayscale)
	settings_buttons["bloom"] = _setting_button(vb, "BLOOM", _toggle_bloom)
	settings_buttons["fog"] = _setting_button(vb, "FOG", _toggle_fog)
	settings_buttons["grade"] = _setting_button(vb, "COLOUR GRADE", _toggle_grade)
	settings_buttons["vignette"] = _setting_button(vb, "VIGNETTE", _toggle_vignette)
	settings_buttons["surface"] = _setting_button(vb, "SURFACE", _cycle_surface)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 14)
	vb.add_child(spacer2)

	var bc := CenterContainer.new()
	vb.add_child(bc)
	var back := _style_button("BACK")
	back.custom_minimum_size = Vector2(220, 50)
	back.pressed.connect(close_settings)
	bc.add_child(back)

	_update_settings_labels()

func _update_settings_labels():
	if settings_buttons.has("grayscale"):
		settings_buttons["grayscale"].text = "ON" if set_grayscale else "OFF"
	if settings_buttons.has("bloom"):
		settings_buttons["bloom"].text = ["NORMAL", "LOW", "OFF"][set_bloom]
	if settings_buttons.has("fog"):
		settings_buttons["fog"].text = "ON" if set_fog else "OFF"
	if settings_buttons.has("grade"):
		settings_buttons["grade"].text = "ON" if set_grade else "OFF"
	if settings_buttons.has("vignette"):
		settings_buttons["vignette"].text = "ON" if set_vignette else "OFF"
	if settings_buttons.has("surface"):
		settings_buttons["surface"].text = ["LAVA", "ACID", "WATER"][set_surface]

func _settings_changed():
	_update_settings_labels()
	_apply_settings()
	save_game()

func _toggle_grayscale():
	set_grayscale = not set_grayscale
	_settings_changed()

func _toggle_bloom():
	set_bloom = (set_bloom + 1) % 3
	_settings_changed()

func _toggle_fog():
	set_fog = not set_fog
	_settings_changed()

func _toggle_grade():
	set_grade = not set_grade
	_settings_changed()

func _toggle_vignette():
	set_vignette = not set_vignette
	_settings_changed()

func _cycle_surface():
	set_surface = (set_surface + 1) % 3
	_settings_changed()

func show_settings(from_pause: bool):
	settings_from_pause = from_pause
	_update_settings_labels()
	hide_all_menus()
	if settings_root:
		settings_root.visible = true
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if center_msg:
		center_msg.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_settings():
	if settings_root:
		settings_root.visible = false
	if settings_from_pause:
		if pause_root:
			pause_root.visible = true
	else:
		show_main_menu()

func build_pause_screen():
	pause_root = Control.new()
	pause_root.name = "PauseScreen"
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_root.visible = false
	ui_layer.add_child(pause_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.04, 0.72)
	pause_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var title := _make_label("PAUSED", 64, Color(1.0, 0.5, 0.08), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	pause_info = _make_label("", 20, Color(0.90, 0.92, 0.98))
	pause_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(pause_info)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vb.add_child(spacer)

	var b_resume := _style_button("RESUME")
	b_resume.pressed.connect(resume_game)
	vb.add_child(b_resume)

	var b_settings := _style_button("SETTINGS")
	b_settings.pressed.connect(func(): show_settings(true))
	vb.add_child(b_settings)

	var b_menu := _style_button("MAIN MENU")
	b_menu.pressed.connect(_pause_to_menu)
	vb.add_child(b_menu)

	var hint := _make_label("F12 to resume", 14, Color(0.6, 0.62, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)

func toggle_pause():
	if paused:
		resume_game()
	elif current_state == GameState.PLAYING:
		pause_game()

func pause_game():
	paused = true
	if pause_root:
		pause_root.visible = true
	_set_particles_paused(true)
	_update_pause_info()
	if hud:
		hud.visible = false
	if controls_panel:
		controls_panel.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func resume_game():
	paused = false
	if pause_root:
		pause_root.visible = false
	if settings_root:
		settings_root.visible = false
	_set_particles_paused(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _set_particles_paused(p: bool):
	var stack: Array = [self]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is CPUParticles3D:
			n.speed_scale = 0.0 if p else 1.0
		for c in n.get_children():
			stack.append(c)

func _pause_to_menu():
	resume_game()
	show_main_menu()

func _update_pause_info():
	if pause_info == null:
		return
	pause_info.text = "Chamber %d/%d  -  %s\nTime %s     Buttons %d/%d     Deaths %d" % [
		current_level + 1, total_levels, level_name.to_upper(),
		fmt_time(level_time), buttons_pressed, buttons_needed, stat_deaths]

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

# ---- procedural pixel/plank textures (no external files) ----
var _tex_cache: Dictionary = {}

func _make_tex(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var n: int = 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y in range(n):
		for x in range(n):
			var c := Color(0.5, 0.5, 0.5)
			match kind:
				"grass":
					var g: float = 0.58 + rng.randf_range(-0.08, 0.08)
					c = Color(0.20, g, 0.15)
					if rng.randf() < 0.12:
						c = c.darkened(0.22)
				"dirt":
					var b: float = 0.42 + rng.randf_range(-0.06, 0.06)
					c = Color(b, b * 0.68, b * 0.42)
					if rng.randf() < 0.15:
						c = c.darkened(0.16)
				"stone":
					var s: float = 0.52 + rng.randf_range(-0.08, 0.08)
					c = Color(s, s, s * 1.04)
					if rng.randf() < 0.10:
						c = c.darkened(0.12)
				"wood":
					var w: float = 0.56 + rng.randf_range(-0.05, 0.05)
					c = Color(w, w * 0.72, w * 0.42)
					if y % 4 == 0:
						c = c.darkened(0.30)
				"brick":
					c = Color(0.62, 0.31, 0.24)
					var row: int = int(floor(y / 4.0))
					var off: int = 4 if (row % 2 == 0) else 0
					if y % 4 == 0 or (x + off) % 8 == 0:
						c = Color(0.76, 0.73, 0.69)
					c = c.darkened(rng.randf_range(-0.05, 0.05))
				"metal":
					var m: float = 0.57 + rng.randf_range(-0.03, 0.03)
					c = Color(m, m, m * 1.06)
					if x % 8 == 0 or y % 8 == 0:
						c = c.darkened(0.22)
					if x % 8 == 4 and y % 8 == 4:
						c = Color(0.32, 0.32, 0.38)
				"obsidian":
					c = Color(0.16, 0.10, 0.24)
					if rng.randf() < 0.12:
						c = c.lightened(0.25)
				"gold":
					var gg: float = 0.78 + rng.randf_range(-0.06, 0.06)
					c = Color(gg, gg * 0.82, 0.24)
					if rng.randf() < 0.10:
						c = c.darkened(0.14)
				"ice":
					var ii: float = 0.86 + rng.randf_range(-0.05, 0.05)
					c = Color(0.62, ii, 1.0)
				"pad":
					c = Color(0.72, 0.18, 1.0)
					var mx: int = max(abs(x - 8), abs(y - 8))
					if mx >= 7:
						c = Color(0.42, 0.06, 0.62)
					elif mx <= 2:
						c = Color(0.92, 0.62, 1.0)
				"ladder":
					c = Color(0.18, 0.12, 0.07)                    # dark backdrop
					if (x >= 2 and x <= 4) or (x >= 11 and x <= 13):
						c = Color(0.62, 0.45, 0.24)            # two vertical rails
					if (y % 4) < 2:
						c = Color(0.68, 0.50, 0.27)            # horizontal rungs
					c = c.darkened(rng.randf_range(0.0, 0.12))
				"lava":
					var t: float = rng.randf()
					if t < 0.22:
						c = Color(1.0, 0.88, 0.30)
					elif t < 0.60:
						c = Color(1.0, 0.45, 0.06)
					else:
						c = Color(0.78, 0.13, 0.02)
					if rng.randf() < 0.18:
						c = c.darkened(0.45)
				"button":
					c = Color(1.0, 0.35, 0.2)
					var bm2: int = max(abs(x - 8), abs(y - 8))
					if bm2 >= 7:
						c = Color(0.50, 0.12, 0.06)
					elif bm2 <= 3:
						c = Color(1.0, 0.78, 0.32)
				"exit":
					c = Color(0.90, 0.85, 0.30)
					if x % 8 == 0 or y % 8 == 0:
						c = c.darkened(0.35)
					if (y % 8) < 2 and x > 4 and x < 12:
						c = c.darkened(0.22)
				"portal_red":
					# swirling portal, locked state (red)
					var pr: float = sqrt(pow(x - 8, 2) + pow(y - 8, 2))
					var pcr: float = rng.randf()
					if pcr < 0.25:
						c = Color(0.95, 0.30, 0.18)
					elif pcr < 0.55:
						c = Color(0.74, 0.08, 0.05)
					elif pcr < 0.80:
						c = Color(0.44, 0.03, 0.02)
					else:
						c = Color(0.18, 0.01, 0.01)
					if int(pr) % 3 == 0:
						c = c.lightened(0.14)
				"portal_blue":
					# swirling portal, open state (blue)
					var pb: float = sqrt(pow(x - 8, 2) + pow(y - 8, 2))
					var pcb: float = rng.randf()
					if pcb < 0.25:
						c = Color(0.45, 0.78, 1.0)
					elif pcb < 0.55:
						c = Color(0.16, 0.46, 0.96)
					elif pcb < 0.80:
						c = Color(0.06, 0.22, 0.68)
					else:
						c = Color(0.02, 0.06, 0.30)
					if int(pb) % 3 == 0:
						c = c.lightened(0.14)
				"ball":
					# neutral / light so the player's chosen colour tints cleanly
					c = Color(0.94, 0.96, 1.0)
					if x % 8 == 0 or y % 8 == 0:
						c = Color(0.60, 0.64, 0.72)
					c = c.lightened(rng.randf_range(0.0, 0.05))
				"mover":
					c = Color(0.95, 0.72, 0.20)
					if ((x + y) % 8) < 4:
						c = c.darkened(0.30)
					if x % 16 == 0 or y % 16 == 0:
						c = c.darkened(0.2)
				"panel":
					c = Color(0.36, 0.41, 0.50)
					if x % 8 == 0 or y % 8 == 0:
						c = c.darkened(0.20)
					if x % 8 == 4 and y % 8 == 4:
						c = c.lightened(0.10)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex

func _tex_mat(kind: String, tile: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = _make_tex(kind)
	m.uv1_scale = tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	return m

func _is_tex_kind(kind: String) -> bool:
	return kind in ["grass", "dirt", "stone", "wood", "brick", "metal", "obsidian", "gold", "ice"]

func add_platform(name: String, pos: Vector3, size: Vector3, kind: String = "normal", rot: Vector3 = Vector3.ZERO):
	var b := StaticBody3D.new()
	b.name = name
	b.position = pos
	if rot != Vector3.ZERO:
		b.rotation_degrees = rot
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	var tkind: String = "panel" if kind == "normal" else kind
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _tex_mat(tkind, Vector3(maxf(size.x, 1.0), maxf(size.y, 1.0), maxf(size.z, 1.0)))
	b.add_child(mi)
	if kind == "ice":
		b.set_meta("ice", true)
	add_child(b)
	if rot == Vector3.ZERO:
		platform_boxes.append({"pos": pos, "size": size})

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
	var pad_mat := _tex_mat("pad", Vector3(maxf(size.x, 1.0), maxf(size.y, 1.0), maxf(size.z, 1.0)))
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.72, 0.18, 1.0)
	pad_mat.emission_energy_multiplier = 0.9
	var pmi := MeshInstance3D.new()
	pmi.mesh = bm
	pmi.material_override = pad_mat
	b.add_child(pmi)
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
	base.material_override = _tex_mat("metal", Vector3(2.0, 1.0, 2.0))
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
	var bmat := _tex_mat("metal", Vector3(1.0, 3.0, 1.0))
	bmat.albedo_color = Color(1.0, 0.65, 0.35)      # orange-tinted metal barrel
	bmat.emission_enabled = true
	bmat.emission = Color(0.6, 0.22, 0.05)
	barrel.material_override = bmat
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
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _tex_mat("ladder", Vector3(1.0, maxf(1.0, size.y / 1.2), 1.0))
	b.add_child(mi)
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
	var mvmi := MeshInstance3D.new()
	mvmi.mesh = bm
	mvmi.material_override = _tex_mat("mover", Vector3(maxf(size.x, 1.0), maxf(size.y, 1.0), maxf(size.z, 1.0)))
	b.add_child(mvmi)  # amber hazard-textured mover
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
	var btm := _tex_mat("button", Vector3(1.0, 1.0, 1.0))
	btm.emission_enabled = true
	btm.emission = Color(1.0, 0.35, 0.2)
	btm.emission_energy_multiplier = 1.3
	var bmi := MeshInstance3D.new()
	bmi.mesh = bm
	bmi.material_override = btm
	a.add_child(bmi)
	a.set_meta("is_button", true)
	a.set_meta("activated", false)
	add_child(a)
	buttons.append(a)

func add_exit(name: String, pos: Vector3):
	# Minecraft / Nether-style portal exit (obsidian frame + glowing interior)
	var a := Area3D.new()
	a.name = name
	a.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.6, 1.0)
	cs.shape = box
	a.add_child(cs)
	a.set_meta("is_exit", true)

	var W := 2.2
	var H := 3.4
	var T := 0.35
	var D := 0.42

	# Seat the portal on the platform directly beneath the exit so the solid frame
	# doesn't sink into the floor (the old flat panel hid this overlap). Visuals live
	# under a child node that we raise to the platform's top surface; the trigger Area3D
	# stays at `pos` so detection is unchanged.
	var visual := Node3D.new()
	visual.name = "Visual"
	var floor_top := _platform_top_under(pos)
	if floor_top > -1.0e20:
		visual.position.y = floor_top - pos.y + (H * 0.5 + T) + 0.02
	a.add_child(visual)

	# obsidian frame
	_portal_bar(visual, Vector3(T, H + 2.0 * T, D), Vector3(-(W * 0.5 + T * 0.5), 0.0, 0.0))
	_portal_bar(visual, Vector3(T, H + 2.0 * T, D), Vector3(W * 0.5 + T * 0.5, 0.0, 0.0))
	_portal_bar(visual, Vector3(W + 2.0 * T, T, D), Vector3(0.0, H * 0.5 + T * 0.5, 0.0))
	_portal_bar(visual, Vector3(W + 2.0 * T, T, D), Vector3(0.0, -(H * 0.5 + T * 0.5), 0.0))

	# glowing portal interior (red while locked, blue once the buttons are pressed)
	var im := BoxMesh.new()
	im.size = Vector3(W, H, 0.12)
	exit_portal_mat = _tex_mat("portal_red", Vector3(2.0, 3.0, 1.0))
	exit_portal_mat.albedo_color = Color(1.0, 1.0, 1.0)
	exit_portal_mat.emission_enabled = true
	exit_portal_mat.emission = Color(0.90, 0.14, 0.06)
	exit_portal_mat.emission_energy_multiplier = 1.0
	var imi := MeshInstance3D.new()
	imi.mesh = im
	imi.material_override = exit_portal_mat
	visual.add_child(imi)

	# swirling particles (colour follows the portal state)
	var p := CPUParticles3D.new()
	p.name = "PortalFx"
	p.emitting = true
	p.amount = 34
	p.lifetime = 1.6
	p.direction = Vector3(0, 1, 0)
	p.spread = 35.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.7
	p.gravity = Vector3(0, 1.4, 0)
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.16
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(W * 0.42, H * 0.42, 0.12)
	p.color = Color(1.0, 0.30, 0.18)
	visual.add_child(p)
	exit_particles = p

	# a real light so the portal spills colour onto nearby geometry
	var light := OmniLight3D.new()
	light.name = "PortalLight"
	light.position = Vector3(0.0, 0.0, 0.7)
	light.omni_range = 9.0
	light.light_energy = 2.4
	light.light_color = Color(1.0, 0.25, 0.12)
	light.shadow_enabled = false
	visual.add_child(light)
	exit_light = light

	add_child(a)
	exit_node = a
	_exit_scroll = 0.0
	set_exit_open(false)

# highest platform top surface directly under `pos` (used to seat the exit portal)
func _platform_top_under(pos: Vector3) -> float:
	var top := -1.0e20
	for pb in platform_boxes:
		var p: Vector3 = pb["pos"]
		var s: Vector3 = pb["size"]
		if absf(p.x - pos.x) <= s.x * 0.5 and absf(p.z - pos.z) <= s.z * 0.5:
			var t: float = p.y + s.y * 0.5
			if t <= pos.y + 0.05:
				top = maxf(top, t)
	return top

func _portal_bar(parent: Node3D, size: Vector3, offset: Vector3):
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _tex_mat("obsidian", Vector3(maxf(size.x, 1.0), maxf(size.y, 1.0), maxf(size.z, 1.0)))
	mi.position = offset
	parent.add_child(mi)

func set_exit_open(open: bool):
	exit_is_open = open
	if exit_portal_mat:
		# red while locked, blue once every button is pressed
		exit_portal_mat.albedo_texture = _make_tex("portal_blue" if open else "portal_red")
		exit_portal_mat.emission = Color(0.16, 0.50, 1.0) if open else Color(0.90, 0.14, 0.06)
		exit_portal_mat.emission_energy_multiplier = 1.7 if open else 1.0
	if exit_particles:
		exit_particles.amount = 70 if open else 34
		exit_particles.color = Color(0.35, 0.68, 1.0) if open else Color(1.0, 0.30, 0.18)
	if exit_light:
		exit_light.light_color = Color(0.25, 0.55, 1.0) if open else Color(1.0, 0.25, 0.12)
		exit_light.light_energy = 3.0 if open else 2.4

func _animate_portal(delta: float):
	if exit_portal_mat == null:
		return
	_exit_scroll += delta
	exit_portal_mat.uv1_offset = Vector3(sin(_exit_scroll * 0.7) * 0.08, -_exit_scroll * 0.35, 0.0)
	var base: float = 1.7 if exit_is_open else 1.0
	exit_portal_mat.emission_energy_multiplier = base + sin(_exit_scroll * 3.0) * 0.15

func fmt_time(t: float) -> String:
	var m := int(t) / 60
	var s := fmod(t, 60.0)
	if m > 0:
		return "%dm %04.1fs" % [m, s]
	return "%.1fs" % s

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
	var ball_mat := _make_ball_mat()
	_apply_ball_material(ball_mat)
	mi.material_override = ball_mat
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
	var lvmi := MeshInstance3D.new()
	lvmi.mesh = bm
	lvmi.material_override = _make_lava_mat()
	a.add_child(lvmi)
	# a warm light that rises with the lava, tinting the chamber from below
	var glow_light := OmniLight3D.new()
	glow_light.name = "LavaGlow"
	glow_light.position = Vector3(0, 1.5, 0)
	glow_light.omni_range = 24.0
	glow_light.light_energy = 0.9
	glow_light.light_color = Color(1.0, 0.35, 0.08)
	glow_light.shadow_enabled = false
	a.add_child(glow_light)
	lava_glow_light = glow_light

	# little pops of "lava juice" bubbling off the surface
	var pops := CPUParticles3D.new()
	pops.name = "LavaPops"
	pops.amount = 130
	pops.lifetime = 0.85
	pops.mesh = QuadMesh.new()
	pops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pops.emission_box_extents = Vector3(29.0, 0.15, 29.0)
	pops.direction = Vector3(0, 1, 0)
	pops.spread = 30.0
	pops.initial_velocity_min = 3.5
	pops.initial_velocity_max = 7.5
	pops.gravity = Vector3(0, -16.0, 0)
	pops.scale_amount_min = 0.05
	pops.scale_amount_max = 0.14
	pops.color = Color(1.0, 1.0, 1.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([
		Color(2.4, 1.5, 0.55, 1.0),
		Color(1.7, 0.5, 0.10, 0.9),
		Color(0.5, 0.06, 0.0, 0.0),
	])
	pops.color_ramp = grad
	pops.material_override = _make_lava_particle_mat()
	pops.position = Vector3(0, 0.25, 0)
	a.add_child(pops)
	lava_pops = pops

	a.set_meta("is_lava", true)
	a.set_meta("start_y", start_y)
	a.set_meta("rise_speed", speed)
	add_child(a)
	lava = a
	_apply_lava_theme()

func _make_lava_mat() -> Material:
	var sh: Shader = load("res://shaders/lava.gdshader")
	if sh:
		var m := ShaderMaterial.new()
		m.shader = sh
		lava_mat = m
		return m
	lava_mat = null
	# fallback if the shader is unavailable
	var f := _tex_mat("lava", Vector3(24.0, 6.0, 24.0))
	f.emission_enabled = true
	f.emission = Color(1.0, 0.4, 0.05)
	f.emission_energy_multiplier = 1.2
	return f

func _make_lava_particle_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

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
	exit_portal_mat = null
	exit_particles = null
	exit_light = null
	lava_mat = null
	lava_pops = null
	lava_glow_light = null
	exit_is_open = false
	camera = null
	moving_platforms = []
	buttons = []
	platform_boxes = []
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
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	message = ""
	hide_death_screen()
	for child in get_children():
		if child is CanvasLayer or child is WorldEnvironment or child is DirectionalLight3D:
			continue
		remove_child(child)
		child.queue_free()

func load_level(num: int):
	print("=== Loading chamber %d ===" % (num + 1))
	clear_level()
	# reset the live per-level statistics for the new chamber
	lv_deaths = 0
	lv_jumps = 0
	lv_shifts = 0
	_level_recorded = false
	match num:
		0: build_level_1()
		1: build_level_2()
		2: build_level_3()
		3: build_level_9()    # position 4 is now "The Citadel" (was level 9)
		4: build_level_10()   # position 5 is now "Sky Islands" (was level 10)
		5: build_level_6()
		6: build_level_7()
		7: build_level_8()
		8: build_level_4()    # position 9 is now "Spiral Tower" (was level 4)
		9: build_level_5()    # position 10 is now "Grid Maze" (was level 5)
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
	level_name = "The Pit"
	buttons_needed = 4
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -20.0
	camera_base_distance = 30.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- the pit: climb a ring of platforms around a central void ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(24, 0.4, 24))
	add_platform("R0", Vector3(9.0, 2.2, 0.0), Vector3(3.4, 0.4, 3.4))
	add_platform("R1", Vector3(7.57, 4.4, 4.87), Vector3(3.4, 0.4, 3.4))
	add_platform("R2", Vector3(3.74, 6.6, 8.19), Vector3(3.4, 0.4, 3.4))
	add_platform("R3", Vector3(-1.28, 8.8, 8.91), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("R4", Vector3(-5.89, 11.0, 6.8), Vector3(3.4, 0.4, 3.4))
	add_platform("R5", Vector3(-8.64, 13.2, 2.54), Vector3(3.4, 0.4, 3.4))
	add_platform("R6", Vector3(-8.64, 15.4, -2.54), Vector3(3.4, 0.4, 3.4))
	add_platform("R7", Vector3(-5.89, 17.6, -6.8), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("R8", Vector3(-1.28, 19.8, -8.91), Vector3(3.4, 0.4, 3.4))
	add_platform("R9", Vector3(3.74, 22.0, -8.19), Vector3(3.4, 0.4, 3.4))
	add_platform("R10", Vector3(7.57, 24.2, -4.87), Vector3(3.4, 0.4, 3.4))
	add_platform("C0", Vector3(0, 6.6, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("C1", Vector3(0, 13.2, 0), Vector3(3.4, 0.4, 3.4))
	add_platform("Top", Vector3(0, 26.4, 0), Vector3(5.5, 0.4, 5.5))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0, 4.0, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 9.0, 0), Vector3(0,1,0), Vector3(3.0,0.4,3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(-1.28, 9.5, 8.91), 3.4, 12.0)
	add_cannon("Cannon2", Vector3(-1.28, 20.5, -8.91), 3.4, 12.0)

	# --- buttons + exit ---
	add_button("Button_R2", Vector3(3.74, 6.9, 8.19))
	add_button("Button_R5", Vector3(-8.64, 13.5, 2.54))
	add_button("Button_C1", Vector3(0, 13.5, 0))
	add_button("Button_R8", Vector3(-1.28, 20.1, -8.91))
	add_exit("Exit", Vector3(0, 27.8, 0))

	add_player(spawn_point)
	add_lava(-10.0, 1.15)
	add_camera(Vector3(0, 17, 26), Vector3(0, 14, 0))

func build_level_8():
	level_name = "Catwalks"
	buttons_needed = 4
	spawn_point = Vector3(0, 1.0, 0)
	fall_limit = -21.0
	camera_base_distance = 32.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- catwalks: narrow beams strung between four towers ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(28, 0.4, 20))
	add_platform("T0_0", Vector3(-10, 2.2, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_1", Vector3(-10, 4.4, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_2", Vector3(-10, 6.6, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_3", Vector3(-10, 8.8, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_4", Vector3(-10, 11.0, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_5", Vector3(-10, 13.2, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_6", Vector3(-10, 15.4, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T0_7", Vector3(-10, 17.6, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_0", Vector3(10, 2.2, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_1", Vector3(10, 4.4, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_2", Vector3(10, 6.6, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_3", Vector3(10, 8.8, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_4", Vector3(10, 11.0, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_5", Vector3(10, 13.2, -6), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("T1_6", Vector3(10, 15.4, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T1_7", Vector3(10, 17.6, -6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_0", Vector3(10, 2.2, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_1", Vector3(10, 4.4, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_2", Vector3(10, 6.6, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_3", Vector3(10, 8.8, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_4", Vector3(10, 11.0, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_5", Vector3(10, 13.2, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_6", Vector3(10, 15.4, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T2_7", Vector3(10, 17.6, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_0", Vector3(-10, 2.2, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_1", Vector3(-10, 4.4, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_2", Vector3(-10, 6.6, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_3", Vector3(-10, 8.8, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_4", Vector3(-10, 11.0, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_5", Vector3(-10, 13.2, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("T3_6", Vector3(-10, 15.4, 6), Vector3(3.4, 0.4, 3.4), "ice")
	add_platform("T3_7", Vector3(-10, 17.6, 6), Vector3(3.4, 0.4, 3.4))
	add_platform("Beam0", Vector3(0, 4.4, -6), Vector3(16.6, 0.4, 1.6))
	add_platform("Beam1", Vector3(10, 8.8, 0), Vector3(1.6, 0.4, 8.6))
	add_platform("Beam2", Vector3(0, 13.2, 6), Vector3(16.6, 0.4, 1.6))
	add_platform("Beam3", Vector3(-10, 17.6, 0), Vector3(1.6, 0.4, 8.6))
	add_platform("Top", Vector3(-10, 19.8, -6), Vector3(5.0, 0.4, 5.0))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0, 11.0, 0), Vector3(3.0, 0.4, 3.0), "y", 5.0, 2.2)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 6.6, 0), Vector3(0,1,0), Vector3(3.0,0.4,3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(10, 7.3, -6), 3.4, 12.0)
	add_cannon("Cannon2", Vector3(10, 11.7, 6), 3.4, 12.0)

	# --- buttons + exit ---
	add_button("Button_Beam0", Vector3(0, 4.7, -6))
	add_button("Button_Beam1", Vector3(10, 9.1, 0))
	add_button("Button_Beam2", Vector3(0, 13.5, 6))
	add_button("Button_Beam3", Vector3(-10, 17.9, 0))
	add_exit("Exit", Vector3(-10, 21.2, -6))

	add_player(spawn_point)
	add_lava(-11.0, 1.25)
	add_camera(Vector3(0, 13, 20), Vector3(0, 11, 0))

func build_level_9():
	level_name = "The Citadel"
	buttons_needed = 3
	spawn_point = Vector3(14, 1.0, 0)
	fall_limit = -22.0
	camera_base_distance = 38.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- the citadel: a stepped stone keep with ramps and wood towers ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(30, 1.0, 30), "grass")
	add_platform("Tier0", Vector3(0, 2.2, 0), Vector3(16.0, 1.0, 16.0), "brick")
	add_platform("Tier1", Vector3(0, 4.4, 0), Vector3(14.6, 1.0, 14.6), "wood")
	add_platform("Tier2", Vector3(0, 6.6, 0), Vector3(13.2, 1.0, 13.2), "brick")
	add_platform("Tier3", Vector3(0, 8.8, 0), Vector3(11.8, 1.0, 11.8), "wood")
	add_platform("Tier4", Vector3(0, 11.0, 0), Vector3(10.4, 1.0, 10.4), "brick")
	add_platform("Tier5", Vector3(0, 13.2, 0), Vector3(9.0, 1.0, 9.0), "wood")
	add_platform("Tier6", Vector3(0, 15.4, 0), Vector3(7.6, 1.0, 7.6), "brick")
	add_platform("Tier7", Vector3(0, 17.6, 0), Vector3(6.2, 1.0, 6.2), "wood")
	add_platform("Top", Vector3(0, 19.8, 0), Vector3(7, 1.0, 7), "metal")
	add_platform("C0_0", Vector3(-12, 2.2, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C0_1", Vector3(-12, 4.4, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C0_2", Vector3(-12, 6.6, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C1_0", Vector3(12, 2.2, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C1_1", Vector3(12, 4.4, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C1_2", Vector3(12, 6.6, -12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C2_0", Vector3(12, 2.2, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C2_1", Vector3(12, 4.4, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C2_2", Vector3(12, 6.6, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C3_0", Vector3(-12, 2.2, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C3_1", Vector3(-12, 4.4, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("C3_2", Vector3(-12, 6.6, 12), Vector3(3.5, 0.6, 3.5), "wood")
	add_platform("Ramp0", Vector3(14.1, 3.8, 0.0), Vector3(11.7, 0.4, 4.5), "wood", Vector3(0, 0, 146.9))
	add_platform("Ramp1", Vector3(-14.1, 3.8, 0.0), Vector3(11.7, 0.4, 4.5), "wood", Vector3(0, 0, 33.1))
	add_platform("Ramp2", Vector3(0.0, 3.8, 14.1), Vector3(4.5, 0.4, 11.7), "wood", Vector3(-146.9, 0, 0))
	add_platform("Ramp3", Vector3(0.0, 3.8, -14.1), Vector3(4.5, 0.4, 11.7), "wood", Vector3(-33.1, 0, 0))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(0, 11.0, 0), Vector3(3.0, 0.4, 3.0), "y", 5.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(13, 2.6, 0), Vector3(0,1,0), Vector3(3.0,0.4,3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(0, 7.6, 0), 3.8, 12.0)
	add_cannon("Cannon2", Vector3(0, 14.2, 0), 3.8, 12.0)

	# --- buttons + exit ---
	add_button("Button_Tier1", Vector3(0, 5.15, 0))
	add_button("Button_Tier4", Vector3(0, 11.75, 0))
	add_button("Button_C0_2", Vector3(-12, 7.15, -12))
	add_exit("Exit", Vector3(0, 21.9, 0))

	add_player(spawn_point)
	add_lava(-12.0, 0.90)
	add_camera(Vector3(0, 13, 20), Vector3(0, 11, 0))

func build_level_10():
	level_name = "Sky Islands"
	buttons_needed = 3
	spawn_point = Vector3(0, 3.6, 0)
	fall_limit = -23.0
	camera_base_distance = 40.0
	camera_distance = camera_base_distance
	camera_pitch = 0.42

	# --- sky islands: chunky grass islands floating over the lava ---
	add_platform("Ground", Vector3(0, 0, 0), Vector3(34, 1.0, 34), "stone")
	add_platform("I0", Vector3(0, 2.6, 0), Vector3(9, 0.5, 9), "grass")
	add_platform("I0d", Vector3(0, 1.9, 0), Vector3(8.5, 0.9, 8.5), "dirt")
	add_platform("I1", Vector3(8, 5.2, 6), Vector3(7, 0.5, 7), "grass")
	add_platform("I1d", Vector3(8, 4.5, 6), Vector3(6.5, 0.9, 6.5), "dirt")
	add_platform("I2", Vector3(-1, 7.8, 9), Vector3(6, 0.5, 6), "grass")
	add_platform("I2d", Vector3(-1, 7.1, 9), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("I3", Vector3(-8, 10.4, 4), Vector3(6, 0.5, 6), "grass")
	add_platform("I3d", Vector3(-8, 9.7, 4), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("I4", Vector3(-9, 13.0, -5), Vector3(6, 0.5, 6), "grass")
	add_platform("I4d", Vector3(-9, 12.3, -5), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("I5", Vector3(-2, 15.6, -9), Vector3(6, 0.5, 6), "grass")
	add_platform("I5d", Vector3(-2, 14.9, -9), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("I6", Vector3(6, 18.2, -7), Vector3(6, 0.5, 6), "grass")
	add_platform("I6d", Vector3(6, 17.5, -7), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("I7", Vector3(7, 20.8, -1), Vector3(6, 0.5, 6), "grass")
	add_platform("I7d", Vector3(7, 20.1, -1), Vector3(5.5, 0.9, 5.5), "dirt")
	add_platform("Top", Vector3(0, 23.4, 0), Vector3(7, 1.0, 7), "grass")
	add_platform("Pil0_0", Vector3(10, 2.2, -10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Pil0_1", Vector3(10, 4.4, -10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Pil0_2", Vector3(10, 6.6, -10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Pil1_0", Vector3(-10, 2.2, 10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Pil1_1", Vector3(-10, 4.4, 10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Pil1_2", Vector3(-10, 6.6, 10), Vector3(3.0, 0.6, 3.0), "stone")
	add_platform("Ramp0", Vector3(-5.5, 14.7, -7.0), Vector3(7.34, 0.4, 3.5), "wood", Vector3(0, 0, 17.4))
	add_platform("Ramp1", Vector3(2.0, 17.1, -8.0), Vector3(8.41, 0.4, 3.5), "wood", Vector3(0, 0, 18.0))

	# --- moving platforms ---
	add_moving_platform("Move1", Vector3(4.5, 11.5, 0), Vector3(3.0, 0.4, 3.0), "x", 6.0, 2.0)
	add_moving_platform("Move2", Vector3(-4.0, 17.0, -3), Vector3(3.0, 0.4, 3.0), "y", 4.0, 2.0)

	# --- bounce pads ---
	add_bounce_pad("Pad1", Vector3(0, 8.6, 0), Vector3(0,1,0), Vector3(3.0,0.4,3.0))
	add_bounce_pad("Pad2", Vector3(-2, 16.4, -2), Vector3(0,1,0), Vector3(3.0,0.4,3.0))

	# --- cannons ---
	add_cannon("Cannon1", Vector3(8, 5.95, 6), 4.0, 11.0)
	add_cannon("Cannon2", Vector3(-2, 16.35, -9), 4.0, 11.0)

	# --- buttons + exit ---
	add_button("Button_I2", Vector3(-1, 8.3, 9))
	add_button("Button_I4", Vector3(-9, 13.5, -5))
	add_button("Button_I6", Vector3(6, 18.7, -7))
	add_exit("Exit", Vector3(0, 25.5, 0))

	add_player(spawn_point)
	add_lava(-13.0, 1.00)
	add_camera(Vector3(0, 15, 23), Vector3(0, 13, 0))
