class_name Juice
extends RefCounted

static func make_panel(
	bg: Color,
	border: Color = Color("#2D2640"),
	radius: int = 20,
	border_width: int = 4,
	shadow_offset: Vector2 = Vector2(0, 6),
	shadow_color: Color = Color(0.176, 0.149, 0.251, 0.22)
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = shadow_color
	sb.shadow_size = 2
	sb.shadow_offset = shadow_offset
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func pop(node: Control, peak: float = 1.18, duration: float = 0.22) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(node, "scale", Vector2.ONE * peak, duration * 0.45)
	tween.tween_property(node, "scale", Vector2.ONE, duration * 0.55)

static func shake_control(node: Control, strength: float = 14.0, duration: float = 0.28) -> void:
	if node == null or not is_instance_valid(node):
		return
	var origin := node.position
	var steps := 6
	var step_t := duration / float(steps)
	var tween := node.create_tween()
	for i in range(steps):
		var decay := 1.0 - float(i) / float(steps)
		var offset := Vector2(
			randf_range(-strength, strength) * decay,
			randf_range(-strength, strength) * 0.65 * decay
		)
		tween.tween_property(node, "position", origin + offset, step_t)
	tween.tween_property(node, "position", origin, step_t * 0.5)

static func flash(overlay: ColorRect, color: Color, alpha: float = 0.38, duration: float = 0.26) -> void:
	if overlay == null or not is_instance_valid(overlay):
		return
	var c := color
	c.a = alpha
	overlay.color = c
	overlay.visible = true
	var tween := overlay.create_tween()
	tween.tween_property(overlay, "color:a", 0.0, duration)
	tween.tween_callback(func() -> void:
		if is_instance_valid(overlay):
			overlay.visible = false
	)

static func burst(parent: Node, pos: Vector2, color: Color, count: int = 20) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.55
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 420.0
	p.gravity = Vector2(0, 680)
	p.scale_amount_min = 8.0
	p.scale_amount_max = 16.0
	p.color = color
	parent.add_child(p)
	p.emitting = true
	var timer := parent.get_tree().create_timer(0.8)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
