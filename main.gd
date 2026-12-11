extends Node2D
## 主场景：掉落、合成、计分、结束判定、暂停、复活、音效特效、图鉴、每局目标、分享战绩。

const PLANET_SCENE := preload("res://planet.tscn")
const WALL := 20.0
const WIDTH := 720.0
const DROP_Y := 140.0
const DANGER_Y := 220.0
const DROP_COOLDOWN := 0.5
const OVER_SECONDS := 2.0
const REVIVE_REMOVE := 3
const FIRST_GOAL := 5          # 每局第一个目标：合出火星
const BANNER_Y := 300.0

var score := 0
var next_level := 1
var can_drop := true
var over_timer := 0.0
var game_over := false
var shake := 0.0
var goal_level := FIRST_GOAL   # 6~10：合出该等级；11：两个黑洞对撞；12：全部完成
var run_best := 1
var sharing := false
var _banner_count := 0
var _codex_return: Control = null

@onready var planets: Node2D = $Planets
@onready var preview: Node2D = $Preview
@onready var score_label: Label = $UI/ScoreLabel
@onready var best_label: Label = $UI/BestLabel
@onready var goal_label: Label = $UI/GoalLabel
@onready var next_label: Label = $UI/NextLabel
@onready var over_panel: Panel = $UI/GameOverPanel
@onready var result_label: Label = $UI/GameOverPanel/VBox/ResultLabel
@onready var revive_button: Button = $UI/GameOverPanel/VBox/ReviveButton
@onready var pause_button: Button = $UI/PauseButton
@onready var pause_panel: Panel = $UI/PausePanel
@onready var sound_button: Button = $UI/PausePanel/VBox/SoundButton
@onready var quit_button: Button = $UI/PausePanel/VBox/QuitButton
@onready var codex_panel: Panel = $UI/CodexPanel
@onready var codex_grid: Control = $UI/CodexPanel/VBox/CodexGrid
@onready var codex_progress: Label = $UI/CodexPanel/VBox/ProgressLabel
@onready var share_card: Panel = $UI/ShareCard
@onready var share_text: Label = $UI/ShareCard/ShareText

func _ready() -> void:
	randomize()
	preview.position = Vector2(WIDTH / 2.0, DROP_Y)
	next_level = _roll_level()
	_update_preview()
	_update_labels()
	_update_goal_label()
	over_panel.hide()
	pause_panel.hide()
	codex_panel.hide()
	share_card.hide()
	$UI/GameOverPanel/VBox/RestartButton.pressed.connect(_on_restart)
	revive_button.pressed.connect(_on_revive_pressed)
	$UI/GameOverPanel/VBox/ShareButton.pressed.connect(_on_share)
	$UI/GameOverPanel/VBox/CodexButton.pressed.connect(_open_codex.bind(over_panel))
	pause_button.pressed.connect(_set_paused.bind(true))
	$UI/PausePanel/VBox/ResumeButton.pressed.connect(_set_paused.bind(false))
	$UI/PausePanel/VBox/RestartButton.pressed.connect(_on_restart)
	$UI/PausePanel/VBox/CodexButton.pressed.connect(_open_codex.bind(pause_panel))
	$UI/CodexPanel/VBox/CloseButton.pressed.connect(_close_codex)
	sound_button.pressed.connect(_on_sound_toggled)
	quit_button.pressed.connect(func(): get_tree().quit())
	quit_button.visible = not OS.has_feature("web")   # 小游戏里退出交给微信右上角胶囊
	Ads.rewarded.connect(_on_rewarded)
	_update_sound_button()
	_update_codex_buttons()

func _notification(what: int) -> void:
	# 切到后台时自动暂停（已暂停或已结束就不管）
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() \
			and not game_over and not get_tree().paused:
		_set_paused(true)

func _set_paused(p: bool) -> void:
	if get_tree().paused != p:
		Sfx.play("click")
	get_tree().paused = p
	pause_panel.visible = p
	pause_button.visible = not p
	if p:
		_reset_shake()

# ---------- 掉落与合成 ----------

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
	run_best = maxi(run_best, lv)
	# 图鉴：1~4 级第一局就会出现，静默解锁；5 级以上弹提示
	if Save.discover(lv):
		_update_codex_buttons()
		if lv >= 5:
			_banner("新发现：%s！" % PlanetData.NAMES[lv - 1], PlanetData.color(lv).lightened(0.4))
			Sfx.play("unlock")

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
		_add_score(PlanetData.BLACKHOLE_BONUS)
		_spawn_fx(pos, PlanetData.radius(lv) * 1.5, Color("ffaa44"), 40)
		_float_text("+%d" % PlanetData.BLACKHOLE_BONUS, pos, Color("ffcc33"), 56)
		Sfx.play("blackhole")
		_shake(18.0)
		Input.vibrate_handheld(200)
		_check_goal(PlanetData.MAX_LEVEL + 1)
		return
	var new_lv := lv + 1
	var gain: int = PlanetData.SCORES[lv]
	_add_score(gain)
	_spawn_fx(pos, PlanetData.radius(new_lv), PlanetData.color(new_lv).lightened(0.3), 8 + new_lv * 2)
	Sfx.play("merge", 0.8 + new_lv * 0.07)
	if new_lv >= 5:
		_float_text("+%d" % gain, pos, Color.WHITE, 36)
	if new_lv >= 7:
		_shake(4.0 + new_lv)
		Input.vibrate_handheld(30)
	call_deferred("_spawn", new_lv, pos, true)
	_check_goal(new_lv)

# ---------- 每局目标 ----------

func _goal_bonus(g: int) -> int:
	return 500 if g > PlanetData.MAX_LEVEL else g * 30

func _check_goal(reached: int) -> void:
	if goal_level > PlanetData.MAX_LEVEL + 1 or reached < goal_level:
		return
	var bonus := _goal_bonus(goal_level)
	_add_score(bonus)
	_banner("目标达成！+%d" % bonus, Color("7cfc9a"))
	Sfx.play("goal")
	goal_level += 1
	_update_goal_label()

func _update_goal_label() -> void:
	if goal_level <= PlanetData.MAX_LEVEL:
		goal_label.text = "目标：合出%s（+%d）" % [PlanetData.NAMES[goal_level - 1], _goal_bonus(goal_level)]
	elif goal_level == PlanetData.MAX_LEVEL + 1:
		goal_label.text = "目标：两个黑洞对撞（+%d）" % _goal_bonus(goal_level)
	else:
		goal_label.text = "本局目标全部完成！"

# ---------- 图鉴 ----------

func _open_codex(from: Control) -> void:
	Sfx.play("click")
	_codex_return = from
	from.hide()
	codex_progress.text = "已发现 %d / %d" % [Save.discovered.size(), PlanetData.MAX_LEVEL]
	codex_grid.queue_redraw()
	codex_panel.show()

func _close_codex() -> void:
	Sfx.play("click")
	codex_panel.hide()
	if _codex_return:
		_codex_return.show()

func _update_codex_buttons() -> void:
	var t := "图鉴（%d/%d）" % [Save.discovered.size(), PlanetData.MAX_LEVEL]
	$UI/PausePanel/VBox/CodexButton.text = t
	$UI/GameOverPanel/VBox/CodexButton.text = t

# ---------- 分享战绩 ----------

func _on_share() -> void:
	if sharing:
		return
	sharing = true
	Sfx.play("click")
	if OS.has_feature("web"):
		# TODO 接入微信后：通过导出插件 / JavaScriptBridge 调用 wx.shareAppMessage
		_toast("分享功能会在接入微信后开放")
		sharing = false
		return
	share_text.text = "我在《星尘合成》合出了%s\n得分 %d，你能超过我吗？" % [PlanetData.NAMES[run_best - 1], score]
	_reset_shake()
	over_panel.hide()
	share_card.show()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	share_card.hide()
	over_panel.show()
	var path := "user://share_%d.png" % int(Time.get_unix_time_from_system())
	img.save_png(path)
	_toast("战绩图已保存")
	OS.shell_open(ProjectSettings.globalize_path(path))   # 电脑上直接打开图片
	sharing = false

# ---------- 特效与提示 ----------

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

## 屏幕中上方的大横幅（新发现、目标达成），多条时往下排
func _banner(text: String, c: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(WIDTH, 64)
	l.position = Vector2(0, BANNER_Y + _banner_count * 68)
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.6, 0.6)
	_banner_count += 1
	$UI.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_on_banner_done.bind(l))

func _on_banner_done(l: Label) -> void:
	_banner_count = maxi(_banner_count - 1, 0)
	l.queue_free()

func _toast(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	l.size = Vector2(WIDTH, 50)
	l.position = Vector2(0, 1180)
	$UI.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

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

# ---------- 结束判定 ----------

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
	result_label.text = "得分：%d\n本局最高：%s\n图鉴：%d / %d" % [
		score, PlanetData.NAMES[run_best - 1], Save.discovered.size(), PlanetData.MAX_LEVEL]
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
