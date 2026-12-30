extends "res://scenes/microgames/base_microgame.gd"

const Juice = preload("res://scripts/juice.gd")

const INK := Color("#2D2640")
const CARD_BG := Color("#FFFFFF")
const CARD_HOVER := Color("#FFF4E0")
const MYTH_SMASH_COLOR := Color("#FF6B6B")
const GOLD_COLOR := Color("#FFD166")
const TEAL_COLOR := Color("#2EC4B6")
const AMBER_COLOR := Color("#F4A261")

@onready var prompt_label: Label = $PromptLabel
@onready var counter_label: Label = $CounterLabel
@onready var status_label: Label = $StatusLabel
@onready var grid: GridContainer = $CardGrid

var _myths_total: int = 0
var _myths_left: int = 0
var _bob_time: float = 0.0
var _card_entries: Array[Dictionary] = []

func _ready() -> void:
	prompt_label.text = str(config.get("prompt", "Tap the MYTHS to smash them!"))
	status_label.text = ""
	_build_cards()

func _on_start() -> void:
	_update_counter()
	for i in range(_card_entries.size()):
		var btn: Button = _card_entries[i]["button"]
		btn.disabled = false
		btn.pivot_offset = btn.size * 0.5
		btn.scale = Vector2.ONE * 0.8
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(i * 0.04)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.22)

func _build_cards() -> void:
	for child in grid.get_children():
		child.queue_free()
	_card_entries.clear()

	var all_cards: Array = config.get("cards", [])
	var myths: Array[Dictionary] = []
	var truths: Array[Dictionary] = []
	for item in all_cards:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if bool(item.get("is_myth", false)):
			myths.append(item)
		else:
			truths.append(item)

	myths.shuffle()
	truths.shuffle()

	var pair_count := 3 if speed_mult >= 1.35 and myths.size() >= 3 and truths.size() >= 3 else 2
	pair_count = mini(pair_count, mini(myths.size(), truths.size()))

	var chosen: Array[Dictionary] = []
	for i in range(pair_count):
		chosen.append(myths[i])
		chosen.append(truths[i])
	chosen.shuffle()

	_myths_total = pair_count
	_myths_left = pair_count
	grid.columns = 3 if pair_count >= 3 else 2

	var card_size := Vector2(360, 195) if pair_count >= 3 else Vector2(520, 185)
	var font_sz := 26 if pair_count >= 3 else 30

	for i in range(chosen.size()):
		var data: Dictionary = chosen[i]
		var btn := Button.new()
		btn.custom_minimum_size = card_size
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = str(data.get("text", ""))
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.disabled = true

		btn.add_theme_font_size_override("font_size", font_sz)
		btn.add_theme_color_override("font_color", INK)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)
		btn.add_theme_color_override("font_disabled_color", Color(0.176, 0.149, 0.251, 0.45))

		btn.add_theme_stylebox_override("normal", Juice.make_panel(CARD_BG, INK, 22, 5, Vector2(0, 8)))
		btn.add_theme_stylebox_override("hover", Juice.make_panel(CARD_HOVER, INK, 22, 5, Vector2(0, 10)))
		btn.add_theme_stylebox_override("pressed", Juice.make_panel(GOLD_COLOR, INK, 22, 5, Vector2(0, 3)))
		btn.add_theme_stylebox_override("disabled", Juice.make_panel(Color("#F0E9DF"), Color("#9B93A8"), 22, 3, Vector2(0, 2)))

		var idx := i
		btn.pressed.connect(func() -> void: _on_card_pressed(idx))
		grid.add_child(btn)
		_card_entries.append({
			"button": btn,
			"data": data,
			"smashed": false,
			"phase": randf() * TAU
		})

	_update_counter()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_active:
		return
	_bob_time += delta * (2.6 + (speed_mult - 1.0) * 1.4)
	for entry in _card_entries:
		if bool(entry["smashed"]):
			continue
		var btn: Button = entry["button"]
		btn.pivot_offset = btn.size * 0.5
		btn.rotation = sin(_bob_time + float(entry["phase"])) * 0.018

func _on_card_pressed(idx: int) -> void:
	if not is_active or _finished:
		return
	var entry: Dictionary = _card_entries[idx]
	if bool(entry["smashed"]):
		return

	var btn: Button = entry["button"]
	var data: Dictionary = entry["data"]
	var is_myth := bool(data.get("is_myth", false))
	var center := btn.get_global_rect().get_center() - global_position

	if is_myth:
		entry["smashed"] = true
		btn.disabled = true
		_myths_left -= 1
		_update_counter()

		btn.text = "SMASHED!"
		btn.add_theme_color_override("font_disabled_color", Color("#FFFFFF"))
		btn.add_theme_stylebox_override("disabled", Juice.make_panel(MYTH_SMASH_COLOR, INK, 22, 5, Vector2(0, 2)))
		status_label.text = str(data.get("smash_note", "Myth smashed!"))
		status_label.add_theme_color_override("font_color", Color("#D13B3B"))
		Juice.pop(status_label, 1.15, 0.2)
		Juice.burst(self, center, MYTH_SMASH_COLOR, 18)
		Juice.burst(self, center, GOLD_COLOR, 12)
		_emit_feedback(GOLD_COLOR, 16.0, 0.28)

		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_parallel(true)
		tw.tween_property(btn, "scale", Vector2(1.16, 0.86), 0.08)
		tw.chain().set_parallel(true)
		tw.tween_property(btn, "scale", Vector2(0.75, 0.75), 0.18)
		tw.tween_property(btn, "modulate:a", 0.32, 0.22)

		if _myths_left <= 0:
			is_active = false
			_emit_feedback(TEAL_COLOR, 18.0, 0.36)
			Juice.burst(self, size * 0.5, TEAL_COLOR, 26)
			get_tree().create_timer(0.32).timeout.connect(func() -> void:
				_finish(true)
			)
	else:
		status_label.text = str(data.get("keep_note", "True! Leave it!"))
		status_label.add_theme_color_override("font_color", Color("#1C7C73"))
		Juice.pop(status_label, 1.12, 0.2)
		Juice.shake_control(btn, 10.0, 0.22)
		_emit_feedback(AMBER_COLOR, 7.0, 0.16)

		var orig := btn.get_theme_stylebox("normal")
		btn.add_theme_stylebox_override("normal", Juice.make_panel(Color("#D8F6F2"), TEAL_COLOR, 22, 5, Vector2(0, 6)))
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if is_instance_valid(btn) and not _finished:
				btn.add_theme_stylebox_override("normal", orig)
		)

func _update_counter() -> void:
	var cleared := _myths_total - _myths_left
	counter_label.text = "MYTHS: %d / %d" % [cleared, _myths_total]
	Juice.pop(counter_label, 1.18, 0.16)
