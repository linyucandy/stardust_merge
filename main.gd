extends Node2D
## 主场景：掉落、合成、计分、结束判定、暂停、复活、音效与特效。

const PLANET_SCENE := preload("res://planet.tscn")
const WALL := 20.0
const WIDTH := 720.0
const DROP_Y := 140.0
const DANGER_Y := 220.0
const DROP_COOLDOWN := 0.5
const OVER_SECONDS := 2.0
const REVIVE_REMOVE := 3

var score := 0
var next_level := 1
var can_drop := true
var over_timer := 0.0
var game_over := false
var shake := 0.0

@onready var planets: Node2D = $Planets
@onready var preview: Node2D = $Preview
@onready var score_label: Label = $UI/ScoreLabel
@onready var best_label: Label = $UI/BestLabel
@onready var next_label: Label = $UI/NextLabel
@onready var over_panel: Panel = $UI/GameOverPanel
@onready var revive_button: Button = $UI/GameOverPanel/VBox/ReviveButton
@onready var pause_button: Button = $UI/PauseButton
@onready var pause_panel: Panel = $UI/PausePanel
@onready var sound_button: Button = $UI/PausePanel/VBox/SoundButton
@onready var quit_button: Button = $UI/PausePanel/VBox/QuitButton

func _ready() -> void:
	randomize()
	preview.position = Vector2(WIDTH / 2.0, DROP_Y)
	next_level = _roll_level()
	_update_preview()
	_update_labels()
	over_panel.hide()
	pause_panel.hide()
	$UI/GameOverPanel/VBox/RestartButton.pressed.connect(_on_restart)
	revive_button.pressed.connect(_on_revive_pressed)
	pause_button.pressed.connect(_set_paused.bind(true))
	$UI/PausePanel/VBox/ResumeButton.pressed.connect(_set_paused.bind(false))
	$UI/PausePanel/VBox/RestartButton.pressed.connect(_on_restart)
	sound_button.pressed.connect(_on_sound_toggled)
	quit_button.pressed.connect(func(): get_tree().quit())
	# 网页/小游戏里 quit() 无效，退出交给微信右上角的胶囊按钮，这里隐藏
	quit_button.visible = not OS.has_feature("web")
	Ads.rewarded.connect(_on_rewarded)
	_update_sound_button()

func _notification(what: int) -> void:
	# 切到后台（接电话、切微信聊天）时自动暂停
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not game_over and is_inside_tree():
		_set_paused(true)

func _set_paused(p: bool) -> void:
	if get_tree().paused != p:
		Sfx.play("click")
	get_tree().paused = p
	pause_panel.visible = p
	pause_button.visible = not p
	if p:
		_reset_shake()

func _roll_level() -> int:
	return randi_range(1, 4)

func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		preview.position.x = _clamp_x(event.position.x, next_level)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed and can_drop:
		_drop()

func _clamp_x(x: float, lv: int) -> float:
	var r := PlanetData.radius(lv)
	return clampf(x, WALL + r, WIDTH - WALL - r)

func _drop() -> void:
	can_drop = false
	_spawn(next_level, Vector2(preview.position.x, DROP_Y))
	Sfx.play("drop", randf_range(0.9, 1.1))
	next_level = _roll_level()
	_update_preview()
	await get_tree().create_timer(DROP_COOLDOWN).timeout
	can_drop = true

func _spawn(lv: int, pos: Vector2, pop := false) -> void:
	var p: Planet = PLANET_SCENE.instantiate()
	p.setup(lv)
	p.position = pos
	p.merge_requested.connect(_on_merge_requested)
	planets.add_child(p)
	if pop:
		p.pop()

func _on_merge_requested(a: Planet, b: Planet) -> void:
	if a.merging or b.merging:
		return
	a.merging = true
	b.merging = true
	var pos := (a.global_position + b.global_position) / 2.0
	var lv := a.level
	a.queue_free()
	b.queue_free()
	if lv == PlanetData.MAX_LEVEL:
		# 两个黑洞对撞：一起消失，大特效 + 大分
		_add_score(PlanetData.BLACKHOLE_BONUS)
		_spawn_fx(pos, PlanetData.radius(lv) * 1.5, Color("ffaa44"), 40)
		_float_text("+%d" % PlanetData.BLACKHOLE_BONUS, pos, Color("ffcc33"), 56)
		Sfx.play("blackhole")
		_shake(18.0)
		Input.vibrate_handheld(200)
		return
	var new_lv := lv + 1
	var gain: int = PlanetData.SCORES[lv]   # 新等级 new_lv 的得分
	_add_score(gain)
	_spawn_fx(pos, PlanetData.radius(new_lv), PlanetData.color(new_lv).lightened(0.3), 8 + new_lv * 2)
	Sfx.play("merge", 0.8 + new_lv * 0.07)  # 等级越高音调越高
	if new_lv >= 5:
		_float_text("+%d" % gain, pos, Color.WHITE, 36)
	if new_lv >= 7:
		_shake(4.0 + new_lv)
		Input.vibrate_handheld(30)
	call_deferred("_spawn", new_lv, pos, true)   # 物理回调里不能直接加物理节点

func _spawn_fx(pos: Vector2, r: float, c: Color, n: int) -> void:
	var fx := MergeFx.new()
	fx.position = pos
	fx.radius = r
	fx.color = c
	fx.amount = n
	add_child.call_deferred(fx)

func _float_text(text: String, pos: Vector2, c: Color, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.position = pos - Vector2(40, 30)
	$UI.add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 90.0, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)

## 画面震动：只改画布显示偏移，不影响物理
func _shake(amount: float) -> void:
	shake = maxf(shake, amount)

func _reset_shake() -> void:
	shake = 0.0
	get_viewport().canvas_transform = Transform2D.IDENTITY

func _process(delta: float) -> void:
	if shake <= 0.0:
		return
	shake = maxf(shake - delta * 40.0, 0.0)
	if shake == 0.0:
		_reset_shake()
	else:
		get_viewport().canvas_transform = Transform2D(0.0, Vector2(randf_range(-shake, shake), randf_range(-shake, shake)))

func _physics_process(delta: float) -> void:
	if game_over:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var danger := false
	for p in planets.get_children():
		if p is Planet and not p.merging and now - p.spawn_time > 1.0:
			if p.global_position.y - PlanetData.radius(p.level) < DANGER_Y:
				danger = true
				break
	over_timer = over_timer + delta if danger else 0.0
	if over_timer > OVER_SECONDS:
		_on_game_over()

func _add_score(v: int) -> void:
	score += v
	_update_labels()

func _update_labels() -> void:
	score_label.text = str(score)
	best_label.text = "最高：" + str(max(Save.best, score))

func _update_preview() -> void:
	preview.level = next_level
	preview.position.x = _clamp_x(preview.position.x, next_level)
	next_label.text = "下一个：" + PlanetData.NAMES[next_level - 1]

func _on_game_over() -> void:
	game_over = true
	Save.submit_score(score)
	_update_labels()
	Sfx.play("gameover")
	revive_button.disabled = not Ads.is_available()
	pause_button.hide()
	over_panel.show()

func _on_restart() -> void:
	Sfx.play("click")
	get_tree().paused = false
	_reset_shake()
	get_tree().reload_current_scene()

func _on_sound_toggled() -> void:
	Save.set_sound(not Save.sound_on)
	Sfx.enabled = Save.sound_on
	Sfx.play("click")
	_update_sound_button()

func _update_sound_button() -> void:
	sound_button.text = "音效：开" if Save.sound_on else "音效：关"

func _on_revive_pressed() -> void:
	Sfx.play("click")
	Ads.show_rewarded()

func _on_rewarded(success: bool) -> void:
	if not success:
		return
	var list: Array = planets.get_children().filter(func(n): return n is Planet and not n.merging)
	list.sort_custom(func(x, y): return x.global_position.y < y.global_position.y)
	for i in range(min(REVIVE_REMOVE, list.size())):
		list[i].queue_free()
	over_timer = 0.0
	game_over = false
	over_panel.hide()
	pause_button.show()
