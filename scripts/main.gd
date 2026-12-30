extends Control

const DataStore = preload("res://scripts/data_store.gd")
const Juice = preload("res://scripts/juice.gd")
const BaseMicrogame = preload("res://scenes/microgames/base_microgame.gd")

const STORY_PATH := "res://data/story.json"
const FACTS_PATH := "res://data/facts.json"

const MICROGAME_SCENES := {
	"myth_smash": "res://scenes/microgames/myth_smash.tscn",
}

const INK := Color("#2D2640")
const BG_CREAM := Color("#FFF6EC")
const CORAL := Color("#FF6B6B")
const TEAL := Color("#2EC4B6")
const GOLD := Color("#FFD166")
const LAVENDER := Color("#C7B8EA")
const WHITE := Color("#FFFFFF")

const MAX_LIVES := 3

enum State { TITLE, STORY, INTRO_BANNER, MICROGAME, FACT, RESULTS }

var story: Dictionary = {}
var facts: Dictionary = {}
var ui_text: Dictionary = {}

var state: State = State.TITLE
var audience: String = "self"
var lives: int = MAX_LIVES
var score: int = 0
var combo: int = 0
var best_combo: int = 0
var round_num: int = 0
var speed_mult: float = 1.0
var microgame_queue: Array[String] = []
var current_game_id: String = ""
var current_microgame: BaseMicrogame = null
var _last_won: bool = false
var _last_fact_id: String = ""
var _banner_timer: float = 0.0

@onready var stage: Control = $Stage
@onready var hud: PanelContainer = $Stage/HUD
@onready var lives_label: Label = $Stage/HUD/HBox/LivesLabel
@onready var score_label: Label = $Stage/HUD/HBox/ScoreLabel
@onready var combo_label: Label = $Stage/HUD/HBox/ComboLabel
@onready var round_label: Label = $Stage/HUD/HBox/RoundLabel
@onready var timer_bar: ProgressBar = $Stage/TimerBar

@onready var title_view: Control = $Stage/TitleView
@onready var title_label: Label = $Stage/TitleView/Card/VBox/TitleLabel
@onready var subtitle_label: Label = $Stage/TitleView/Card/VBox/SubtitleLabel
@onready var audience_box: HBoxContainer = $Stage/TitleView/Card/VBox/AudienceBox

@onready var story_view: Control = $Stage/StoryView
@onready var story_speaker: Label = $Stage/StoryView/Card/VBox/SpeakerLabel
@onready var story_body: Label = $Stage/StoryView/Card/VBox/BodyLabel
@onready var story_choices: HBoxContainer = $Stage/StoryView/Card/VBox/ChoicesBox

@onready var banner_view: Control = $Stage/BannerView
@onready var banner_title: Label = $Stage/BannerView/Card/VBox/BannerTitle
@onready var banner_sub: Label = $Stage/BannerView/Card/VBox/BannerSub

@onready var microgame_host: Control = $Stage/MicrogameHost

@onready var fact_view: Control = $Stage/FactView
@onready var fact_result: Label = $Stage/FactView/Card/VBox/ResultLabel
@onready var fact_tag: Label = $Stage/FactView/Card/VBox/TagLabel
@onready var fact_body: Label = $Stage/FactView/Card/VBox/FactBody
@onready var fact_next_btn: Button = $Stage/FactView/Card/VBox/NextButton

@onready var results_view: Control = $Stage/ResultsView
@onready var results_title: Label = $Stage/ResultsView/Card/VBox/ResultsTitle
@onready var results_stats: Label = $Stage/ResultsView/Card/VBox/ResultsStats
@onready var results_body: Label = $Stage/ResultsView/Card/VBox/ResultsBody
@onready var retry_btn: Button = $Stage/ResultsView/Card/VBox/Buttons/RetryButton
@onready var home_btn: Button = $Stage/ResultsView/Card/VBox/Buttons/HomeButton

@onready var flash_overlay: ColorRect = $FlashOverlay

func _ready() -> void:
	randomize()
	story = DataStore.load_json(STORY_PATH)
	facts = DataStore.load_json(FACTS_PATH).get("facts", {})
	ui_text = story.get("ui", {})

	_style_static_ui()
	_build_title()

	fact_next_btn.pressed.connect(_on_fact_continue)
	retry_btn.pressed.connect(_instant_retry)
	home_btn.pressed.connect(_show_title)

	_show_title()

func _style_static_ui() -> void:
	hud.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 18, 4, Vector2(0, 5)))
	$Stage/TitleView/Card.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 28, 5, Vector2(0, 10)))
	$Stage/StoryView/Card.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 28, 5, Vector2(0, 10)))
	$Stage/BannerView/Card.add_theme_stylebox_override("panel", Juice.make_panel(GOLD, INK, 28, 6, Vector2(0, 10)))
	$Stage/FactView/Card.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 28, 5, Vector2(0, 10)))
	$Stage/ResultsView/Card.add_theme_stylebox_override("panel", Juice.make_panel(WHITE, INK, 28, 5, Vector2(0, 10)))

	_style_button(fact_next_btn, TEAL, INK, 30)
	_style_button(retry_btn, CORAL, WHITE, 30)
	_style_button(home_btn, LAVENDER, INK, 26)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#E8DDD0")
	bar_bg.border_color = INK
	bar_bg.set_border_width_all(3)
	bar_bg.set_corner_radius_all(10)
	timer_bar.add_theme_stylebox_override("background", bar_bg)
	_set_timer_color(TEAL)

func _style_button(btn: Button, bg: Color, fg: Color, font_size: int = 28) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", Juice.make_panel(bg, INK, 20, 4, Vector2(0, 6)))
	btn.add_theme_stylebox_override("hover", Juice.make_panel(bg.lightened(0.12), INK, 20, 4, Vector2(0, 8)))
	btn.add_theme_stylebox_override("pressed", Juice.make_panel(bg.darkened(0.08), INK, 20, 4, Vector2(0, 2)))

func _set_timer_color(color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(7)
	timer_bar.add_theme_stylebox_override("fill", fill)

func _build_title() -> void:
	var meta: Dictionary = story.get("meta", {})
	title_label.text = str(meta.get("title", "Curve Check"))
	subtitle_label.text = str(meta.get("subtitle", ""))

	for child in audience_box.get_children():
		child.queue_free()

	var choices: Array = story.get("audience_choices", [])
	var palette := [CORAL, TEAL]
	for i in range(choices.size()):
		var item: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = str(item.get("label", ""))
		btn.custom_minimum_size = Vector2(360, 86)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg: Color = palette[i % palette.size()]
		var fg: Color = WHITE if i == 0 else INK
		_style_button(btn, bg, fg, 28)
		var aud_id := str(item.get("id", "self"))
		btn.pressed.connect(func() -> void: _on_audience_selected(aud_id))
		audience_box.add_child(btn)

func _set_view(new_state: State) -> void:
	state = new_state
	title_view.visible = (state == State.TITLE)
	story_view.visible = (state == State.STORY)
	banner_view.visible = (state == State.INTRO_BANNER)
	microgame_host.visible = (state == State.MICROGAME)
	fact_view.visible = (state == State.FACT)
	results_view.visible = (state == State.RESULTS)

	var in_run := (state == State.INTRO_BANNER or state == State.MICROGAME or state == State.FACT)
	hud.visible = in_run
	timer_bar.visible = (state == State.MICROGAME)

func _show_title() -> void:
	_clear_microgame()
	_set_view(State.TITLE)
	Juice.pop($Stage/TitleView/Card, 1.06, 0.25)

func _on_audience_selected(aud_id: String) -> void:
	audience = aud_id
	Juice.flash(flash_overlay, TEAL if aud_id == "ally" else CORAL, 0.18, 0.22)
	var start_id := str(story.get("start_node", ""))
	if start_id != "":
		_show_story_node(start_id)
	else:
		_start_run()

func _show_story_node(node_id: String) -> void:
	var nodes: Dictionary = story.get("nodes", {})
	if not nodes.has(node_id):
		_start_run()
		return
	var node: Dictionary = nodes[node_id]
	story_speaker.text = str(node.get("speaker", "")).to_upper()
	story_body.text = DataStore.pick_text(node.get("text", ""), audience)

	for child in story_choices.get_children():
		child.queue_free()

	var choices: Array = node.get("choices", [])
	for i in range(choices.size()):
		var c: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = str(c.get("label", str(ui_text.get("next_button", "Next"))))
		btn.custom_minimum_size = Vector2(280, 74)
		_style_button(btn, TEAL if i == 0 else LAVENDER, INK, 28)
		var next_target := str(c.get("next", ""))
		btn.pressed.connect(func() -> void: _handle_story_next(next_target))
		story_choices.add_child(btn)

	_set_view(State.STORY)
	Juice.pop($Stage/StoryView/Card, 1.05, 0.22)

func _handle_story_next(target: String) -> void:
	if target.begins_with("@microgame:"):
		var game_id := target.trim_prefix("@microgame:")
		_start_run(game_id)
	elif target == "@results":
		_show_results()
	else:
		_show_story_node(target)

func _start_run(first_game_id: String = "") -> void:
	lives = MAX_LIVES
	score = 0
	combo = 0
	best_combo = 0
	round_num = 0
	speed_mult = 1.0
	_rebuild_queue()
	_update_hud()
	if first_game_id != "" and MICROGAME_SCENES.has(first_game_id):
		_launch_banner(first_game_id)
	else:
		_next_round()

func _instant_retry() -> void:
	Juice.flash(flash_overlay, GOLD, 0.24, 0.22)
	_start_run()

func _rebuild_queue() -> void:
	microgame_queue.clear()
	for game_id in MICROGAME_SCENES.keys():
		microgame_queue.append(game_id)
	microgame_queue.shuffle()

func _next_round() -> void:
	if lives <= 0:
		_show_results()
		return
	if microgame_queue.is_empty():
		_rebuild_queue()
	var next_id: String = str(microgame_queue.pop_front())
	_launch_banner(next_id)

func _launch_banner(game_id: String) -> void:
	_clear_microgame()
	current_game_id = game_id
	round_num += 1
	speed_mult = minf(2.0, 1.0 + float(round_num - 1) * 0.15)
	_update_hud()

	var all_games: Dictionary = story.get("microgames", {})
	var cfg: Dictionary = all_games.get(game_id, {})
	banner_title.text = str(cfg.get("title", game_id.to_upper()))
	if round_num > 1:
		banner_sub.text = "%s  (%.2fx)" % [str(ui_text.get("speed_up", "FASTER!")), speed_mult]
	else:
		banner_sub.text = str(cfg.get("prompt", ""))

	_set_view(State.INTRO_BANNER)
	Juice.pop($Stage/BannerView/Card, 1.18, 0.28)
	Juice.flash(flash_overlay, GOLD, 0.24, 0.24)
	_banner_timer = 1.05 if round_num == 1 else maxf(0.65, 0.95 / speed_mult)

func _spawn_microgame(game_id: String) -> void:
	var scene_path := str(MICROGAME_SCENES.get(game_id, ""))
	if scene_path == "":
		push_error("Main: Unknown microgame id " + game_id)
		_show_results()
		return
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("Main: Failed to load " + scene_path)
		_show_results()
		return

	var cfg: Dictionary = story.get("microgames", {}).get(game_id, {})
	current_microgame = packed.instantiate() as BaseMicrogame
	current_microgame.setup(cfg, speed_mult, audience)
	current_microgame.completed.connect(_on_microgame_completed)
	current_microgame.feedback_requested.connect(_on_microgame_feedback)
	microgame_host.add_child(current_microgame)

	timer_bar.max_value = current_microgame.duration
	timer_bar.value = current_microgame.time_left
	_set_timer_color(TEAL)

	_set_view(State.MICROGAME)
	current_microgame.start_game()

func _clear_microgame() -> void:
	if current_microgame != null and is_instance_valid(current_microgame):
		current_microgame.queue_free()
	current_microgame = null

func _on_microgame_feedback(color: Color, shake_strength: float, flash_alpha: float) -> void:
	Juice.shake_control(stage, shake_strength, 0.22)
	Juice.flash(flash_overlay, color, flash_alpha, 0.24)

func _on_microgame_completed(won: bool, fact_id: String) -> void:
	_last_won = won
	_last_fact_id = fact_id
	var time_bonus := 0
	if current_microgame != null:
		time_bonus = int(round(current_microgame.time_left * 10.0))

	if won:
		combo += 1
		best_combo = maxi(best_combo, combo)
		score += 100 * combo + time_bonus
		Juice.flash(flash_overlay, TEAL, 0.34, 0.28)
		Juice.burst(stage, stage.size * 0.5, TEAL, 22)
		Juice.burst(stage, stage.size * 0.5, GOLD, 16)
	else:
		combo = 0
		lives = maxi(0, lives - 1)
		Juice.shake_control(stage, 18.0, 0.3)
		Juice.flash(flash_overlay, CORAL, 0.36, 0.3)

	_update_hud()
	_show_fact_card(won, fact_id)

func _show_fact_card(won: bool, fact_id: String) -> void:
	_clear_microgame()
	var cfg: Dictionary = story.get("microgames", {}).get(current_game_id, {})
	if won:
		fact_result.text = DataStore.pick_text(cfg.get("win_line", "Nice!"), audience)
		fact_result.add_theme_color_override("font_color", Color("#1C7C73"))
	else:
		fact_result.text = DataStore.pick_text(cfg.get("lose_line", "Good try!"), audience)
		fact_result.add_theme_color_override("font_color", Color("#C94040"))

	fact_tag.text = str(ui_text.get("fact_label", "ONE-LINE FACT"))
	var fact_entry: Dictionary = facts.get(fact_id, {})
	fact_body.text = str(fact_entry.get("text", "Every spine is different — talk through questions with a doctor or physiotherapist."))
	fact_next_btn.text = str(ui_text.get("next_button", "Next")) if lives > 0 else "See results"

	_set_view(State.FACT)
	Juice.pop($Stage/FactView/Card, 1.08, 0.24)

func _on_fact_continue() -> void:
	if lives <= 0:
		_show_results()
	else:
		_next_round()

func _show_results() -> void:
	_clear_microgame()
	results_title.text = str(ui_text.get("results_title", "Great run!"))
	results_stats.text = "Score: %d   •   Rounds: %d   •   Best combo: x%d" % [score, round_num, best_combo]
	results_body.text = DataStore.pick_text(ui_text.get("results_body", ""), audience)
	retry_btn.text = str(ui_text.get("retry_button", "Play again"))
	home_btn.text = str(ui_text.get("home_button", "Change path"))
	_set_view(State.RESULTS)
	Juice.pop($Stage/ResultsView/Card, 1.08, 0.26)

func _update_hud() -> void:
	var hearts := ""
	for i in range(MAX_LIVES):
		hearts += "♥ " if i < lives else "♡ "
	lives_label.text = hearts.strip_edges()
	score_label.text = "%s %d" % [str(ui_text.get("score_label", "SCORE")), score]
	round_label.text = "%s%d" % [str(ui_text.get("round_prefix", "Round ")), round_num]
	if combo > 1:
		combo_label.visible = true
		combo_label.text = "%s%d" % [str(ui_text.get("combo_prefix", "x")), combo]
		Juice.pop(combo_label, 1.25, 0.18)
	else:
		combo_label.visible = false

func _process(delta: float) -> void:
	if state == State.INTRO_BANNER:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_spawn_microgame(current_game_id)
	elif state == State.MICROGAME and current_microgame != null:
		timer_bar.value = current_microgame.time_left
		var ratio: float = current_microgame.time_left / maxf(0.001, current_microgame.duration)
		if ratio > 0.5:
			_set_timer_color(TEAL)
		elif ratio > 0.25:
			_set_timer_color(GOLD)
		else:
			_set_timer_color(CORAL)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if state == State.FACT:
				_on_fact_continue()
			elif state == State.RESULTS:
				_instant_retry()
