class_name BaseMicrogame
extends Control

signal completed(won: bool, fact_id: String)
signal feedback_requested(color: Color, shake_strength: float, flash_alpha: float)

var config: Dictionary = {}
var speed_mult: float = 1.0
var audience: String = "self"
var duration: float = 10.0
var time_left: float = 10.0
var is_active: bool = false
var _finished: bool = false
var _fact_id: String = ""

func setup(p_config: Dictionary, p_speed_mult: float, p_audience: String) -> void:
	config = p_config
	speed_mult = maxf(1.0, p_speed_mult)
	audience = p_audience
	var base_dur := float(config.get("base_duration", 10.0))
	duration = maxf(4.5, base_dur / speed_mult)
	time_left = duration
	var pool: Array = config.get("fact_pool", [])
	if pool.size() > 0:
		_fact_id = str(pool[randi() % pool.size()])

func start_game() -> void:
	is_active = true
	_finished = false
	_on_start()

func _on_start() -> void:
	pass

func _process(delta: float) -> void:
	if not is_active or _finished:
		return
	time_left = maxf(0.0, time_left - delta)
	_on_tick(delta)
	if time_left <= 0.0:
		_on_timeout()

func _on_tick(_delta: float) -> void:
	pass

func _on_timeout() -> void:
	_finish(false)

func _finish(won: bool, fact_override: String = "") -> void:
	if _finished:
		return
	_finished = true
	is_active = false
	var chosen_fact := fact_override if fact_override != "" else _fact_id
	completed.emit(won, chosen_fact)

func _emit_feedback(color: Color, shake_strength: float = 10.0, flash_alpha: float = 0.25) -> void:
	feedback_requested.emit(color, shake_strength, flash_alpha)
