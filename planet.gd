class_name Planet
extends RigidBody2D
## 单个星球。同级碰撞时发信号，由 main.gd 统一处理合成。

signal merge_requested(a: Planet, b: Planet)

var level := 1
var merging := false
var spawn_time := 0.0

func setup(lv: int) -> void:
	level = lv
	var circle := CircleShape2D.new()
	circle.radius = PlanetData.radius(lv)
	$CollisionShape2D.shape = circle
	mass = 1.0 + lv * 0.5
	queue_redraw()

func _ready() -> void:
	contact_monitor = true          # 不开就收不到 body_entered
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	spawn_time = Time.get_ticks_msec() / 1000.0

func _draw() -> void:
	var r := PlanetData.radius(level)
	var c := PlanetData.color(level)
	draw_circle(Vector2.ZERO, r, c)
	draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.35, c.lightened(0.25))  # 简单高光
	if level == PlanetData.MAX_LEVEL:  # 黑洞光环
		draw_arc(Vector2.ZERO, r * 1.15, 0.0, TAU, 48, Color("ffaa44"), 4.0)

func _on_body_entered(other: Node) -> void:
	if other is Planet and other.level == level and not merging and not other.merging:
		# 两个星球都会触发碰撞，只让 id 小的那个发信号，避免合成两次
		if get_instance_id() < other.get_instance_id():
			merge_requested.emit(self, other)
