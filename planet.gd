class_name Planet
extends RigidBody2D
## 单个星球。同级碰撞时发信号，由 main.gd 统一处理合成。

signal merge_requested(a: Planet, b: Planet)

var level := 1
var merging := false
var spawn_time := 0.0
## 只影响画面大小，碰撞体保持不变（缩放物理体会出问题）
var visual_scale := 1.0:
	set(v):
		visual_scale = v
		queue_redraw()

func setup(lv: int) -> void:
	level = lv
	var circle := CircleShape2D.new()
	circle.radius = PlanetData.radius(lv)
	$CollisionShape2D.shape = circle
	mass = 1.0 + lv * 0.5
	queue_redraw()

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	spawn_time = Time.get_ticks_msec() / 1000.0

## 合成出来时“弹”一下
func pop() -> void:
	visual_scale = 0.6
	var tw := create_tween()
	tw.tween_property(self, "visual_scale", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _draw() -> void:
	var r := PlanetData.radius(level) * visual_scale
	var c := PlanetData.color(level)
	if level >= 8:   # 恒星、星系、黑洞加一层淡淡的光晕
		var g := c if level < PlanetData.MAX_LEVEL else Color("ffaa44")
		g.a = 0.18
		draw_circle(Vector2.ZERO, r * 1.3, g)
	draw_circle(Vector2.ZERO, r, c)
	draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.35, c.lightened(0.25))
	if level == PlanetData.MAX_LEVEL:
		draw_arc(Vector2.ZERO, r * 1.15, 0.0, TAU, 48, Color("ffaa44"), 4.0)

func _on_body_entered(other: Node) -> void:
	if other is Planet and other.level == level and not merging and not other.merging:
		if get_instance_id() < other.get_instance_id():
			merge_requested.emit(self, other)
