extends Node2D

const DataStore = preload("res://scripts/data_store.gd")
const Juice = preload("res://scripts/juice.gd")
const RunnerPlayer = preload("res://scripts/runner_player.gd")

const LEVEL_PATH := "res://levels/level_01_school_day.txt"
const FACTS_PATH := "res://data/facts.json"
const TILE := 64.0

const TEX_SKY: Texture2D = preload("res://assets/Sprites/Backgrounds/Default/background_solid_sky.png")
const TEX_CLOUDS: Texture2D = preload("res://assets/Sprites/Backgrounds/Default/background_clouds.png")
const TEX_TREES: Texture2D = preload("res://assets/Sprites/Backgrounds/Default/background_color_trees.png")

const TEX_BRICK_TOP: Texture2D = preload("res://assets/Sprites/Tiles/Default/brick_brown.png")
const TEX_BRICK_FILL: Texture2D = preload("res://assets/Sprites/Tiles/Default/bricks_brown.png")
const TEX_PLANK: Texture2D = preload("res://assets/Sprites/Tiles/Default/block_plank.png")
const TEX_SPIKE: Texture2D = preload("res://assets/Sprites/Tiles/Default/spikes.png")
const TEX_SPRING: Texture2D = preload("res://assets/Sprites/Tiles/Default/spring.png")
const TEX_SPRING_OUT: Texture2D = preload("res://assets/Sprites/Tiles/Default/spring_out.png")
const TEX_COIN: Texture2D = preload("res://assets/Sprites/Tiles/Default/coin_gold.png")
const TEX_WINDOW: Texture2D = preload("res://assets/Sprites/Tiles/Default/window.png")
const TEX_DOOR: Texture2D = preload("res://assets/Sprites/Tiles/Default/door_open.png")
const TEX_DOOR_TOP: Texture2D = preload("res://assets/Sprites/Tiles/Default/door_open_top.png")
const TEX_SIGN: Texture2D = preload("res://assets/Sprites/Tiles/Default/sign_right.png")
const TEX_FLAG_A: Texture2D = preload("res://assets/Sprites/Tiles/Default/flag_green_a.png")
const TEX_FLAG_B: Texture2D = preload("res://assets/Sprites/Tiles/Default/flag_green_b.png")

const SFX_JUMP: AudioStream = preload("res://assets/Sounds/sfx_jump.ogg")
const SFX_BOUNCE: AudioStream = preload("res://assets/Sounds/sfx_jump-high.ogg")
const SFX_COIN: AudioStream = preload("res://assets/Sounds/sfx_coin.ogg")
const SFX_HURT: AudioStream = preload("res://assets/Sounds/sfx_hurt.ogg")
const SFX_WIN: AudioStream = preload("res://assets/Sounds/sfx_gem.ogg")

const INK := Color("#2D2640")
const TEAL := Color("#2EC4B6")
const GOLD := Color("#FFD166")
const CORAL := Color("#FF6B6B")
const WHITE := Color("#FFFFFF")

var world: Node2D
var trail_layer: Node2D
var camera: Camera2D
var player: CharacterBody2D
var spawn_pos: Vector2 = Vector2(160, 512)
var goal_x: float = 16000.0
var level_won: bool = false
var restarting: bool = false

var facts_list: Array[String] = []
var fact_index: int = 0
var coins_collected: int = 0
var total_coins: int = 0
var tries: int = 1
var coin_nodes: Array[Dictionary] = []
var flag_sprite: Sprite2D = null
var anim_t: float = 0.0
var shake_amount: float = 0.0

# UI
var hud_layer: CanvasLayer
var progress_bar: ProgressBar
var coin_label: Label
var try_label: Label
var fact_toast: PanelContainer
var fact_label: Label
var toast_tween: Tween = null
var flash_rect: ColorRect
var win_panel: PanelContainer
var win_stats: Label

# Audio
var sfx_jump: AudioStreamPlayer
var sfx_bounce: AudioStreamPlayer
var sfx_coin: AudioStreamPlayer
var sfx_hurt: AudioStreamPlayer
var sfx_win: AudioStreamPlayer

func _ready() -> void:
	_load_facts()
	_build_audio()
	_build_parallax()

	world = Node2D.new()
	add_child(world)

	trail_layer = Node2D.new()
	world.add_child(trail_layer)

	_build_level_from_grid()

	player = RunnerPlayer.new()
	player.trail_container = trail_layer
	player.global_position = spawn_pos
	player.jumped.connect(_on_player_jumped)
	player.bounced.connect(_on_player_bounced)
	player.landed.connect(_on_player_landed)
	player.hit_hazard.connect(_on_player_hit)
	world.add_child(player)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = false
	camera.position = _target_cam_pos()
	add_child(camera)
	camera.make_current()

	_build_hud()
	_update_hud()

func _load_facts() -> void:
	var root := DataStore.load_json(FACTS_PATH)
	var fdict: Dictionary = root.get("facts", {})
	for key in fdict.keys():
		var entry: Dictionary = fdict[key]
		var short_line := str(entry.get("short", entry.get("text", "")))
		if short_line != "":
			facts_list.append(short_line)
	if facts_list.is_empty():
		facts_list.append("Every spine is unique — ask your doctor or physio.")

func _build_audio() -> void:
	sfx_jump = _make_sfx(SFX_JUMP, -4.0)
	sfx_bounce = _make_sfx(SFX_BOUNCE, -3.0)
	sfx_coin = _make_sfx(SFX_COIN, -4.0)
	sfx_hurt = _make_sfx(SFX_HURT, -3.0)
	sfx_win = _make_sfx(SFX_WIN, -2.0)

func _make_sfx(stream: AudioStream, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	add_child(p)
	return p

func _build_parallax() -> void:
	var pbg := ParallaxBackground.new()
	add_child(pbg)

	# Layer 1: Sky (static backdrop)
	var l1 := ParallaxLayer.new()
	l1.motion_scale = Vector2(0.0, 0.0)
	var sky := Sprite2D.new()
	sky.texture = TEX_SKY
	sky.centered = false
	sky.scale = Vector2(1280.0 / 256.0, 720.0 / 256.0)
	l1.add_child(sky)
	pbg.add_child(l1)

	# Layer 2: Soft clouds (slow scroll)
	var l2 := ParallaxLayer.new()
	l2.motion_scale = Vector2(0.16, 0.0)
	l2.motion_mirroring = Vector2(1280.0, 0.0)
	var clouds := Sprite2D.new()
	clouds.texture = TEX_CLOUDS
	clouds.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	clouds.region_enabled = true
	clouds.region_rect = Rect2(0, 0, 1280, 256)
	clouds.centered = false
	clouds.position = Vector2(0, 10)
	clouds.scale = Vector2(1.0, 1.5)
	l2.add_child(clouds)
	pbg.add_child(l2)

	# Layer 3: Trees/schoolyard horizon (mid scroll)
	var l3 := ParallaxLayer.new()
	l3.motion_scale = Vector2(0.40, 0.0)
	l3.motion_mirroring = Vector2(1280.0, 0.0)
	var trees := Sprite2D.new()
	trees.texture = TEX_TREES
	trees.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	trees.region_enabled = true
	trees.region_rect = Rect2(0, 0, 1280, 256)
	trees.centered = false
	trees.position = Vector2(0, 145)
	trees.scale = Vector2(1.0, 1.6)
	l3.add_child(trees)
	pbg.add_child(l3)

func _build_level_from_grid() -> void:
	var file := FileAccess.open(LEVEL_PATH, FileAccess.READ)
	if file == null:
		push_error("Runner: Could not open " + LEVEL_PATH)
		return
	var rows: Array[String] = []
	while not file.eof_reached():
		var line := file.get_line().strip_edges(false, true)
		if line.length() > 0:
			rows.append(line)
	file.close()

	coin_nodes.clear()
	total_coins = 0

	for r in range(rows.size()):
		var row := rows[r]
		for c in range(row.length()):
			var ch := row[c]
			var cell_pos := Vector2(c * TILE, r * TILE)
			var center := cell_pos + Vector2(TILE * 0.5, TILE * 0.5)

			match ch:
				"#":
					var above_solid := (r > 0 and c < rows[r - 1].length() and rows[r - 1][c] == "#")
					_spawn_solid_tile(cell_pos, TEX_BRICK_FILL if above_solid else TEX_BRICK_TOP, false)
				"=":
					_spawn_solid_tile(cell_pos, TEX_PLANK, true)
				"^":
					_spawn_spike(center)
				"B":
					_spawn_bounce_pad(center)
				"C":
					_spawn_coin(center)
				"W":
					_spawn_decor(center, TEX_WINDOW, 0.95)
				"D":
					_spawn_decor(center, TEX_DOOR, 1.0)
					_spawn_decor(center + Vector2(0, -TILE), TEX_DOOR_TOP, 1.0)
				"S":
					_spawn_decor(center, TEX_SIGN, 1.0)
				"G":
					goal_x = center.x
					_spawn_goal(center)
				"P":
					spawn_pos = Vector2(center.x, (r + 1) * TILE)

func _spawn_solid_tile(pos: Vector2, tex: Texture2D, one_way: bool) -> void:
	var body := StaticBody2D.new()
	body.position = pos + Vector2(TILE * 0.5, TILE * 0.5)

	var spr := Sprite2D.new()
	spr.texture = tex
	body.add_child(spr)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(TILE, 24.0 if one_way else TILE)
	col.shape = rect
	if one_way:
		col.position = Vector2(0, -TILE * 0.5 + 12.0)
		col.one_way_collision = true
	body.add_child(col)
	world.add_child(body)

func _spawn_decor(center: Vector2, tex: Texture2D, s: float) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.position = center
	spr.scale = Vector2(s, s)
	spr.modulate = Color(1.0, 1.0, 1.0, 0.92)
	spr.z_index = -1
	world.add_child(spr)

func _spawn_spike(center: Vector2) -> void:
	var area := Area2D.new()
	area.position = center

	var spr := Sprite2D.new()
	spr.texture = TEX_SPIKE
	area.add_child(spr)

	# Forgiving hitbox inset inside the spike graphic
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36, 26)
	col.shape = rect
	col.position = Vector2(0, 18)
	area.add_child(col)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and not restarting and not level_won:
			_on_player_hit()
	)
	world.add_child(area)

func _spawn_bounce_pad(center: Vector2) -> void:
	var area := Area2D.new()
	area.position = center

	var spr := Sprite2D.new()
	spr.texture = TEX_SPRING
	area.add_child(spr)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(54, 34)
	col.shape = rect
	col.position = Vector2(0, 15)
	area.add_child(col)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and player.active and not restarting:
			player.apply_bounce()
			spr.texture = TEX_SPRING_OUT
			Juice.burst(world, center, GOLD, 10)
			get_tree().create_timer(0.22).timeout.connect(func() -> void:
				if is_instance_valid(spr):
					spr.texture = TEX_SPRING
			)
	)
	world.add_child(area)

func _spawn_coin(center: Vector2) -> void:
	total_coins += 1
	var area := Area2D.new()
	area.position = center

	var spr := Sprite2D.new()
	spr.texture = TEX_COIN
	spr.scale = Vector2(0.76, 0.76)
	area.add_child(spr)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 28.0
	col.shape = circle
	area.add_child(col)

	var entry := {
		"area": area,
		"sprite": spr,
		"base_y": center.y,
		"phase": randf() * TAU,
		"collected": false,
	}
	coin_nodes.append(entry)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and not bool(entry["collected"]) and not restarting:
			entry["collected"] = true
			area.visible = false
			area.set_deferred("monitoring", false)
			coins_collected += 1
			sfx_coin.play()
			Juice.burst(world, center, GOLD, 12)
			_show_fact_toast()
			_update_hud()
	)
	world.add_child(area)

func _spawn_goal(center: Vector2) -> void:
	var area := Area2D.new()
	area.position = center

	flag_sprite = Sprite2D.new()
	flag_sprite.texture = TEX_FLAG_A
	flag_sprite.position = Vector2(0, -16)
	flag_sprite.scale = Vector2(1.2, 1.2)
	area.add_child(flag_sprite)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(56, 260)
	col.shape = rect
	col.position = Vector2(0, -80)
	area.add_child(col)

	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player and not level_won and not restarting:
			_on_level_win()
	)
	world.add_child(area)

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)

	# Top bar: Progress + Coin count + Attempt count
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.72)
	bar_bg.border_color = INK
	bar_bg.set_border_width_all(3)
	bar_bg.set_corner_radius_all(12)

	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = TEAL
	bar_fill.set_corner_radius_all(9)

	progress_bar = ProgressBar.new()
	progress_bar.position = Vector2(290, 22)
	progress_bar.size = Vector2(700, 24)
	progress_bar.max_value = 100.0
	progress_bar.show_percentage = false
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_bar.add_theme_stylebox_override("background", bar_bg)
	progress_bar.add_theme_stylebox_override("fill", bar_fill)
	root.add_child(progress_bar)

	coin_label = Label.new()
	coin_label.position = Vector2(36, 16)
	coin_label.add_theme_font_size_override("font_size", 28)
	coin_label.add_theme_color_override("font_color", INK)
	coin_label.add_theme_color_override("font_outline_color", WHITE)
	coin_label.add_theme_constant_override("outline_size", 5)
	root.add_child(coin_label)

	try_label = Label.new()
	try_label.position = Vector2(1020, 16)
	try_label.size = Vector2(224, 38)
	try_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	try_label.add_theme_font_size_override("font_size", 26)
	try_label.add_theme_color_override("font_color", INK)
	try_label.add_theme_color_override("font_outline_color", WHITE)
	try_label.add_theme_constant_override("outline_size", 5)
	root.add_child(try_label)

	# Non-pausing fact toast pill
	fact_toast = PanelContainer.new()
	fact_toast.visible = false
	fact_toast.position = Vector2(260, 60)
	fact_toast.custom_minimum_size = Vector2(760, 56)
	fact_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fact_toast.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, TEAL, 18, 4, Vector2(0, 4)))
	root.add_child(fact_toast)

	fact_label = Label.new()
	fact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact_label.add_theme_font_size_override("font_size", 24)
	fact_label.add_theme_color_override("font_color", INK)
	fact_toast.add_child(fact_label)

	# Flash overlay for hits/wins
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.visible = false
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	# Compact win card
	win_panel = PanelContainer.new()
	win_panel.visible = false
	win_panel.position = Vector2(360, 210)
	win_panel.size = Vector2(560, 260)
	win_panel.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 26, 5, Vector2(0, 8)))
	root.add_child(win_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	win_panel.add_child(vbox)

	var wt := Label.new()
	wt.text = "Last Bell Reached!"
	wt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wt.add_theme_font_size_override("font_size", 42)
	wt.add_theme_color_override("font_color", INK)
	vbox.add_child(wt)

	win_stats = Label.new()
	win_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_stats.add_theme_font_size_override("font_size", 26)
	win_stats.add_theme_color_override("font_color", Color("#1C7C73"))
	vbox.add_child(win_stats)

	var replay := Button.new()
	replay.text = "Run again"
	replay.custom_minimum_size = Vector2(240, 64)
	replay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	replay.focus_mode = Control.FOCUS_NONE
	replay.add_theme_font_size_override("font_size", 28)
	replay.add_theme_color_override("font_color", WHITE)
	replay.add_theme_stylebox_override("normal", Juice.make_panel(CORAL, INK, 18, 4, Vector2(0, 5)))
	replay.add_theme_stylebox_override("hover", Juice.make_panel(CORAL.lightened(0.1), INK, 18, 4, Vector2(0, 7)))
	replay.add_theme_stylebox_override("pressed", Juice.make_panel(CORAL.darkened(0.1), INK, 18, 4, Vector2(0, 2)))
	replay.pressed.connect(func() -> void:
		tries = 1
		_restart_level()
	)
	vbox.add_child(replay)

func _show_fact_toast() -> void:
	if facts_list.is_empty():
		return
	var line := facts_list[fact_index % facts_list.size()]
	fact_index += 1
	fact_label.text = line
	fact_toast.visible = true
	fact_toast.modulate.a = 1.0
	Juice.pop(fact_toast, 1.06, 0.2)

	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.6)
	toast_tween.tween_property(fact_toast, "modulate:a", 0.0, 0.45)
	toast_tween.tween_callback(func() -> void:
		if is_instance_valid(fact_toast):
			fact_toast.visible = false
	)

func _update_hud() -> void:
	coin_label.text = "Coins %d / %d" % [coins_collected, total_coins]
	try_label.text = "Run #%d" % tries
	var pct := clampf((player.global_position.x - spawn_pos.x) / maxf(1.0, goal_x - spawn_pos.x), 0.0, 1.0) * 100.0
	progress_bar.value = pct

func _target_cam_pos() -> Vector2:
	return Vector2(player.global_position.x + 310.0, 320.0)

func _process(delta: float) -> void:
	anim_t += delta

	# Bouncy coins
	for entry in coin_nodes:
		if bool(entry["collected"]):
			continue
		var spr: Sprite2D = entry["sprite"]
		var phase := float(entry["phase"])
		var area: Area2D = entry["area"]
		area.position.y = float(entry["base_y"]) + sin(anim_t * 5.2 + phase) * 8.0
		var pulse := 0.74 + sin(anim_t * 6.5 + phase) * 0.06
		spr.scale = Vector2(pulse, 0.76)

	# Fluttering goal flag
	if flag_sprite != null:
		flag_sprite.texture = TEX_FLAG_A if int(anim_t * 5.0) % 2 == 0 else TEX_FLAG_B

	# Camera + screen shake
	var target := _target_cam_pos()
	var offset := Vector2.ZERO
	if shake_amount > 0.2:
		offset = Vector2(randf_range(-shake_amount, shake_amount), randf_range(-shake_amount, shake_amount))
		shake_amount = lerpf(shake_amount, 0.0, minf(1.0, delta * 15.0))
	else:
		shake_amount = 0.0
	camera.position = target + offset

	if not level_won:
		_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if level_won or restarting:
		return
	var jump_pressed := false
	if event is InputEventScreenTouch and event.pressed:
		jump_pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		jump_pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_UP or event.keycode == KEY_W:
			jump_pressed = true
		elif event.keycode == KEY_R:
			tries += 1
			_restart_level()
	if jump_pressed:
		player.queue_jump()

func _on_player_jumped() -> void:
	sfx_jump.play()

func _on_player_bounced() -> void:
	sfx_bounce.play()
	shake_amount = maxf(shake_amount, 9.0)

func _on_player_landed(impact_speed: float) -> void:
	if impact_speed > 650.0:
		shake_amount = maxf(shake_amount, 5.0)

func _on_player_hit() -> void:
	if restarting or level_won:
		return
	restarting = true
	player.show_hit()
	sfx_hurt.play()
	shake_amount = 16.0
	Juice.flash(flash_rect, CORAL, 0.42, 0.22)
	Juice.burst(world, player.global_position + Vector2(0, -30), CORAL, 14)

	get_tree().create_timer(0.16).timeout.connect(func() -> void:
		tries += 1
		_restart_level()
	)

func _restart_level() -> void:
	restarting = false
	level_won = false
	win_panel.visible = false
	coins_collected = 0
	for child in trail_layer.get_children():
		child.queue_free()
	for entry in coin_nodes:
		entry["collected"] = false
		var area: Area2D = entry["area"]
		area.visible = true
		area.set_deferred("monitoring", true)
	player.reset_player(spawn_pos)
	camera.position = _target_cam_pos()
	_update_hud()

func _on_level_win() -> void:
	level_won = true
	player.active = false
	sfx_win.play()
	progress_bar.value = 100.0
	Juice.flash(flash_rect, GOLD, 0.34, 0.32)
	Juice.burst(world, player.global_position + Vector2(0, -40), GOLD, 24)
	Juice.burst(world, player.global_position + Vector2(0, -40), TEAL, 20)
	win_stats.text = "Coins: %d / %d   •   Runs: %d" % [coins_collected, total_coins, tries]
	win_panel.visible = true
	Juice.pop(win_panel, 1.08, 0.26)
