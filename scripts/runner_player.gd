extends CharacterBody2D

signal hit_hazard
signal jumped
signal bounced
signal landed(impact_speed: float)

const RUN_SPEED := 380.0
const GRAVITY := 2600.0
const JUMP_VEL := -790.0
const BOUNCE_VEL := -1140.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12

const TEX_WALK_A: Texture2D = preload("res://assets/Sprites/Characters/Default/character_purple_walk_a.png")
const TEX_WALK_B: Texture2D = preload("res://assets/Sprites/Characters/Default/character_purple_walk_b.png")
const TEX_JUMP: Texture2D = preload("res://assets/Sprites/Characters/Default/character_purple_jump.png")
const TEX_HIT: Texture2D = preload("res://assets/Sprites/Characters/Default/character_purple_hit.png")

var active: bool = true
var coyote_left: float = 0.0
var buffer_left: float = 0.0
var was_on_floor: bool = false
var anim_time: float = 0.0
var trail_timer: float = 0.0
var trail_container: Node2D = null
var last_vy: float = 0.0

var visual: Node2D
var sprite: Sprite2D
var brace: Node2D
var dust: CPUParticles2D

func _ready() -> void:
	# Collision box sized cleanly inside the character silhouette (feet at y = 0)
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36, 62)
	col.shape = rect
	col.position = Vector2(0, -31)
	add_child(col)

	visual = Node2D.new()
	add_child(visual)

	sprite = Sprite2D.new()
	sprite.texture = TEX_WALK_A
	sprite.scale = Vector2(0.62, 0.62)
	# Kenney 128x128 character feet sit near bottom of image
	sprite.position = Vector2(0, -39)
	visual.add_child(sprite)

	# Friendly sculpted back brace overlay — never affects speed or jump
	brace = _build_brace_overlay()
	brace.position = Vector2(0, -25)
	visual.add_child(brace)

	# Landing dust burst at feet
	dust = CPUParticles2D.new()
	dust.position = Vector2(0, -2)
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 10
	dust.lifetime = 0.34
	dust.direction = Vector2(-0.6, -1.0)
	dust.spread = 70.0
	dust.initial_velocity_min = 60.0
	dust.initial_velocity_max = 170.0
	dust.gravity = Vector2(0, 320)
	dust.scale_amount_min = 5.0
	dust.scale_amount_max = 10.0
	dust.color = Color(1.0, 0.97, 0.90, 0.9)
	add_child(dust)

func _build_brace_overlay() -> Node2D:
	var n := Node2D.new()

	# Main teal shell wrapped across the torso
	var shell := Polygon2D.new()
	shell.polygon = PackedVector2Array([
		Vector2(-14, -10),
		Vector2(14, -10),
		Vector2(16, 12),
		Vector2(-16, 12),
	])
	shell.color = Color("#2EC4B6")
	n.add_child(shell)

	# Dark ink outline for readability
	var outline := Line2D.new()
	outline.points = PackedVector2Array([
		Vector2(-14, -10),
		Vector2(14, -10),
		Vector2(16, 12),
		Vector2(-16, 12),
		Vector2(-14, -10),
	])
	outline.width = 2.5
	outline.default_color = Color("#1B4D48")
	n.add_child(outline)

	# Two neat white straps across the brace
	for sy in [-4.0, 5.0]:
		var strap := Line2D.new()
		strap.points = PackedVector2Array([Vector2(-14, sy), Vector2(14, sy)])
		strap.width = 3.0
		strap.default_color = Color("#FFFFFF")
		n.add_child(strap)

	# Small bright buckle dots
	for sy in [-4.0, 5.0]:
		var buckle := Polygon2D.new()
		buckle.polygon = PackedVector2Array([
			Vector2(5, sy - 2.5), Vector2(10, sy - 2.5),
			Vector2(10, sy + 2.5), Vector2(5, sy + 2.5)
		])
		buckle.color = Color("#FFD166")
		n.add_child(buckle)

	return n

func queue_jump() -> void:
	buffer_left = JUMP_BUFFER

func apply_bounce() -> void:
	velocity.y = BOUNCE_VEL
	coyote_left = 0.0
	buffer_left = 0.0
	visual.scale = Vector2(0.68, 1.42)
	dust.restart()
	dust.emitting = true
	bounced.emit()

func show_hit() -> void:
	active = false
	sprite.texture = TEX_HIT
	visual.scale = Vector2(1.25, 0.78)

func reset_player(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	coyote_left = 0.0
	buffer_left = 0.0
	was_on_floor = false
	last_vy = 0.0
	active = true
	sprite.texture = TEX_WALK_A
	visual.scale = Vector2.ONE
	visual.rotation = 0.0

func _physics_process(delta: float) -> void:
	if not active:
		return

	velocity.x = RUN_SPEED
	velocity.y += GRAVITY * delta
	last_vy = velocity.y

	if is_on_floor():
		coyote_left = COYOTE_TIME
	else:
		coyote_left = maxf(0.0, coyote_left - delta)

	buffer_left = maxf(0.0, buffer_left - delta)

	if buffer_left > 0.0 and coyote_left > 0.0:
		velocity.y = JUMP_VEL
		coyote_left = 0.0
		buffer_left = 0.0
		visual.scale = Vector2(0.76, 1.32)
		jumped.emit()

	move_and_slide()

	var on_floor := is_on_floor()
	if on_floor and not was_on_floor:
		visual.scale = Vector2(1.30, 0.74)
		dust.restart()
		dust.emitting = true
		landed.emit(last_vy)
	was_on_floor = on_floor

	# Smoothly return squash & stretch toward normal
	visual.scale = visual.scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))

	# Character sprite animation + gentle run bob
	if not on_floor:
		sprite.texture = TEX_JUMP
		visual.rotation = lerpf(visual.rotation, clampf(velocity.y / 2800.0, -0.18, 0.18), minf(1.0, delta * 12.0))
	else:
		anim_time += delta * 10.5
		sprite.texture = TEX_WALK_A if int(anim_time) % 2 == 0 else TEX_WALK_B
		visual.rotation = lerpf(visual.rotation, 0.0, minf(1.0, delta * 16.0))

	# Crisp Boxel-style motion trail
	trail_timer -= delta
	if trail_timer <= 0.0 and trail_container != null:
		trail_timer = 0.045 if on_floor else 0.032
		_spawn_trail_puff()

	# Fall into gap -> instant restart
	if global_position.y > 820.0:
		hit_hazard.emit()

func _spawn_trail_puff() -> void:
	var puff := Polygon2D.new()
	var s := 10.0 if is_on_floor() else 12.0
	puff.polygon = PackedVector2Array([
		Vector2(-s, -s), Vector2(s, -s),
		Vector2(s, s), Vector2(-s, s)
	])
	puff.color = Color("#2EC4B6") if not is_on_floor() else Color(1.0, 0.94, 0.78, 0.75)
	puff.color.a = 0.52
	puff.global_position = global_position + Vector2(-14, -22)
	trail_container.add_child(puff)
	var tw := puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector2(0.15, 0.15), 0.24)
	tw.tween_property(puff, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(puff.queue_free)
