extends Node2D
## 主场景：掉落、合成、计分、结束判定、复活。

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

@onready var planets: Node2D = $Planets
@onready var preview: Node2D = $Preview
@onready var score_label: Label = $UI/ScoreLabel
@onready var best_label: Label = $UI/BestLabel
@onready var next_label: Label = $UI/NextLabel
@onready var over_panel: Panel = $UI/GameOverPanel
@onready var revive_button: Button = $UI/GameOverPanel/VBox/ReviveButton

func _ready() -> void:
	randomize()
	preview.position = Vector2(WIDTH / 2.0, DROP_Y)
	next_level = _roll_level()
	_update_preview()
	_update_labels()
	over_panel.hide()
	$UI/GameOverPanel/VBox/RestartButton.pressed.connect(_on_restart)
	revive_button.pressed.connect(_on_revive_pressed)
	Ads.rewarded.connect(_on_rewarded)

func _roll_level() -> int:
	return randi_range(1, 4)          # 只随机掉 1–4 级

func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	# 触摸在项目设置里已模拟成鼠标事件，桌面和手机用同一套代码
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
	next_level = _roll_level()
	_update_preview()
	await get_tree().create_timer(DROP_COOLDOWN).timeout
	can_drop = true

func _spawn(lv: int, pos: Vector2) -> void:
	var p: Planet = PLANET_SCENE.instantiate()
	p.setup(lv)
	p.position = pos
	p.merge_requested.connect(_on_merge_requested)
	planets.add_child(p)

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
		_add_score(PlanetData.BLACKHOLE_BONUS)   # 两个黑洞对撞：一起消失
		return
	_add_score(PlanetData.SCORES[lv])            # 新等级 lv+1 的得分
	call_deferred("_spawn", lv + 1, pos)         # 物理回调里不能直接加节点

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
	revive_button.disabled = not Ads.is_available()   # 开通流量主前一直是灰色
	over_panel.show()

func _on_restart() -> void:
	get_tree().reload_current_scene()

func _on_revive_pressed() -> void:
	Ads.show_rewarded()

func _on_rewarded(success: bool) -> void:
	if not success:
		return
	# 复活：删掉位置最高的 3 个星球
	var list: Array = planets.get_children().filter(func(n): return n is Planet and not n.merging)
	list.sort_custom(func(x, y): return x.global_position.y < y.global_position.y)
	for i in range(min(REVIVE_REMOVE, list.size())):
		list[i].queue_free()
	over_timer = 0.0
	game_over = false
	over_panel.hide()
